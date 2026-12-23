# 02 · Test the module boundaries

- Status: ready
- Depends on: [01 · Full suite](01-full-suite.md) for the baseline. Research and disposable trials can run independently.
- [Shared decisions](README.md#shared-decisions)

A website can read a sibling's CSS via a relative path. A Ruby tool can assemble a Python command from strings. Both work in a full checkout. Neither necessarily appears in a package manifest. Before designing another scheduler, find out which dependencies the actual build and test commands can enforce.

Take a one-line edit to a Flyover color. A new InstallerKit test on the target branch reads the color directly and fails on the proposed merge. Removing the sibling directory might make that test throw, revealing the missing input. An optional reader could instead use a default and stay green with the wrong color. Check the output as well as the exit code. A detector run only inside a skipped test cannot justify skipping it.

## Experiments

Work in temporary directories outside tracked source. Bound each trial to one representative package pair or pipeline, a failing control and a working control. Use the pinned toolchains where available. Retain commands, versions, examples and measured results in these pages. Discard installs, prototype code and generated data after checking the record. Make no production migrations.

1. Count tracked inputs by language and role. Cross-check SwiftPM, Tuist, npm, tool and model inventories. Follow a change from source through tests and publication for InstallerKit, Flyover and RegionKit. Compare main and [#818](https://github.com/kyleve/Stuff/pull/818) at the same boundaries, including an old queued workflow calling a new checkout.
2. Install a real local Python package and a local Ruby gem with a dependent command and tests. Remove the dependency and run outside the checkout in both a clean installation and a shared one where the dependency happens to be installed. Try a computed subprocess invocation. What does the package manager actually reject? Compare setup and source changes against consolidating in one language.
3. Reproduce the [#814 failure](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped). Change a private file, a declared shared file and a file read across a boundary without a declaration. Include a reader added on the target, a removed reader and a staged-only edge. Test the consumer independently of its producer. Determine which checks would run before any omission. Try an optional filesystem read as well as a hard failure.
4. Compare at least two working multi-language repositories and multiple build systems using primary documentation. Try a candidate against a real dependency or representative input. Compare with running entire families of tests and a small manifest-based walk. Count integration work outside the walk. Distinguish measured local behavior, historical CI costs, projections and unverified support.

## Acceptance and verification

For [US-02 and US-03](README.md#user-stories), deliver a reproducible [R-03 inventory and R-04 comparison](README.md#requirements). Record a concrete success and a failure or limitation for each packaging and dependency trial. A negative result can rule out a choice. A missing prerequisite cannot count as proof. Resolve [Q-04 and Q-05](README.md#questions-and-resolutions) to the extent the evidence permits and keep any unsupported skip disabled.

For US-01–03 and R-05, name owners and direction for source, data, runtime tools, tests and publishing. Show a contributor's next edit and its resulting checks. Include a CircleCI migration that accounts for the existing required check providers. Write numbered outlines with measurable stop conditions, prerequisites and rollback boundaries. Make explicit which decisions still need owner input. Review the whole series and verify local links, figures, inventory counts and cited source revisions.

## Recovery and exclusions

Restart a failed trial in a new scratch directory at the recorded source revision. Do not modify shared installs, live releases, other branches or CI settings. [X-01–03](README.md#not-required-and-explicitly-avoided) apply. A working experiment never authorizes test omission.

## Decisions and revisions

December 23. The owner's research request and Q-02 authorize local experiments and a proposal. No implementation of later outlines.

## Progress and execution record

Ready for trials. No results yet.

## Resume point

Start from the package and workflow inventories. Record unresolved edges before choosing a build system.
