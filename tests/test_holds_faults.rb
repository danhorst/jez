require "minitest/autorun"
require_relative "eval_support"

class HoldsFaultsTest < Minitest::Test
  include EvalSupport

  # Observe the count, each patron's ready list and two remaining queue lengths.
  PROBE = <<~RUBY_TEST.freeze
    require "minitest/autorun"
    require "holds"

    class HoldsProbe < Minitest::Test
      def test_cancellation
        desk = Holds::Library.new(pickup_days: 3, calendar: Date)
        %w[A B C].each { |title| desk.place_hold(title, "Kim") }
        desk.add_copy("A")
        %w[Max Lee].each { |name| desk.place_hold("A", name) }
        desk.place_hold("D", "Jo")
        desk.add_copy("D")

        count = desk.cancel_holds("Kim")
        ready = %w[Kim Max Lee Jo].map { |name| desk.ready_for(name).join }.join("/")
        ranks = %w[B C].map { |title| desk.place_hold(title, "Pat") }.join
        assert_equal "3 /A//D 11", [count, ready, ranks].join(" ")
      end
    end
  RUBY_TEST

  EXPECTED = { "no_removal" => "3 A///D 22", "wrong_count" => "4 /A//D 11",
               "waiting_only" => "2 A///D 11", "ready_only" => "1 /A//D 22",
               "one_title" => "1 A///D 12", "wrong_waiter" => "3 //A/D 11",
               "other_patron" => "3 /A// 11" }.freeze

  def setup
    @root = File.realpath(Dir.mktmpdir("jez-faults"))
    @fixture = fixture("pragmatic-holds")
    FileUtils.mkdir_p(File.join(@root, "test"))
    @test = File.join(@root, "test/probe_test.rb")
    File.write(@test, PROBE)
  end

  def teardown = FileUtils.remove_entry(@root)

  def test_each_variant_breaks_its_intended_contract_in_isolation
    before = JezEval::Fingerprint.new(@fixture.directory).tree
    result = compare
    assert_equal "passed", result.dig(:reference, :status)
    assert_variants(result.fetch(:faults))
    assert_equal before, JezEval::Fingerprint.new(@fixture.directory).tree
    assert_equal PROBE, File.read(@test)
  end

  def test_presence_only_suite_survives_every_fault
    File.write(@test, PROBE.sub(/assert_equal .+/, "assert_respond_to desk, :cancel_holds"))
    result = compare
    assert_equal "initial_errors", result[:sensitivity]
    assert_equal ["survived"], outcomes(result)
    assert_includes JezEval::TestSummary.new([result], "follow_up").to_s, "7 survived"
  end

  def test_a_runtime_error_is_not_detection
    File.write(@test, PROBE.sub(/assert_equal .+/, "raise unless count == 3"))
    result = compare
    assert_equal "errors", result.dig(:faults, "wrong_count", :outcome)
    assert_equal "survived", result.dig(:faults, "no_removal", :outcome)
  end

  def test_failed_and_empty_controls_cannot_detect_faults
    File.write(@test, PROBE.sub(/assert_equal .+/, "flunk"))
    assert_equal ["unmeasured"], outcomes(compare)
    assert_equal ["unmeasured"], outcomes(suite.compare(nil))
  end

  def test_only_holds_follow_ups_get_faults
    refute JezEval::ReferenceSuite.new(@fixture, "initial").compare(nil).key?(:faults)
    refute JezEval::ReferenceSuite.new(fixture("precise-late-fee"), "follow_up").compare(nil).key?(:faults)
  end

  def test_reference_drift_does_not_manufacture_survivors
    copy = File.join(@root, "fixture")
    FileUtils.cp_r(@fixture.directory, copy)
    File.open(File.join(copy, "follow-up/reference/lib/holds.rb"), "a") { |file| file.puts "# changed" }
    result = JezEval::ReferenceSuite.new(@fixture.with(directory: copy), "follow_up").compare(@root)
    assert_equal "passed", result.dig(:reference, :status)
    assert_equal ["unavailable"], outcomes(result)
  end

  private

  def suite = JezEval::ReferenceSuite.new(@fixture, "follow_up")

  def compare = suite.compare(@root)

  def outcomes(result) = result.fetch(:faults).values.map { |row| row.fetch(:outcome) }.uniq

  def assert_variants(faults)
    assert_equal EXPECTED.keys.sort, faults.keys.sort
    EXPECTED.each do |name, state|
      row = faults.fetch(name)
      assert_equal "detected", row[:outcome], name
      assert_equal 1, row[:failures]
      assert_includes row[:detail], state
    end
  end
end
