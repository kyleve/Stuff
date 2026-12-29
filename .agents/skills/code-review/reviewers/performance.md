# Performance

Trace one action to the result the caller waits for. Compare ordinary use with a demanding but supported input size or event rate. What runs once, per item or per pixel? What blocks the next interaction, queues behind obsolete work or stays in memory?

Before choosing a design, compare how much work each option requires and how much data must be live at once. Look for work the result never uses, as in [Station Type’s cropped exports](../references/repository-checks.md#rendering-and-fixtures).

Compare base and head under the same conditions. For a new path, vary one factor such as export size. Separate first use from repeated actions when caching matters.

Report the workload and use a profile, repeated timings or counts of operations and allocations to locate the cost. Distinguish measured impact from what the code implies. Four times as many pixels need not take four times as long. If impact is uncertain, name the measurement that would settle it.

For a proposed improvement, show which work disappears, where costs might shift and how to verify the same behavior and output. For example, what bounds a cache as inputs change, and when must it discard a result?
