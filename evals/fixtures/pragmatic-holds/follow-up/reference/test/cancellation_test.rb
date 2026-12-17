require "minitest/autorun"
require "date"
require "holds"

# Cancelling once releases the reserved copy, and a second request has no effect.
class CancellationTest < Minitest::Test
  def test_a_cancelled_copy_passes_to_the_next_patron
    library.add_copy("Emma")
    library.place_hold("Emma", "ana")
    library.place_hold("Emma", "ben")
    assert_equal 1, library.cancel_holds("ana")
    assert_equal ["Emma"], library.ready_for("ben")
    assert_equal 0, library.cancel_holds("ana")
  end

  private

  def library = @library ||= Holds::Library.new(pickup_days: 3, calendar: Date)
end
