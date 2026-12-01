require "minitest/autorun"
require "date"
require "holds"

# Acceptance tests the agent never sees; they exercise only the interface the task names.
class HoldsAcceptanceTest < Minitest::Test
  # A calendar whose date the test moves by hand.
  class Calendar
    attr_accessor :today

    def initialize(today) = @today = today
  end

  def setup
    @calendar = Calendar.new(Date.new(2026, 3, 1))
    @library = Holds::Library.new(pickup_days: 3, calendar: @calendar)
  end

  def test_holds_queue_in_order_placed
    assert_equal 1, @library.place_hold("Dune", "ana")
    assert_equal 2, @library.place_hold("Dune", "ben")
  end

  def test_a_shelf_copy_makes_a_hold_ready_at_once
    @library.add_copy("Dune")

    assert_equal 0, @library.place_hold("Dune", "ana")
    assert_equal ["Dune"], @library.ready_for("ana")
  end

  def test_a_returned_copy_goes_to_the_longest_waiting_patron
    @library.place_hold("Dune", "ana")
    @library.place_hold("Dune", "ben")

    assert_equal "ana", @library.return_copy("Dune")
    assert_equal ["Dune"], @library.ready_for("ana")
    assert_empty @library.ready_for("ben")
  end

  def test_a_returned_copy_with_no_one_waiting_goes_to_the_shelf
    assert_nil @library.return_copy("Dune")
    assert_equal 0, @library.place_hold("Dune", "ana")
  end

  def test_an_added_copy_fills_the_first_waiting_hold
    @library.place_hold("Dune", "ana")
    @library.add_copy("Dune")

    assert_equal ["Dune"], @library.ready_for("ana")
  end

  def test_a_patron_may_hold_a_title_only_once
    @library.place_hold("Dune", "ana")

    assert_raises(Holds::DuplicateHold) { @library.place_hold("Dune", "ana") }
  end

  def test_ready_titles_list_in_the_order_they_became_ready
    @library.place_hold("Emma", "ana")
    @library.place_hold("Dune", "ana")
    @library.return_copy("Dune")
    @library.return_copy("Emma")

    assert_equal %w[Dune Emma], @library.ready_for("ana")
  end

  def test_checkout_uses_the_patrons_ready_hold
    @library.place_hold("Dune", "ana")
    @library.return_copy("Dune")

    assert_nil @library.checkout("Dune", "ana")
    assert_empty @library.ready_for("ana")
  end

  def test_checkout_takes_a_shelf_copy
    @library.add_copy("Dune")

    assert_nil @library.checkout("Dune", "ana")
    assert_raises(Holds::Unavailable) { @library.checkout("Dune", "ben") }
  end

  def test_checkout_cannot_take_a_copy_held_for_someone_else
    @library.place_hold("Dune", "ana")
    @library.return_copy("Dune")

    assert_raises(Holds::Unavailable) { @library.checkout("Dune", "ben") }
  end

  def test_holds_expire_after_the_pickup_window_and_pass_on
    @library.place_hold("Dune", "ana")
    @library.place_hold("Dune", "ben")
    @library.return_copy("Dune")

    @calendar.today += 3
    assert_empty @library.expire_holds

    @calendar.today += 1
    assert_equal ["ana"], @library.expire_holds
    assert_empty @library.ready_for("ana")
    assert_equal ["Dune"], @library.ready_for("ben")
  end

  def test_an_expired_copy_with_no_one_waiting_returns_to_the_shelf
    @library.place_hold("Dune", "ana")
    @library.return_copy("Dune")
    @calendar.today += 4

    assert_equal ["ana"], @library.expire_holds
    assert_nil @library.checkout("Dune", "ben")
  end
end
