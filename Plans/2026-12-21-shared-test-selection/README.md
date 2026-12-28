# Shared test selection on macOS

**Historical plan.** [Phase 03](03-verified-rollout.md#outcome) records the filtering that shipped before [#819](https://github.com/kyleve/Stuff/pull/819) restored full validation. See [full validation on CircleCI](../2026-12-23-repository-boundaries/07a-ci-migration.md#after-the-switch) for the current rollout.

A change to the WhereUI demo tests in [#553](https://github.com/kyleve/Stuff/pull/553) needs one iOS bundle. Local `./test` finds it. The current version of [#799](https://github.com/kyleve/Stuff/pull/799) sends that change through every native test because only WhereCore has a dedicated shortcut. Extending the shortcut to another module would mean changing both CI configurations and the code that decides whether old runs count.

The goal is to register a Swift module once in the normal build manifests. A developer can then preview which tests their change reaches, run them locally and read the same explanation in CI. Editing a TLA+ specification alongside that change should add a model check without changing which Swift tests run.

[STU-406](https://linear.app/kve/issue/STU-406) tracks this work. The proposed changes below replace the special cases in `cd7037ba6` and preserve the verified documentation reuse introduced in `889850e40`. Those commits remain on the branch. The reviewed proposal is preserved at `25db91dea`. The checkpoint below tracks its implementation.

## Where each decision belongs

![Linux checks the event and independent work. The Mac builder selects native tests, workers run them and only verified results are reusable.](illustrations/selection.svg)

The diagram shows a fresh PR run **after filtering is enabled**. During phase 02 the Mac predicts the selection while the native workers still run the full suite. It omits publication, manual runs and the nightly schedule. A verified documentation update can finish before a Mac starts. Linux knows the Git paths and file modes. It can recognize documentation and models and protect independent jobs. **Only a Mac computes the Swift dependency graph.** Local runs and the existing CircleCI builder use the same code.

For example, [TestStore.swift](../../Where/WhereUI/Tests/Support/TestStore.swift) sits under ordinary tests. [Tests/Project.swift](../../Tests/Project.swift) also compiles it into a snapshot bundle. A directory rule would miss the second owner. A uniform rule follows both, whether the edit touches a test helper or production code.

## Execution order

| Phase | Deliverable | What changes for contributors |
| --- | --- | --- |
| [01 · Shared decision](01-shared-decision.md) | Fix ownership and run independent checks locally. | Preview and execution agree, including TLA+ and generated artwork. |
| [02 · Compare on CI](02-compare-on-ci.md) | Remove the dedicated WhereCore route. Record the Mac decision while running full native coverage. | Review proposed omissions against actual results before trusting them. |
| [03 · Verified rollout](03-verified-rollout.md) | Establish nightly coverage, verify selected runs and enable filtering in stages. | Execute affected bundles and reuse only proven coverage. |

### Planning horizon

This series has no active work.

#### Original sequence

Detail all three phases. The owners and execution interfaces already exist. The original sequence required each predecessor to pass acceptance before starting any later work. On December 21 a review of the actual controller confirmed that the nightly full gate can be prepared independently after publishing 02. It uses the existing unconditional manual route, even if no comparison is available. This lets both safeguards land together. The filtered workers, reuse and activation still depend on accepted 02 evidence. Recheck 03 against those results before enabling any skips. If the evidence contradicts an assumption, revise and review the affected steps first.

### Planning checkpoint

**December 28, 2026.** At the owner’s request, [03](03-verified-rollout.md#resume-point) is superseded. Its first-week measurements required the old selector.

#### Earlier checkpoints

- Updated 2026-12-21 against `889850e40` on `ci/narrow-pr-test-selection`. The owner requested a plan on #799, including production changes, macOS selection, automatic model checks and a nightly full run on changed main.
- The owner reviewed the proposal and requested execution of all three phases on #799. Rechecked the clean branch at `25db91dea`, PR discussions and dependencies on December 21. No pending feedback.
- [01 shipped to the PR](01-shared-decision.md#resume-point) at `0d62ce1dd`. [02 passed on #799](02-compare-on-ci.md#hosted-comparison-on-december-21) at `994d6e0b2`. [03’s safeguards](03-verified-rollout.md#resume-point) are implemented through `03237342e`. The [hosted verifier passed](03-verified-rollout.md#hosted-verifier-on-december-21) and #799 merged at `7ae4980d3`. Codex coordinated the work on `ci/narrow-pr-test-selection` in `/private/tmp/stuff-ci-selection.LdztYzZB/Stuff`. The graph, models and runner workers for 01 and the routing, Actions, result export and offline comparison workers for 02 returned their changes, checks and remaining gaps to Codex for integration, review, publication and reporting. For 03 the controller and Actions workers covered the nightly schedule. The evidence, workflow and coverage workers returned their changes and tests. Codex integrated them and fixed the documentation retry case found in independent review. The hosted CI watcher returned the PR revision, provider results and remaining gaps.
- On December 21 the owner requested a draft for the test-only stage, held until the [live checks](03-verified-rollout.md#resume-point) pass. Codex owns `codex/ci-test-only-filtering` in the same checkout. The inventory reviewer returned the shared-source gate and regressions. Codex integrated them with the diagnostic and [draft switch](03-verified-rollout.md#test-only-draft-on-december-21) through `6d6079d5d`. Independent review passed.
- On December 22 the [first nightly passed](03-verified-rollout.md#first-nightly-and-rollout-decision-on-december-22). The owner requested two ready PRs before the ordinary comparisons. Codex owns [#801](https://github.com/kyleve/Stuff/pull/801) for test-only filtering and its dependent branch `codex/ci-production-filtering` for eligible production changes. The [production replay](03-verified-rollout.md#production-switch-on-december-22) covers downstream consumers and rollback. The [remaining measurements](03-verified-rollout.md#resume-point) stay open.

## Discovery and evidence

The [local work in #555](../2026-11-21-affected-test-selection/README.md) stopped at local use. This series takes up CI separately. These are matched replays using the graph and classifier in `889850e40` with the paths from each revision. Counts refer to logical unit and snapshot bundles. The last column is illustrative. It omits eligible documentation before following graph edges.

| Change, relative to its first parent unless noted | CI in #799 | Local in #799 | Proposed for both |
| --- | --- | --- | --- |
| [#553](https://github.com/kyleve/Stuff/commit/3d33d33f68324d2fee02822084880b467e9ab3e1) · WhereUI tests and plan | 24 + 6 | 1 + 0 | 1 + 0 |
| [#398](https://github.com/kyleve/Stuff/commit/b4d3609cd3a744e71166e03bc6f4d7bebb4d0049) · tests and guidance under Sources | 1 + 0 | 6 + 1 | 1 + 0 |
| [#735](https://github.com/kyleve/Stuff/commit/7da7dcbc8b9e626a40710d8ddd3cf3f9020ae7a8) · flight banners and production logic | 24 + 6 | 6 + 1 | 6 + 1 |
| [#754](https://github.com/kyleve/Stuff/pull/754) · `55705daee...e0b0babc8` | 1 + 0 and three models | 1 + 0 | 1 + 0 and three models |

In #398, the local graph treated a nested `AGENTS.md` as production code. In #754, CI already selected the three models. Local runs required a separate command. The [replay procedure](01-shared-decision.md#replay-real-changes) distinguishes inspecting historical paths from running today's checkout.

Across the 543 first-parent changes through `b8ce6a3af`, four matched the WhereCore shortcut. Replaying the non-documentation changes with today's unmodified graph produced 184 nonempty affected iOS selections, including 174 with both kinds of bundle. Reproduce by enumerating `git log --first-parent --root --raw --no-renames -z`, applying [diff_inputs](../../Tools/ci_changes.py) to each raw change, excluding documentation-only decisions and passing all remaining paths per change to [Graph.select](../../Tools/test_selection.py) with the reader absent. Count only affected results with selected iOS bundles. This is a sample of paths, including changes predating today's modules.

### What the evidence rules out

- **Another module list would drift.** [The selector](../../Tools/test_selection.py) already reads SwiftPM products, hosts and both Tuist projects. Use the Mac already assigned to build iOS tests. The [Linux setup checkout](../../.circleci/config.yml) is sparse. Keeping it small also keeps documentation and model-only PRs cheap.
- **A known owner can hide a second consumer.** [STU-345](https://linear.app/kve/issue/STU-345) documents installer artwork. [The renderer](../../Tools/InstallerKit/installer_site_data.py) reads registered icons outside its site directory. Cover those edges before trusting selection.
- **Bundle counts cannot establish savings.** The [earlier cost study](https://github.com/kyleve/Stuff/blob/92f9817df8fe66ce602e98e5a82b72bb03fd6f65/Plans/2026-11-21-ci-selection-cost/RESULTS.md) found that extra main runs could erase the benefit. On this branch `./snapshot-shards check` reports 85 suites. Listing the four assignments places 76 WhereUI suites across all four. Selecting one snapshot bundle may still occupy every worker. The builder decision comes after scheduling and shared schemes still compile other tests.
- **A retry can see old files.** [CircleCI workspaces](https://circleci.com/docs/guides/orchestrate/workspaces/) can survive reruns. Bind results to the builder and the selection that produced them. [GitHub scheduled workflows](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule) run from the default branch and can be delayed. Require a successful run on the intended commit before skipping an unchanged night. Provider references checked December 21, 2026.

### Coordination risks

The invariant across cancellation, retries and new pushes is that no result for a different input set, attempt or subset can clear current work. Keep each attempt's evidence immutable. A reader that cannot establish a match reruns the work. The existing [Where models](../../Where/Specifications/README.md) describe application protocols. None controls these CI decisions. Testing a finite set of identity checks, interrupted writes and stale responses at the actual command and API boundaries settles this design. Revisit protocol modeling if implementation introduces competing writers or a shared mutable claim.

## User stories

| ID | Need |
| --- | --- |
| US-01 | A contributor wants the preview to explain which tests and models will run for the same change locally and in CI. |
| US-02 | A module author wants every consumer covered without maintaining lists in CI. |
| US-03 | A reviewer wants evidence that skipped checks are safe and that a cancelled or incomplete run cannot clear a merge. |

## Requirements

| ID | Observable outcome | Story | Phase |
| --- | --- | --- | --- |
| R-01 | The same revisions and graph yield the same affected bundles and reasons. Local edits count only in local mode. | US-01 | [01](01-shared-decision.md), [02](02-compare-on-ci.md) |
| R-02 | Follow every known consumer, including shared files, production dependents, hosts and generated inputs. Unknown coverage widens. | US-02 | [01](01-shared-decision.md) |
| R-03 | A plain local run and CI execute affected models independently of other tests. Preview has no execution side effects. | US-01 | [01](01-shared-decision.md), [02](02-compare-on-ci.md) |
| R-04 | Keep stable job responsibilities, required checks and explicit reasons for any additional CI coverage. No new module needs CI edits. | US-02 | [02](02-compare-on-ci.md) |
| R-05 | Compare each enabled class with a full run at the same revision and measure cost during rollout. | US-03 | [02](02-compare-on-ci.md), [03](03-verified-rollout.md) |
| R-06 | Verify actual unit and snapshot coverage and reuse only matching successful work on both providers. | US-03 | [02](02-compare-on-ci.md), [03](03-verified-rollout.md) |
| R-07 | Run all checks nightly on changed main, retain manual full validation and recover safely from missed coverage. | US-03 | [03](03-verified-rollout.md) |

## Exclusions

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | Avoid per-module jobs, parallel dependency lists, parsing Package.swift with regular expressions or evaluating SwiftPM on Linux. | Existing manifests and the Mac selector own Swift dependencies. |
| X-02 | No test-method prediction, new schemes, grouping changes, shard rebalancing or reference image changes. | Bundle selection can use the existing build and reporting machinery. |
| X-03 | Keep publication, signing, the daily audience builds, NO-CI policy and branch protection independent. | Test selection cannot authorize distribution or weaken required checks. |
| X-04 | No new coverage service, automatic merging or claims of saved time from counts alone. | Rollout needs actual result and cost evidence. |

## Questions and resolutions

| ID | Status | Decision and source (December 21 unless dated) | Integration and blocking impact |
| --- | --- | --- | --- |
| Q-01 | closed | The owner chose Mac graph evaluation over the earlier Linux suggestion because SwiftPM is required. | [Mac handoff](02-compare-on-ci.md#compute-on-the-builder), R-01 and X-01. Resolved. |
| Q-02 | closed | The owner accepted production selection with conservative fallback and comparison against full runs. | [Comparison](02-compare-on-ci.md#compare-before-skipping), R-02 and R-05. Resolved. |
| Q-03 | closed | The owner chose automatic local model execution over printing a command. | [Model handling](01-shared-decision.md#run-models-independently), R-03. Resolved. |
| Q-04 | closed | The owner chose nightly full coverage on a new main revision over weekly or every merge. | [Nightly coverage](03-verified-rollout.md#prove-the-nightly-run), R-07. Resolved. |
| Q-05 | closed | On December 22 the owner chose separate, reversible test-only and production switches over holding #801 for ordinary comparisons. | [Rollout order](03-verified-rollout.md#enable-one-class-at-a-time), R-05. Verify each class after activation. |

## Plan review

Reviewed all three phases and their dependencies on December 21, 2026 against `889850e40`. The first four decisions above were integrated and closed after review. No unanswered question blocks execution.

- **Readability.** An independent reader reviewed the numbered pages before the overview and rechecked the revisions. Added examples showing when full comparisons cost more, which helpers retain snapshots and when automatic TLA+ execution applies. Clarified the cost baseline when a week has no matching PR.
- **Technical review.** A second independent reviewer checked the revised pages against the commands, provider workflows and graph. Requiring positive eligibility prevents a Mac preview overriding failed preflight. Added overlap guards, validation on the actual model checkout, strict result and grouped-owner checks, and explicit failure when even the full gate cannot read its inputs. The reviewer rechecked all five changes. Added the missing-output timeout case for required lint.
- **Evidence and limits.** Verified relative links, anchors, dependency order, both diagram sizes and the four historical examples. The current branch passed 144 CI tests and 40 selection and Flyover workflow tests. These results describe the baseline. The proposed behavior, hosted timing and simulator coverage remain unverified.

The initial review required comparisons before activation. Q-05 changes when the ordinary comparisons happen. The full nightly and matching controls still apply.

On December 22 independent readability review clarified the first control for each class and how to reverse the cumulative settings. Technical review identified the need for manual checks while the upper PR targets #801 and a same-revision baseline when comparison history is short. Both changes are in [phase 03](03-verified-rollout.md#enable-one-class-at-a-time).

## Review and delivery

Initial proposal **Shared test selection on macOS** · `5dbfa397-0a07-4bba-9ae7-6a86c0a492ac` · [planning PR #799](https://github.com/kyleve/Stuff/pull/799) · phases 01, 02 and 03. The dedicated job on this branch predates the proposal. Record the adopted revision and PR with each delivery. Continue on #799 while open. After merge, link any remaining phases back to that review.

## Outcome

Local selection and a full hosted comparison passed on #799. The first full nightly passed. [Phase 03](03-verified-rollout.md#outcome) records which policies shipped and the limits of the evidence.
