require "minitest/autorun"
require "date"
require "holds"

class LibraryTest < Minitest::Test
  Calendar = Struct.new(:today)

  def setup
    @calendar = Calendar.new(Date.new(2026, 3, 1))
    @library = Holds::Library.new(pickup_days: 3, calendar: @calendar)
  end

  def test_a_returned_copy_is_ready_for_the_first_patron_in_line
    @library.place_hold("Dune", "ana")

    assert_equal "ana", @library.return_copy("Dune")
    assert_equal ["Dune"], @library.ready_for("ana")
  end

  def test_an_unclaimed_hold_expires_back_to_the_shelf
    @library.place_hold("Dune", "ana")
    @library.return_copy("Dune")
    @calendar.today += 4

    assert_equal ["ana"], @library.expire_holds
    assert_nil @library.checkout("Dune", "ben")
  end
end
