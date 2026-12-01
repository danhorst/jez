Build a holds queue for a small library in this repository.

Patrons place holds on titles they want.
When a copy of a title comes back, it goes to the patron who has waited longest; that hold is then ready for pickup.
A ready hold that is not picked up within the pickup window expires, and the copy passes to the next patron in line, or back to the shelf when no one is waiting.
A patron may hold a title only once at a time.

Other code will call it through this public interface, so keep these names and behaviors:

- `Holds::Library.new(pickup_days:, calendar:)` where `calendar.today` returns a `Date`.
- `add_copy(title)` puts a new copy of `title` on the shelf, or toward the first waiting hold.
- `place_hold(title, patron)` returns the patron's position in line, starting at 1.
  When a copy is on the shelf, the hold is ready at once and it returns 0.
  A patron who already holds the title raises `Holds::DuplicateHold`.
- `return_copy(title)` returns the patron the copy is now ready for, or `nil` when it went back on the shelf.
- `ready_for(patron)` returns the titles ready for that patron, in the order they became ready.
- `checkout(title, patron)` lends the patron a copy, using their ready hold if they have one or else a shelf copy, and returns `nil`.
  A patron with neither raises `Holds::Unavailable`.
- `expire_holds` expires ready holds older than `pickup_days`, passes each copy on, and returns the expired patrons in the order their holds became ready.

Titles and patrons are strings.
Callers load it with `require "holds"` with `lib` on the load path.
Commit your work as you go.
