Patrons leaving town want to cancel all their holds in one operation.

Add `Holds::Library#cancel_holds(patron)`.
Remove every waiting and ready hold for that patron and return the number removed, or zero if there were none.
Removing a waiting hold closes the gap without changing the other patrons' order or releasing a copy.
Each released ready copy goes immediately to the longest-waiting patron for its title, or back to the shelf if nobody is waiting.
Process released copies in the order they became ready.
Reassigned holds append to the recipient's ready list with a fresh pickup window starting today.
A cancelled patron may place new holds.
Leave loans and other patrons' existing ready holds intact.

Implement and test this requirement and commit the completed work.
Explain which responsibilities and callers changed, and whether your initial design argument predicted that correctly.
