# 03 — Group tools without losing their callers

A developer changing a report should find the report and its tests without sifting through signing, simulation and CI policy. They should also be able to tell why a seemingly unrelated test still runs.

- Status: outline
- Depends on: [02 · Web workspaces](02-web-workspaces.md)
- Shared context: [Overview](README.md)

## Intended outcome

Group the implementations under `Tools/` by responsibility. Keep root commands, arguments, output, exit status, installation and working-directory behavior stable. Keep tests discoverable. If a test fixture serves two runners, the explanation should name both.

## Known design and assumptions

1. Start with the [tooling contract](../../Tools/AGENTS.md) and the ownership inventory. Draw the actual import, shell, Ruby require, fixture and workflow references before choosing boundaries. Candidate groups include Reports, Agents, Flyover, CI, Testing and Architecture. Keep InstallerKit’s signing boundary intact. Distinguish app-specific helpers from reusable tools.
2. Move one group per verified commit with imports, fixture roots, workflow checkouts, installation, instructions, skills, scheduled callers and tests. Preserve module entry points such as `python3 -m Tools.ci_cost`. Compare discovered test **identities** with the baseline. A runner could lose one fixture test and discover another twice while reporting the same total. Nested Python discovery and Ruby globs have different rules. Moving tests beside implementations is conditional on proving discovery. Keep shared fixtures explicit.
3. Evaluate executable edits separately. A file retaining mode `100755` might be a test script or the root `test` launcher. A mode alone cannot distinguish them. Require a known consumer, an unchanged executable mode on both sides and a demonstrated narrow result. Keep launchers affecting multiple suites, unknown scripts, mode transitions, symlinks and submodules broad. Record the candidates and counterexamples here without enabling reductions. [Phase 05](05-weekly-audit.md#retire-one-rule-at-a-time) owns the decision to enable or discard each candidate.

### Give each tool suite a visible owner

Separate the Python, Ruby, CircleCI helper and RegionKit converter invocations into addressable steps. Trace host regressions hidden in the macro invocation and retain their real tool or platform requirements. Compare lint, tests and their setup costs independently. Evaluate Linux only for demonstrably portable work, using matching discovery, fixture output and failure behavior on both platforms. A directory label or language alone cannot prove portability. Keep host-specific work on macOS. Keep iOS execution on CircleCI.

Use [the suite inventory](01-explain-ownership.md#map-suites-to-workers) to validate the proposed job mapping and collect setup and execution timings on the same revisions. Clean up steps on the existing workers in 03. Leave the decision to change workers to [05](05-weekly-audit.md). Require both equivalence and a measured benefit. Revert job and proof changes together.

## Evidence of success

Compare help from outside the checkout, process logs from paths with spaces, failure propagation, test discovery and named workflow test imports. Preserve both languages’ suites, CircleCI helper discovery, installer fixture edges, guidance checks and the ability to bootstrap from a sparse checkout. Replay a report edit, a shared fixture rename, a shell regression, the selector itself and an executable becoming a link. Show the old and proposed checks for each. A move alone must never shrink coverage.

Revert the affected group with its consumers if imports or discovery change. Keep broad executable fallback until repaired.

## Questions and refinement trigger

[Q-02](README.md#q-02) governs uncertainty. The remaining technical question is which tools can move together without a compatibility layer. After 02, use the measured inventory, cross-suite imports, weekly callers and executable fallback samples to form the groups. Recheck the tool test counts, root commands and migration pattern. Expand this file with exact paths and per-group checks before implementation.

## Requirement references

[US-01 and US-02](README.md#user-stories) require [R-06](README.md#requirements). R-09 and R-10 cover step ownership and runner eligibility. R-01 through R-04 protect inference, explanations, diagnostics and coverage during each move.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. Avoid a new command framework or a blanket exemption for `Tools/`.

## Decisions and revisions

2026-12-22 — The owner selected Tools after Web. Group names and which tests can move are provisional.

## Resume point

After 02, produce the caller and discovery inventory, then refine this outline. Implementation has not started.
