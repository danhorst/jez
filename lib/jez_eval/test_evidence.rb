require "fileutils"
require "tmpdir"
require_relative "holds_faults"

module JezEval
  # Only a completed Minitest summary can establish a test failure.
  class TestEvidence
    SUMMARY = /^(\d+) runs?, (\d+) assertions?, (\d+) failures?, (\d+) errors?, (\d+) skips?\s*$/
    FIELDS = %i[runs assertions failures errors skips].freeze

    def self.measure(directory)
      new(Suite.new.run(directory)).report
    rescue ToolError => error
      { status: "tool_error", detail: error.message }
    end

    def initialize(result)
      @result = result
      values = result.stdout.scrub.scan(SUMMARY)
      @counts = FIELDS.zip(values.first.map(&:to_i)).to_h if values.one?
    end

    def report
      state = status
      evidence = @counts.to_h.merge(status: state, exit_code: @result.exit_code)
      evidence[:detail] = Checks.tail(@result).scrub.chars.last(2000).join unless state == "passed"
      evidence
    end

    private

    def status
      return missing unless @counts
      return "errors" if @counts.fetch(:errors).positive?
      return "failed" if @counts.fetch(:failures).positive?
      return "tool_error" unless @result.exit_code&.zero?

      @counts.fetch(:runs) > @counts.fetch(:skips) ? "passed" : "empty"
    end

    def missing
      return "unavailable" if @result.exit_code&.zero?
      return "incompatible" if Checks.tail(@result).match?(/LoadError|NameError|SyntaxError|NoMethodError/)

      "tool_error"
    end
  end

  # Only an assertion failure isolated to the initial reference demonstrates sensitivity.
  module Sensitivity
    INITIAL = { "failed" => "sensitive", "passed" => "passes_both", "errors" => "initial_errors",
                "empty" => "empty" }.freeze

    EXTENDED = { "failed" => "extended_failed", "empty" => "empty" }.freeze

    def self.classify(initial, extended)
      return INITIAL.fetch(initial, "unavailable") if extended == "passed"

      EXTENDED.fetch(extended, "unavailable")
    end
  end

  # Replace the entire fixture test directory, including helpers and deletions.
  class ReferenceSuite
    attr_reader :stage

    def initialize(fixture, stage)
      @stage = stage
      @fixture = fixture
      @layers = [fixture.directory]
      @layers << File.join(fixture.directory, "follow-up") if stage.eql?("follow_up")
    end

    def compare(source)
      reference = measure(source)
      return { reference: } unless stage == "follow_up"

      initial_reference = ReferenceSuite.new(@fixture, "initial").measure(source)
      sensitivity = Sensitivity.classify(initial_reference[:status], reference[:status])
      results = { reference:, initial_reference:, sensitivity: }
      return results unless @fixture.name == "pragmatic-holds"

      results.merge(HoldsFaults.new(self).compare(source, reference))
    end

    def measure(source)
      return { status: "empty" } unless source

      Dir.mktmpdir("jez-reference") do |root|
        prepare(source, root)
        yield root if block_given?
        TestEvidence.measure(File.realpath(root))
      end
    rescue SystemCallError => error
      { status: "unavailable", detail: error.message }
    end

    private

    def prepare(source, root)
      overlay(root)
      replace_tests(source, root)
    end

    def overlay(root)
      FileUtils.cp_r(File.join(@fixture.repository, "."), root)
      @layers.each { |layer| FileUtils.cp_r(File.join(layer, "reference", "lib", "."), File.join(root, "lib")) }
    end

    def replace_tests(source, root)
      target = File.join(root, "test")
      FileUtils.rm_rf(target)
      FileUtils.cp_r(File.join(source, "test"), target)
    end
  end

  # Compare blobs, including helper changes. A modified file may contain inherited cases.
  class TestInventory
    def initialize(workspace)
      @workspace = workspace
    end

    def files(tree)
      entries = @workspace.git("ls-tree", "-rz", tree, "--", "test").split("\0")
      entries.to_h do |entry|
        metadata, path = entry.split("\t", 2)
        raise ToolError, "non-regular test input" unless metadata.start_with?("100")

        [path, metadata]
      end
    end

    def self.changes(before, after)
      return { attribution: "unavailable" } unless before

      common = before.keys & after.keys
      inherited, modified = common.partition { |path| before[path] == after[path] }
      { added: after.keys - common, removed: before.keys - common, inherited:, modified: }
    end
  end
end
