# Architecture

Before a design exists, start with the requirements and current subsystem. No diff is needed. Trace the [next ordinary change](../../../../.agents/references/architecture.md#before-choosing-a-design) through callers and neighboring implementations. Which owners would need to change in lockstep? Which checks independently protect a real boundary?

At each major phase and final handoff, replay the same example against the assembled result, including earlier phases and unchanged consumers. A shared helper can still leave each caller maintaining its own list of supported cases.

For a misplaced decision, identify its proposed owner, what callers could stop doing, the migration cost and how to verify the preserved guarantees.
