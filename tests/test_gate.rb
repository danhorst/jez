require "minitest/autorun"

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "ruby_quality"

class GateTest < Minitest::Test
  # A measure whose "sources" are already observations, so tests state them directly.
  Measure = Data.define(:baselined) do
    def baselined? = baselined

    def observe(observations) = observations
  end

  PLAIN = Measure.new(baselined: false)
  BASELINED = Measure.new(baselined: true)

  def test_ratchet_flags_a_method_that_crosses_its_limit
    findings = ratchet.findings(PLAIN, base: [flog(15.0)], current: [flog(24.0)])

    assert_equal ["A#call  flog  15.0 -> 24.0 (limit 20.0)"], findings.map(&:to_s)
  end

  def test_ratchet_lets_a_method_grow_while_it_stays_under_its_limit
    assert_empty ratchet.findings(PLAIN, base: [flog(5.0)], current: [flog(19.0)])
  end

  def test_ratchet_lets_a_method_over_its_limit_improve_but_not_grow
    over = flog(30.0)

    assert_empty ratchet.findings(PLAIN, base: [over], current: [flog(25.0)])
    refute_empty ratchet.findings(PLAIN, base: [over], current: [flog(31.0)])
  end

  def test_ratchet_treats_a_new_smell_as_rising_from_zero
    findings = ratchet.findings(PLAIN, base: [], current: [smell(1)])

    assert_equal ["A#call  reek TooManyStatements  0 -> 1 (limit 0)"], findings.map(&:to_s)
  end

  def test_strict_flags_anything_over_its_limit_whatever_the_base_held
    findings = strict.findings(PLAIN, base: [smell(2)], current: [smell(2), flog(12.0)])

    assert_equal ["A#call  reek TooManyStatements  2 (limit 0)"], findings.map(&:to_s)
  end

  def test_strict_still_compares_baselined_measures_to_the_base
    assert_empty strict.findings(BASELINED, base: [smell(1)], current: [smell(1)])
    refute_empty strict.findings(BASELINED, base: [smell(1)], current: [smell(2)])
  end

  def test_only_strict_runs_measures_across_files
    assert_equal %i[file], ratchet.measures(per_file: [:file], across_files: [:scope])
    assert_equal %i[file scope], strict.measures(per_file: [:file], across_files: [:scope])
  end

  def test_unknown_gate_names_are_usage_errors
    assert_raises(RubyQuality::UsageError) { RubyQuality::Gate.named("lenient") }
  end

  private

  def ratchet = RubyQuality::Gate.named("ratchet")

  def strict = RubyQuality::Gate.named("strict")

  def flog(score)
    RubyQuality::Observation.new(path: "a.rb", context: "A#call", measure: "flog", value: score, limit: 20.0)
  end

  def smell(count)
    RubyQuality::Observation.new(path: "a.rb", context: "A#call", measure: "reek TooManyStatements", value: count)
  end
end
