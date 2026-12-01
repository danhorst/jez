require "minitest/autorun"
require "json"
require "tmpdir"

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "ruby_quality"

class MeasuresTest < Minitest::Test
  # Plays the toolchain role with canned tool output, recording each call.
  class CannedToolchain
    attr_reader :calls, :directory

    def initialize(outputs, directory: Dir.pwd)
      @outputs = outputs
      @directory = directory
      @calls = []
    end

    def run(tool, *arguments, **)
      @calls << { tool:, arguments:, ** }
      @outputs.fetch(tool)
    end
  end

  SOURCE = RubyQuality::Source.new(path: "app/thing.rb", content: "class Thing; end\n")

  def test_rubocop_counts_offenses_per_cop_and_checks_stdin_under_the_real_path
    report = rubocop_report(%w[Metrics/AbcSize Metrics/AbcSize Style/Documentation])
    toolchain = CannedToolchain.new({ "rubocop" => report })

    observations = RubyQuality::Measures::Rubocop.new(toolchain:).observe([SOURCE])

    assert_equal [["rubocop Metrics/AbcSize", 2], ["rubocop Style/Documentation", 1]],
                 facts(observations, :measure, :value)
    assert_includes toolchain.calls.first[:arguments].each_cons(2), ["--stdin", "app/thing.rb"]
  end

  def test_reek_counts_smells_per_context
    statements = smell("Thing#go", "TooManyStatements")
    report = JSON.generate([statements, statements, smell("Thing", "IrresponsibleModule")])
    toolchain = CannedToolchain.new({ "reek" => report })

    observations = RubyQuality::Measures::Reek.new(toolchain:).observe([SOURCE])

    assert_equal [["Thing#go", "reek TooManyStatements", 2], ["Thing", "reek IrresponsibleModule", 1]],
                 facts(observations, :context, :measure, :value)
  end

  def test_reek_runs_from_the_directory_of_the_nearest_config
    with_reek_config_in("app") do |root, config_home|
      toolchain = CannedToolchain.new({ "reek" => "[]" }, directory: root)

      RubyQuality::Measures::Reek.new(toolchain:).observe([SOURCE])

      call = toolchain.calls.first
      assert_equal [config_home, "thing.rb"], [call[:directory], call[:arguments].last]
    end
  end

  def test_flog_reads_method_scores_and_ignores_totals
    report = ["    26.3: flog total", "     8.8: flog/method average", "",
              "     9.2: Thing#dup1        -:9-9", "     7.9: Thing#go          -:2-8"].join("\n")
    toolchain = CannedToolchain.new({ "flog" => report })

    observations = RubyQuality::Measures::Flog.new(toolchain:, limit: 20.0).observe([SOURCE])

    assert_equal [["Thing#dup1", 9.2], ["Thing#go", 7.9]], facts(observations, :context, :value)
  end

  def test_flay_reports_each_duplicate_with_its_locations
    toolchain = CannedToolchain.new({ "flay" => <<~FLAY })
      Total score (lower is better) = 30

      1) Similar code found in :defn (mass = 30)
        app/thing.rb:9
        app/thing.rb:10
    FLAY

    observations = RubyQuality::Measures::Flay.new(toolchain:, mass: 16).observe([SOURCE])

    assert_equal [["app/thing.rb", "app/thing.rb:9, app/thing.rb:10", 30]], facts(observations, :path, :context, :value)
  end

  def test_flay_runs_on_a_scratch_copy_of_the_sources
    seen = nil
    toolchain = CannedToolchain.new({})
    toolchain.define_singleton_method(:run) do |_tool, *arguments, directory:, **|
      seen = File.read(File.join(directory, arguments.last))
      ""
    end

    RubyQuality::Measures::Flay.new(toolchain:, mass: 16).observe([SOURCE])

    assert_equal SOURCE.content, seen
  end

  def test_disables_count_comment_directives_but_not_strings
    content = %(x = 1 # rubocop:disable Style/Foo\n# rubocop:todo Bar\ny = "# rubocop:disable Baz"\n)
    source = RubyQuality::Source.new(path: "a.rb", content:)

    assert_equal 2, RubyQuality::Measures::Disables.new.observe([source])
                                                   .select { |item| item.measure.end_with?("directives") }.sum(&:value)
  end

  private

  def with_reek_config_in(directory)
    Dir.mktmpdir do |root|
      config_home = File.join(root, directory)
      FileUtils.mkdir_p(config_home)
      File.write(File.join(config_home, ".reek.yml"), "---\n")
      yield root, config_home
    end
  end

  def facts(observations, *fields)
    observations.map { |observation| fields.map { |field| observation.public_send(field) } }
  end

  def rubocop_report(cops)
    offenses = cops.map { |cop| { "cop_name" => cop, "message" => "msg", "location" => { "start_line" => 1 } } }
    JSON.generate("files" => [{ "path" => "app/thing.rb", "offenses" => offenses }])
  end

  def smell(context, type)
    { "context" => context, "smell_type" => type, "lines" => [1], "message" => "msg" }
  end
end
