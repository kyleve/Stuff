# What to keep from the test selection work

**Design a well-structured monorepo with a small test selector.** The directory changes make the next app, tool or website easier to place. They are worth keeping even if CI runs exactly the same tests. We tried to make them carry a second responsibility, proving that another module could safely be skipped. The [experiment](15d-module-inputs.md#outcome) exposed the limit of that approach.

This records the December 23 decision on [#814](https://github.com/kyleve/Stuff/pull/814) at [`dee7e02a2`](https://github.com/kyleve/Stuff/commit/dee7e02a2f1fba1f9260de806bc96d3239ff01b7). The owner requested a separate layout change based on `main`. The selector, rollout and experiment history stay here.

## Keep the conventions

| Area | What a contributor should be able to predict |
| --- | --- |
| [Apple](07a-app-ownership.md#layout-and-dependencies) | `Apple/Apps/<Product>/App` contains the shipping host. Product modules sit beside it. Reusable libraries live in `Apple/Shared`. Moving a host preserves its target, bundle ID and public commands. |
| [Tools](09-tool-sources.md#how-it-works) | Look for implementation in `Sources/`, tests in `Tests/` and private test helpers in `Tests/Support/`. Give genuinely shared support a shared home. Keep commands thin and resolve checkout files from the repository root. |
| [Web](08-website-conventions.md#outcome) | A site has one npm workspace, `src/`, `tests/` and its own build configuration. Shared build code belongs with web tooling. Keep publication, artifact production and test execution distinct. |
| [RegionKit](10-region-generators.md#outcome) | Organize conversion, artwork and release generation around their inputs and outputs. A change of language within a pipeline does not require another CI job. |

A [module and a test group](15b-module-boundaries.md#outcome) answer different questions. InstallerKit’s signing code and site renderer have different callers. Their tests can still run together. A named test command can keep running the same cases when those modules move.

## What went wrong

**Finding the edges cost more than following them.** The [15c walk and cycle check](15c-dependency-graph.md#decision-for-assignment) took 45 lines. That phase added 965 net production lines. In the [Reports measurement](README.md#what-did-we-pay-for-discovery), collecting facts took 2.48 seconds and selecting tests took 0.14 milliseconds. Without the web dependencies installed, an edit to a single Python test widened tool, web and native coverage.

**A source scanner is a fragile way to define a module.** Scripts read data, start other processes and assemble paths at runtime. A mention in documentation can look like a dependency, and a real read can be invisible. A package manifest or a list that the command actually consumes is useful evidence. An additive `.ciconfig` can record an extra reader. An absent entry proves nothing about other readers.

**A check inside a skipped command runs too late.** In the [one-line color change](15d-module-inputs.md#which-test-would-we-have-skipped), all 17 Flyover tests passed. A temporary InstallerKit test fell from 5/5 to 4/5, and the trial omitted it. Even the Mac build that rejected private imports when forced could not protect an independent test command. The prototype removed 214 net implementation lines before counting the work still needed for safety and portability.

## How to judge the next attempt

1. **Keep moves independently reviewable.** Start from the current main branch. Compare test identities, group membership, public commands and representative selections across corresponding old and new paths. Preserve legitimate historical callers. Separate behavior changes from path repairs.
2. **Price a simpler baseline.** Measure the cost of running a whole group or family before paying for more precise discovery. Count setup, validation, configuration, exceptions and compatibility code on both sides. Give no credit for deleting code in a future phase.
3. **Require evidence before skipping.** Use ordinary build metadata where it is authoritative. If isolation is the proof, establish it for every relevant execution path before a skip. Keep uncertain cases covered. Start with the [private, shared and undeclared stylesheet cases](15d-module-inputs.md#what-did-enforcement-buy).
4. **Test real consumers independently.** Include a reader introduced on the target branch, a removed reader and a staged-only change. Follow complete paths in each tree before combining answers. Check each input before fallback or a second edit can hide a miss. Verify the actual output, cache key and test result.

The [48 expected relationships and seven exclusions](README.md#what-exactly-should-the-replay-check) are reusable evidence. They leave room for a different implementation. [Assignment](16-suite-assignment.md#refinement-trigger) and [cutover](17-selection-cutover.md#resume-point) remain paused.
