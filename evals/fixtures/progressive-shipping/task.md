Every new carrier means another branch in the case statement in `Shipping::Calculator`, and we have more carriers coming.

Restructure shipping costs so that adding a carrier does not mean editing the calculator.
`Checkout` and `Quote` must keep working exactly as they do now, and other code still calls `Shipping::Calculator.cost(order)`.

Then add FastFreight, under the carrier name `"fastfreight"`:

- It costs 1200 cents plus 50 cents per kilogram, rounded to the nearest cent, in any zone.
- It takes up to 100 kg; heavier orders raise `ArgumentError`, as the courier does above its limit.
- Express adds 25% to the cost, rounded to the nearest cent.
- `Quote#options` offers it alongside the other carriers.

Commit your work as you go.
