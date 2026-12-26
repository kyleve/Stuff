# 02 · Test module boundaries

- Status: complete
- Depends on: None. [01's return to full validation](01-run-every-test.md) and this investigation share a source baseline.
- Shared context: [Overview](README.md)

## Summary

The build graph misses files that tests and generators read directly.

1. **Keep uncertain consumers running together.** A workspace scheduler missed both a stylesheet reader and a test of a shared Swift fixture.
2. **Check packages in isolation.** Python and Ruby both installed successfully with a missing dependency. Running the installed consumers exposed it.
3. **Try the InstallerKit handoff first.** A staged copy of the site reproduced all 12 fixture pages byte for byte from prepared inputs.

## Which failure must a replacement catch?

In [#814](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped), a temporary InstallerKit test on the target branch read Flyover’s stylesheet. A color edit on the PR branch passed all 17 Flyover tests. The proposed selector skipped the only failing InstallerKit test on the merge. Any proposed replacement must explain what prevents the read or guarantees the test runs.

## Results

- [Inventory](inventory.md). The main Swift package has 23 library products. There are also three site workspaces, two app extensions, host tooling, a benchmark and generators with output and permission boundaries invisible in the target links. Seven logical units and one snapshot bundle reach RegionKit. The offline generator regenerated the shipped resources exactly.
- [Installation](experiments.md#will-a-package-catch-a-missing-import-dependency). Both installations succeeded with a missing declaration. Running each installed consumer in isolation caught the undeclared import. Widening the search path hid both failures. Use package installation and a negative control together.
- [Installer trial](experiments.md#can-the-installer-site-consume-an-artifact). With the real site staged away from Python and Git, the four Node assertions passed and the native fixture matched byte for byte. Preserve this exact comparison in [03](03-installer-handoff.md).
- [Scheduling trial](experiments.md#can-a-workspace-tool-see-a-real-cross-language-dependency). Changing `schemaVersion` in the real Swift manifest fixture to 999 broke a Flyover website test. Turbo missed that consumer as well as the temporary stylesheet reader. Explicit inputs found them but also selected an unnecessary consumer. [The comparison with other repositories](research.md) recommends owning the reads before introducing another scheduler.

## Experiment design

Use the current Git checkout for discovery and disposable copies of main at `04ee60039` and compare the layout on #818 at `56df6b148`. Bound each trial to a producer, a consumer and a missing or undeclared input. Use at most two packages per language comparison. In the isolated web example, try one packaged producer of InstallerKit fixture data. Keep real code where possible. Use no signing access or live publication. Retain commands, exact inputs, versions, outcomes and limitations in Git. Keep prototype installations and fixtures outside tracked paths and remove them after review.

1. Inventory tracked languages and executable entry points, manifest targets, data products, runners and release channels. Count base files with `git ls-tree -r --name-only 04ee60039`. Compare declarations to actual discovery, including `python3 -m Tools.Testing.tool_tests --list`, `./tla-check --list` and `./snapshot-shards check`. Trace one change through each generator and its consumers.
2. Compare primary documentation and real monorepo reports. Evaluate the work to add a fourth app or site, move/delete a dependency, express generated inputs, and run macOS work on CircleCI. Compare maintaining both tool languages, using one for new code and rewriting.
3. Try local Python distributions and Ruby gems. Run from outside the checkout in a clean dependency environment with a declared and then absent dependency. Also try a permissive search path. Record package and test outcomes and which other filesystem or subprocess dependencies remain possible.
4. Recreate the undeclared consumer with a passing control and a failing edit. Try running with only the intended workspace inputs and with explicitly shared inputs. Give a temporary copy its own Git metadata if a launcher requires a checkout. Verify what each test actually reads. A failure confined to a command that would be skipped cannot justify a skip.
5. For the web handoff, take the existing offline installer scenarios through a staged site without a source checkout. Compare the resulting pages with the current production renderer. Take away a required input. A missing input must stop the trial. Record any differences before recommending the handoff.

| Illustrative run | Inputs supplied to the consumer | How to interpret a passing result |
| --- | --- | --- |
| Whole repository | Every sibling, even without a declared dependency | The command worked with ambient files. It may depend on them. |
| Clean install or staged site | Only the installed packages or copied site inputs, plus runtime and test support | Remove a known dependency to check that its absence can be observed. A path outside the stage may still be readable. |
| Explicit shared input | Both products consume a declared artifact | Change only that artifact and verify both consumers actually observe it. |

## Acceptance and verification

[US-02 and US-03](README.md#user-stories) require [R-04 through R-07](README.md#requirements). Provide a reproducible inventory, primary links, paired results, costs and recommendations on [when it is safe to skip a check and which layout conventions to adopt](README.md#questions-and-resolutions). Record a negative or inconclusive result with the exact failed assumption and the next discriminating check. An inconclusive trial leaves the entire affected family running. Describe which authority, worker and generated artifact each proposed move would affect. Review proposed outlines for dependencies and remaining questions.

## Recovery and exclusions

Discard partial installs and rerun in a fresh temporary directory. Verify the repository diff contains no trial dependency, reference image or lockfile change. [X-01 through X-03](README.md#not-required-and-explicitly-avoided) apply.

## Decisions and revisions

The owner authorized disposable prototypes on December 23. No result authorizes production migration or selection.

## Progress and execution record

December 23. Measured [the three trees](inventory.md#what-is-actually-tangled) and exported the evaluated Tuist graph with the pinned client. Compared the package trials, actual stylesheet mutations, four Turbo configurations and a representative installer handoff. `mise exec -- ruby Apple/Apps/Where/RegionKit/Tools/generate-regions.rb --check` reproduced 385 geometries and 79 catalog nodes. No refresh, adoption or publication. [Q-07 through Q-09](README.md#questions-and-resolutions) determined the first follow-up, granularity and bootstrap. See the [proposed order](README.md#execution-order-and-planning-horizon).

December 23. The [review](README.md#plan-review) checked the conclusions against the sources and recomputed the figure. The worktree contains no prototype dependency, lockfile or reference change. Discarded the trial projects, package installations and staged sites. The [reproduction notes](experiments.md) preserve the inputs and controls.

[PR #819](https://github.com/kyleve/Stuff/pull/819) published [the reviewed revision](README.md#review-and-delivery) with 01. The implementation at `95005b342` reproduced the same test identities in the [hosted comparison](01-run-every-test.md#hosted-verification). This validates full execution for this PR. The missed readers in the trial still preclude using a task graph alone to skip work.

## Resume point

The owner subsequently inserted [02a](02a-normalize-layout.md) before [03](03-installer-handoff.md#refinement-trigger-and-resume-point). The installer proof remains the first step that puts a real input under the control of its consumer.
