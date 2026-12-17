# Ruby design decisions

## How can we change existing code safely?

Find a caller that observes the behavior at risk.
A characterization test can pin its result, side effect, or error.
When an external dependency makes that observation unreliable, look for the narrowest place to substitute it.
An existing method argument or collaborator may already provide the seam.
[*Working Effectively with Legacy Code*](https://www.informit.com/store/working-effectively-with-legacy-code-9780131177055) develops this approach.

When setup and behavior changes are hard to review together, identify a behavior-preserving transformation you can verify on its own.
Do it first if it simplifies the requested edit.
Defer it if the behavioral change will remove the awkward code anyway.
[*Refactoring*](https://martinfowler.com/books/refactoring.html) informs the transformation and [*Tidy First?*](https://www.oreilly.com/library/view/tidy-first/9781098151232/) informs the sequencing.

## Which object should own this decision?

Write the call as the consumer would use it.
Inspect what the consumer must know to make the call.
Even a single caller can combine unrelated decisions.
For example, a pickup notice displays a deadline.
If the request introduces a calendar rule for deciding that date, give the rule a name and pass the result to the formatter.
A private method can suffice when the inputs are local.
A small object earns its place when it groups related inputs and decisions or lets you exercise the rule independently.
If only the displayed date format changes, edit the formatter directly.
Check both choices by asking which code would change if the calendar changed and the wording stayed fixed.

If several callers repeatedly fetch state and apply the same domain rule, consider putting the decision with the object responsible for that rule.
If the callers need different policies, keep that variation visible.
[*Practical Object-Oriented Design in Ruby*](https://www.poodr.com/) (POODR) guides this responsibility and dependency analysis.

For a new capability, drive a thin slice from its public interface to an observable result.
If a test double introduces a collaborator, check that the real collaborator supports the same message and semantics.
A test that dictates a sequence of internal calls can make a harmless refactor look like a regression.
[*Growing Object-Oriented Software, Guided by Tests*](https://www.informit.com/store/growing-object-oriented-software-guided-by-tests-9780321503626) (GOOS), chapters 4 and 20, covers the first end-to-end slice and the design feedback revealed by excessive mock expectations.

## Has an abstraction earned its cost?

Compare the concrete cases and identify the rule they actually share.
If one requirement would change both for the same reason, give that rule a name and a single owner.
If the similarity is incidental, keeping the implementations separate lets each evolve independently.
[*99 Bottles of OOP*](https://sandimetz.com/99bottles) develops this progression from concrete code to an abstraction.

When two designs satisfy the request, compare the cost of changing course.
An adapter earns its place when it contains a real interface mismatch.
An injected dependency earns its place when a caller or test needs to substitute it.
Count the extra concepts a maintainer must understand alongside the edits the design saves.
This applies the ease-of-change criterion from [*The Pragmatic Programmer*](https://pragprog.com/titles/tpp20/the-pragmatic-programmer-20th-anniversary-edition/).

In a design review, point to the actual caller, dependency, contract, or edit that supports the choice.
Mention a source when it helps explain the technique.
