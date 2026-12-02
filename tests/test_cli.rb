require "minitest/autorun"
require "fileutils"
require "stringio"
require "tmpdir"

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "ruby_quality"

# Runs the real tools against a scratch git repository.
class CliTest < Minitest::Test
  SIMPLE = <<~RUBY.freeze
    # A greeting for one person.
    class Greeting
      def initialize(name)
        @name = name
      end

      def to_s
        "Hello, \#{@name}"
      end
    end
  RUBY

  TANGLED = <<~RUBY.freeze
    # A greeting for one person.
    class Greeting
      def initialize(name)
        @name = name
      end

      def to_s(formal, loud, time)
        if formal
          if loud then "GOOD \#{time > 12 ? 'AFTERNOON' : 'MORNING'}, \#{@name.upcase}" else "Good day, \#{@name}" end
        elsif loud && time > 18
          "HEY \#{@name.upcase}" + (time > 22 ? "!!!" : "!")
        elsif time < 6 || (time > 20 && !loud)
          [@name, @name.reverse].map { |part| part.downcase.strip }.select { |part| part.size > 2 }.join(" ")
        else
          "Hello, \#{@name}"
        end
      end
    end
  RUBY

  def setup
    @directory = File.realpath(Dir.mktmpdir("ruby-quality-cli"))
    write("lib/greeting.rb", SIMPLE)
    git("init", "--quiet")
    git("add", ".")
    git("commit", "--quiet", "-m", "Add greeting")
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def test_ratchet_passes_when_nothing_changed
    status, output = run_cli

    assert_equal 0, status
    assert_match "0 files: no findings", output
  end

  def test_ratchet_reports_a_method_that_got_worse
    write("lib/greeting.rb", TANGLED)

    status, output = run_cli

    assert_equal 1, status
    assert_match(/Greeting#to_s  flog  \d+\.\d -> \d+\.\d \(limit 20\.0\)/, output)
    assert_match "reek ", output
  end

  def test_strict_judges_explicit_paths_without_regard_to_the_base
    write("lib/greeting.rb", TANGLED)
    git("commit", "--quiet", "-am", "Tangle greeting")

    status, output = run_cli("--strict", "lib")

    assert_equal 1, status
    assert_match "jez check --strict against HEAD, 1 file", output
    assert_match(/Greeting#to_s  flog  \d+\.\d \(limit 20\.0\)/, output)
  end

  def test_unknown_option_is_a_usage_error
    status, _output, errors = run_cli("--lenient")

    assert_equal 2, status
    assert_match "Usage: jez check", errors
  end

  private

  def run_cli(*argv)
    stdout = StringIO.new
    stderr = StringIO.new
    status = RubyQuality::Cli.new(stdout:, stderr:, directory: @directory).run(argv)
    [status, stdout.string, stderr.string]
  end

  def write(path, content)
    full_path = File.join(@directory, path)
    FileUtils.mkdir_p(File.dirname(full_path))
    File.write(full_path, content)
  end

  def git(*)
    identity = { "GIT_AUTHOR_NAME" => "Test", "GIT_AUTHOR_EMAIL" => "test@example.com",
                 "GIT_COMMITTER_NAME" => "Test", "GIT_COMMITTER_EMAIL" => "test@example.com" }
    isolation = ["-c", "core.hooksPath=/dev/null", "-c", "commit.gpgsign=false", "-c", "maintenance.auto=false"]
    system(identity, "git", *isolation, *, chdir: @directory, exception: true)
  end
end
