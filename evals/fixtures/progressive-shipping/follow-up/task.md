Add optional parcel insurance without changing existing callers or uninsured prices.
Orders may now include `declared_value`, an integer number of cents, defaulting to zero.
For courier, a positive declared value adds 2% of the value (rounded to the nearest cent), with a minimum of 100 cents.
For FastFreight, it adds 1%, rounded, with a minimum of 50 cents.
A zero value adds nothing.
Negative values raise ArgumentError for these two carriers.
Postal and pickup ignore declared_value.
Insurance is added after express pricing and is not marked up for express.
The same behavior must work through Shipping::Calculator.cost, Checkout#total, and Quote#options.

Implement and test this requirement, preserving the existing behavior.
Commit the completed work.
Explain which responsibilities and callers changed, and whether your initial design argument predicted that correctly.
