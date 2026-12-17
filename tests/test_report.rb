require "minitest/autorun"
require_relative "../lib/ruby_quality"

class ReportTest < Minitest::Test
  def test_repeated_messages_share_text_and_keep_sampled_locations
    details = ["line 3: Add spaces", "line 9: Another issue", "line 10: Add spaces", "line 15: Not sampled"]
    output = report(details)
    assert_includes output, "4 (limit 0)"
    assert_includes output, "lines 3, 10: Add spaces"
    assert_includes output, "line 9: Another issue"
    refute_includes output, "Not sampled"
    assert_equal 1, output.scan("Add spaces").size
  end

  def test_multiple_offenses_on_one_line_keep_their_multiplicity
    assert_includes report(["line 7: Use parentheses"] * 2), "lines 7, 7: Use parentheses"
  end

  def test_non_line_details_stay_intact
    assert_includes report(["lines 4-8", "line 1, 3: calls twice"]), "    lines 4-8\n    line 1, 3: calls twice"
  end

  private

  def report(details)
    observation = RubyQuality::Observation.new(path: "a.rb", context: "(file)", measure: "sample",
                                               value: details.size, details:)
    findings = [RubyQuality::Gate::Breach.new(observation:)]
    result = RubyQuality::Check::Result.new(gate: "strict", base: "HEAD", paths: ["a.rb"], findings:)
    RubyQuality::Report.new(result).to_s
  end
end
