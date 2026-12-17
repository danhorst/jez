require "minitest/autorun"
require "tmpdir"
require "fileutils"
require_relative "../lib/ruby_quality"

class ToolchainTest < Minitest::Test
  class RecordingShell
    attr_reader :calls

    def initialize(exit_code: 0)
      @calls = []
      @exit_code = exit_code
    end

    def run(*argv, **options)
      @calls << [argv, options]
      RubyQuality::Shell::Result.new(stdout: "output", stderr: "plugin failed", exit_code: @exit_code)
    end
  end

  class ProjectExtension
    GEMSPEC = <<~GEMSPEC.freeze
      Gem::Specification.new do |spec|
        spec.name = "quality_extension"
        spec.version = "1.0.0"
        spec.summary = "Project-only RuboCop extension"
        spec.authors = ["Test"]
        spec.files = ["lib/quality_extension.rb"]
      end
    GEMSPEC

    SOURCE = <<~RUBY.freeze
      require "rubocop"
      module RuboCop
        module Cop
          module QualityExtension
            class ForbiddenSend < Base
              MSG = "Project extension loaded."
              def on_send(node)
                add_offense(node) if node.method_name == :forbidden
              end
            end
          end
        end
      end
    RUBY

    GEMFILE = <<~GEMFILE.freeze
      eval_gemfile #{RubyQuality::Toolchain::GEMFILE.inspect}
      gem "quality_extension", path: "extension"
    GEMFILE

    CONFIG = <<~YAML.freeze
      require:
        - quality_extension
      AllCops:
        NewCops: disable
        SuggestExtensions: false
      QualityExtension/ForbiddenSend:
        Enabled: true
    YAML

    def initialize(directory)
      @directory = directory
    end

    def install
      FileUtils.mkdir_p(File.join(@directory, "extension/lib"))
      files = {
        "extension/quality_extension.gemspec" => GEMSPEC,
        "extension/lib/quality_extension.rb" => SOURCE,
        ".rubocop.yml" => CONFIG,
        "Gemfile" => GEMFILE
      }
      files.each { |path, content| File.write(File.join(@directory, path), content) }
      lock_bundle
    end

    private

    def lock_bundle
      gemfile = File.join(@directory, "Gemfile")
      env = { "BUNDLE_GEMFILE" => gemfile, "RUBYOPT" => nil, "RUBYLIB" => nil }
      RubyQuality::Shell.new.run("bundle", "lock", "--local", env:, chdir: @directory)
    end
  end

  def setup
    @directory = Dir.mktmpdir("jez-toolchain")
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def test_project_rubocop_uses_project_runtime_and_bundle
    gemfile = write_file("Gemfile", "")
    shell = RecordingShell.new(exit_code: 1)
    toolchain = RubyQuality::Toolchain.new(directory: @directory, shell:)
    assert_equal "output", toolchain.run("rubocop", "--stdin", "a.rb", stdin: "source", accept: [0, 1])
    argv, options = shell.calls.fetch(0)
    assert_equal ["mise", "-C", @directory, "exec", "--", "bundle", "exec", "rubocop", "--stdin", "a.rb"], argv
    assert_equal "source", options.fetch(:stdin)
    assert_equal @directory, options.fetch(:chdir)
    assert_project_environment(options.fetch(:env), gemfile)
  end

  def test_other_tools_and_unbundled_projects_use_pinned_bundle
    shell = RecordingShell.new
    toolchain = RubyQuality::Toolchain.new(directory: @directory, shell:)
    toolchain.run("rubocop")
    write_file("Gemfile", "")
    toolchain.run("reek")
    assert_equal [%w[bundle exec rubocop], %w[bundle exec reek]], shell.calls.map(&:first)
    shell.calls.map(&:last).each { |options| assert_pinned_bundle(options) }
  end

  def test_pinned_analyzers_use_the_running_ruby_even_when_path_prefers_another_bundler
    shadow = write_file("bundle", "#!/bin/sh\necho wrong-bundler >&2\nexit 99\n")
    File.chmod(0o755, shadow)
    lib = File.expand_path("../lib", __dir__)
    script = 'puts RubyQuality::Toolchain.new(directory: Dir.pwd).run("rubocop", "--version")'
    env = { "PATH" => "#{@directory}:#{ENV.fetch("PATH")}" }
    result = RubyQuality::Shell.new.run(RbConfig.ruby, "-I#{lib}", "-rruby_quality", "-e", script,
                                        chdir: @directory, env:)
    assert_predicate result, :success?, result.stderr
    assert_match(/\d+\.\d+/, result.stdout)
  end

  def test_project_failure_does_not_fall_back_to_pinned_rubocop
    gemfile = write_file("gems.rb", "")
    shell = RecordingShell.new(exit_code: 2)
    toolchain = RubyQuality::Toolchain.new(directory: @directory, shell:)
    error = assert_raises(RubyQuality::ToolError) { toolchain.run("rubocop") }
    assert_match "plugin failed", error.message
    gemfiles = shell.calls.map { |_, options| options.fetch(:env).fetch("BUNDLE_GEMFILE") }
    assert_equal [gemfile], gemfiles
  end

  def test_rubocop_loads_an_extension_only_available_in_the_project_bundle
    locked = ProjectExtension.new(@directory).install
    assert_predicate locked, :success?, locked.stderr
    toolchain = RubyQuality::Toolchain.new(directory: @directory)
    output = toolchain.run("rubocop", "--cache", "false", "--format", "json", "--stdin", "example.rb",
                           stdin: "forbidden\n", accept: [0, 1])
    assert_includes cop_names(output), "QualityExtension/ForbiddenSend"
    assert_batch_extension(toolchain)
  end

  private

  def assert_batch_extension(toolchain)
    sources = %w[first.rb second.rb].map { |path| RubyQuality::Source.new(path:, content: "forbidden\n") }
    observations = RubyQuality::Measures::Rubocop.new(toolchain:).observe(sources)
    custom = observations.select { |item| item.measure == "rubocop QualityExtension/ForbiddenSend" }
    assert_equal sources.map(&:path), custom.map(&:path)
  end

  def write_file(relative, content)
    path = File.join(@directory, relative)
    File.write(path, content)
    path
  end

  def assert_project_environment(environment, gemfile)
    assert_equal gemfile, environment.fetch("BUNDLE_GEMFILE")
    %w[RUBYOPT RUBYLIB GEM_HOME GEM_PATH].each { |name| assert_nil environment.fetch(name) }
    ENV.keys.grep(/\ABUNDLE_/).each do |name|
      assert_nil environment[name] unless name == "BUNDLE_GEMFILE"
    end
  end

  def assert_pinned_bundle(options)
    assert_equal RubyQuality::Toolchain::GEMFILE, options.fetch(:env).fetch("BUNDLE_GEMFILE")
  end

  def cop_names(output)
    offenses = JSON.parse(output).fetch("files").flat_map { |file| file.fetch("offenses") }
    offenses.map { |offense| offense.fetch("cop_name") }
  end
end
