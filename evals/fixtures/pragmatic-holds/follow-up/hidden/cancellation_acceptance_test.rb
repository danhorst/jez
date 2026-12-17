require "minitest/autorun"
require "date"
require "holds"

# Exercise the public interface across waiting lines, pickup and checkout.
class CancellationAcceptanceTest < Minitest::Test
  # Each advance moves the pickup window without changing the system clock.
  Calendar = Struct.new(:today)

  def test_cancelling_in_the_middle_preserves_order_and_allows_rejoining
    queue("Dune", "ana", "ben", "cal")
    assert_equal 1, library.cancel_holds("ben")
    assert_equal 3, library.place_hold("Dune", "ben")
    assert_equal %w[ana cal ben], Array.new(3) { library.return_copy("Dune") }
  end

  def test_cancelling_a_waiting_hold_does_not_release_a_copy
    queue("Dune", "ana", "ben")
    assert_equal 1, library.cancel_holds("ana")
    assert_equal 0, library.cancel_holds("ana")
    assert_empty library.ready_for("ben")
    assert_raises(Holds::Unavailable) { library.checkout("Dune", "ana") }
  end

  def test_reassignment_starts_a_new_window
    queue("Dune", "ana", "ben", "cal")
    library.add_copy("Dune")
    calendar.today += 2
    assert_equal 1, library.cancel_holds("ana")
    assert_equal ["Dune"], library.ready_for("ben")
    assert_empty library.ready_for("cal")
    assert_fresh_window
  end

  def test_mixed_holds_are_removed_and_reassigned_in_ready_order
    overlapping_holds
    assert_equal 3, library.cancel_holds("ana")
    assert_empty library.ready_for("ana")
    assert_equal %w[Persuasion Emma Dune], library.ready_for("ben")
    assert_equal 1, library.place_hold("Jane Eyre", "ana")
  end

  def test_a_shelved_copy_is_returned_just_once_and_other_ready_holds_remain
    two_ready_copies
    assert_equal 1, library.cancel_holds("ana")
    assert_equal ["Dune"], library.ready_for("ben")
    assert_equal 0, library.place_hold("Dune", "ana")
    assert_raises(Holds::Unavailable) { library.checkout("Dune", "cal") }
  end

  def test_missing_holds_and_checked_out_copies_are_untouched
    assert_equal 0, library.cancel_holds("ana")
    library.add_copy("Emma")
    library.place_hold("Emma", "ana")
    library.checkout("Emma", "ana")
    assert_equal 0, library.cancel_holds("ana")
    assert_raises(Holds::Unavailable) { library.checkout("Emma", "ben") }
  end

  private

  def calendar = @calendar ||= Calendar.new(Date.new(2026, 3, 1))

  def library = @library ||= Holds::Library.new(pickup_days: 3, calendar:)

  def queue(title, *patrons)
    patrons.each { |patron| library.place_hold(title, patron) }
  end

  def two_ready_copies
    queue("Dune", "ana", "ben")
    2.times { library.add_copy("Dune") }
  end

  def overlapping_holds
    queue("Dune", "ana", "ben")
    queue("Emma", "ana", "ben")
    queue("Jane Eyre", "ana")
    queue("Persuasion", "ben")
    %w[Persuasion Emma Dune].each { |title| library.add_copy(title) }
  end

  def assert_fresh_window
    calendar.today += 3
    assert_empty library.expire_holds
    calendar.today += 1
    assert_equal ["ben"], library.expire_holds
    assert_equal ["Dune"], library.ready_for("cal")
  end
end
