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

  def test_project_rubocop_uses_project_runtime_and_bundle
    Dir.mktmpdir do |directory|
      File.write(File.join(directory, "Gemfile"), "")
      shell = RecordingShell.new(exit_code: 1)
      toolchain = RubyQuality::Toolchain.new(directory:, shell:)
      assert_equal "output", toolchain.run("rubocop", "--stdin", "a.rb", stdin: "source", accept: [0, 1])
      argv, options = shell.calls.fetch(0)
      assert_equal ["mise", "-C", directory, "exec", "--", "bundle", "exec", "rubocop", "--stdin", "a.rb"], argv
      assert_equal File.join(directory, "Gemfile"), options[:env]["BUNDLE_GEMFILE"]
      assert_equal "source", options[:stdin]
      assert_equal directory, options[:chdir]
      %w[RUBYOPT RUBYLIB GEM_HOME GEM_PATH].each do |name|
        assert options[:env].key?(name)
        assert_nil options[:env][name]
      end
      ENV.keys.grep(/\ABUNDLE_/).reject { |name| name == "BUNDLE_GEMFILE" }.each do |name|
        assert_nil options[:env][name]
      end
    end
  end

  def test_other_tools_and_unbundled_projects_use_pinned_bundle
    Dir.mktmpdir do |directory|
      shell = RecordingShell.new
      toolchain = RubyQuality::Toolchain.new(directory:, shell:)
      toolchain.run("rubocop")
      File.write(File.join(directory, "Gemfile"), "")
      toolchain.run("reek")
      assert_equal [%w[bundle exec rubocop], %w[bundle exec reek]], shell.calls.map(&:first)
      shell.calls.map(&:last).each do |options|
        assert_equal RubyQuality::Toolchain::GEMFILE, options[:env]["BUNDLE_GEMFILE"]
      end
    end
  end

  def test_project_failure_does_not_fall_back_to_pinned_rubocop
    Dir.mktmpdir do |directory|
      File.write(File.join(directory, "gems.rb"), "")
      shell = RecordingShell.new(exit_code: 2)
      toolchain = RubyQuality::Toolchain.new(directory:, shell:)
      error = assert_raises(RubyQuality::ToolError) { toolchain.run("rubocop") }
      assert_match "plugin failed", error.message
      assert_equal 1, shell.calls.size
      assert_equal File.join(directory, "gems.rb"), shell.calls.first.last[:env]["BUNDLE_GEMFILE"]
    end
  end

  def test_rubocop_loads_an_extension_only_available_in_the_project_bundle
    Dir.mktmpdir do |directory|
      FileUtils.mkdir_p(File.join(directory, "extension/lib"))
      File.write(File.join(directory, "extension/quality_extension.gemspec"), <<~GEMSPEC)
        Gem::Specification.new do |spec|
          spec.name = "quality_extension"
          spec.version = "1.0.0"
          spec.summary = "Project-only RuboCop extension"
          spec.authors = ["Test"]
          spec.files = ["lib/quality_extension.rb"]
        end
      GEMSPEC
      File.write(File.join(directory, "extension/lib/quality_extension.rb"), <<~RUBY)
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
      File.write(File.join(directory, "Gemfile"), <<~GEMFILE)
        eval_gemfile #{RubyQuality::Toolchain::GEMFILE.inspect}
        gem "quality_extension", path: "extension"
      GEMFILE
      File.write(File.join(directory, ".rubocop.yml"), <<~YAML)
        require:
          - quality_extension
        AllCops:
          NewCops: disable
          SuggestExtensions: false
        QualityExtension/ForbiddenSend:
          Enabled: true
      YAML
      env = { "BUNDLE_GEMFILE" => File.join(directory, "Gemfile"), "RUBYOPT" => nil, "RUBYLIB" => nil }
      result = RubyQuality::Shell.new.run("bundle", "lock", "--local", env:, chdir: directory)
      assert result.success?, result.stderr
      toolchain = RubyQuality::Toolchain.new(directory:)
      output = toolchain.run("rubocop", "--cache", "false", "--format", "json", "--stdin", "example.rb",
                             stdin: "forbidden\n", accept: [0, 1])
      offenses = JSON.parse(output).fetch("files").flat_map { |file| file.fetch("offenses") }
      assert_includes offenses.map { |offense| offense.fetch("cop_name") }, "QualityExtension/ForbiddenSend"
    end
  end
end
