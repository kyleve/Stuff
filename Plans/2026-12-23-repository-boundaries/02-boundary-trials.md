# 02 · Test module boundaries

- Status: executing
- Depends on: None. The reset and this investigation share a source baseline.
- Shared context: [Overview](README.md)

## Deliverable

A reviewer can compare restructuring tools, adopting a build system and keeping broad test groups against the same hard case. In [#814](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped), a temporary InstallerKit test on the target branch read Flyover’s stylesheet. A color edit on the PR branch passed all 17 Flyover tests. The proposed selector skipped the only failing InstallerKit test on the merge. Any proposed replacement must explain what prevents the read or guarantees the test runs.

## Experiment design

Use the current Git checkout for discovery and disposable copies of main at `04ee60039` and compare the layout on #818 at `56df6b148`. Bound each trial to a producer, a consumer and a missing or undeclared input. Use at most two representative packages per language and an isolated web example. Keep real code where possible. Use no signing access or live publication. Retain commands, exact inputs, versions, outcomes and limitations in Git. Keep prototype installations and fixtures outside tracked paths and remove them after review.

1. Inventory tracked languages and executable entry points, manifest targets, data products, runners and release channels. Count base files with `git ls-tree -r --name-only 04ee60039`. Compare declarations to actual discovery, including `python3 -m Tools.Testing.tool_tests --list`, `./tla-check --list` and `./snapshot-shards check`. Trace one change through each generator and its consumers.
2. Compare primary documentation and real monorepo reports. Evaluate the work to add a fourth app or site, move/delete a dependency, express generated inputs, and run macOS work on CircleCI. Compare maintaining both tool languages, using one for new code and rewriting.
3. Try local Python distributions and Ruby gems. Run from outside the checkout in a clean dependency environment with a declared and then absent dependency. Also try a permissive search path. Record package and test outcomes and which other filesystem or subprocess dependencies remain possible.
4. Recreate the undeclared consumer with a passing control and a failing edit. Try running with only the intended workspace inputs and with explicitly shared inputs. Give a temporary copy its own Git metadata if a launcher requires a checkout. Verify what each test actually reads. A failure confined to a command that would be skipped cannot justify a skip.

| Illustrative run | Inputs supplied to the consumer | How to interpret a passing result |
| --- | --- | --- |
| Whole repository | Every sibling, even without a declared dependency | The command worked with ambient files. It may depend on them. |
| Clean install or staged site | Only the installed packages or copied site inputs, plus runtime and test support | Remove a known dependency to check that its absence can be observed. A path outside the stage may still be readable. |
| Explicit shared input | Both products consume a declared artifact | Change only that artifact and verify both consumers actually observe it. |

## Acceptance and verification

[US-02 and US-03](README.md#user-stories) require [R-04 through R-06](README.md#requirements). Provide a reproducible inventory, primary links, paired results, costs and recommendations on [when it is safe to skip a check and which layout conventions to adopt](README.md#questions-and-resolutions). Record a negative or inconclusive result with the exact failed assumption and the next discriminating check. An inconclusive trial leaves the entire affected family running. Describe which authority, worker and generated artifact each proposed move would affect. Review proposed outlines for dependencies and remaining questions.

## Recovery and exclusions

Discard partial installs and rerun in a fresh temporary directory. Verify the repository diff contains no trial dependency, reference image or lockfile change. [X-01 through X-03](README.md#not-required-and-explicitly-avoided) apply.

## Decisions and revisions

The owner authorized disposable prototypes on December 23. No result authorizes production migration or selection.

## Progress and execution record

Plan reviewed. Baseline discovery found 4,537 tracked paths and 1,191 Python and Ruby tool cases. These counts exclude uncommitted trial files.

## Resume point

Record the inventory before making the temporary copies.
