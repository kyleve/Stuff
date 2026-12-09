# Compatibility access and review follow-up

Someone who signs out of iCloud should still be able to use local history. But signing out cannot make an old build understand data a newer device has already written. Where needs to remember the newest data version it has seen, even when the account changes.

This mattered outside the app too. A share sheet could open the same history, and a widget could show yesterday’s cached totals after Where had hidden them. The second review of [PR #495](https://github.com/kyleve/Stuff/pull/495) asked us to make those decisions agree.

## Planning checkpoint

The user approved all three changes on November 17, 2026, after the [first ownership review](../2026-11-17-compatibility-review/README.md). The work began at `743f8c96a`. GitHub merged the series on November 18 as [`1678df612`](https://github.com/kyleve/Stuff/commit/1678df6123dc49946284ae1de99b8c2c74050a06). The numbered plans cite the individual revisions reviewed on that branch.

**Complete.** The December 2 documentation review compared the merge, tests and later changes through `e7f6b738b`. No implementation remains in this series. The [device checks](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) and Production deployment need separate release evidence.

[STU-334](https://linear.app/kve/issue/STU-334) covered this review and [STU-333](https://linear.app/kve/issue/STU-333) the preceding work. Both were in review at handoff. The user kept the onboarding and session redesign separate in [STU-335](https://linear.app/kve/issue/STU-335). The handoff recorded STU-335 in the backlog. Check Linear for current issue states.

## Why the app needs two kinds of evidence

At the start, Development could construct a coordinator that allowed access without checking anything. The share extension could omit its check too. In a cloud build, a failed user-record lookup blocked even a person who had deliberately signed out. Treating every failure as a sign-out would let an outage change which store configuration Where opened.

The [account check](01-unified-access.md) now distinguishes a confirmed absence from uncertainty. Every build uses the coordinator. It writes a **receipt** outside the history store so the app and extensions can check access before opening that store. The receipt remembers the highest observed version even after access is withdrawn.

A receipt alone cannot tell a suspended operation that it missed a lockout. Suppose a store starts opening, access is withdrawn, and the same account returns before the open finishes. The receipt could look valid again. The running app also keeps an **admission**, which identifies the account or local mode and changes each time access is revoked. The old opening and widget publisher still hold the earlier admission. Neither can resume as if access had been continuous.

## Execution order and planning horizon

| Step | What depended on it | Reviewed revision |
| --- | --- | --- |
| [01 · Unified access](01-unified-access.md) | The app needed a way to reject late work and extensions needed evidence they could read locally. | `ddcc4a2f3` |
| [02 · Widget access](02-widget-access.md) | Once the receipt and admission existed, the app could tie cached totals to their source and request fresh timelines when access changed. | `ee67c64d7` |
| [03 · Presentation and runtime](03-presentation-runtime.md) | With the access callback in place, the runtime could own foreground checks while the root hid history throughout shutdown. | `e908eef36` |

Only step 01 was ready at the November 17 review. We refined each later step against the preceding implementation. All three are complete.

## User stories

- **US-01** A signed-out user can keep using local history when this build understands it.
- **US-02** A user who loses access sees a consistent response in Where, the share sheet and newly loaded widgets.
- **US-03** A maintainer can exercise the same checks in Development and follow which component owns each change in access.

## Requirements

| ID | Agreed outcome | Story | Step |
| --- | --- | --- | --- |
| R-01 | Every coordinator has a version source and a receipt store, including local builds. | US-03 | 01 |
| R-02 | Distinguish local configuration, a known account, confirmed sign-out and uncertain account status. Keep the highest known version and verify before resuming sync. | US-01 | 01 |
| R-03 | Resolve build flags in each host so its storage, verification and extension policy agree. | US-03 | 01 |
| R-04 | Check the local receipt before the share extension opens history in every build. | US-02 | 01 |
| R-05 | Name the stored observation and account explicitly. Share CloudKit setup, schema names and error handling while preserving conditional writes and account checks. | US-03 | 01 |
| R-06 | Verify where widget data came from. Show a blocked state when access fails and request reloads on withdrawal and recovery. | US-02 | 02 |
| R-07 | One lockout hides history immediately at startup and during use. Launch still waits for access. | US-02 | 03 |
| R-08 | The runtime handles foreground work. Preserve background launch and the first visible splash. Name startup cleanup `shutdown()`. | US-03 | 03 |
| R-09 | Cover the changes in Swift and bounded models, update module contracts, publish reviewed work and answer each human comment. | All | All |

## Not required and explicitly avoided

- **X-01** Admit or retire the whole group of services that owns a store. This work added no per-call checks throughout history APIs, migration engine or per-entity versions.
- **X-02** Widgets consume totals the app already computes. They need neither their own SwiftData container nor a second aggregation implementation.
- **X-03** Authentication failures cannot erase known version evidence or authorize unverified sync.
- **X-04** Keep the process model for this change. The proposed session-only model belongs to STU-335, separate from the earlier service extraction in STU-289.
- **X-05** The approved delivery ended with review replies on the open PR. It excluded merging, resolving threads and deploying the Production schema. GitHub records the subsequent merge separately.

## Shared decisions and questions

All four decisions were incorporated and reviewed on November 17. None blocks further work here.

| ID | Status | Resolution and source |
| --- | --- | --- |
| Q-01 | closed | The user approved local use after confirmed sign-out, with verification before sync resumes (R-02, X-03). |
| Q-02 | closed | The user kept widget JSON and approved a shared reader that checks its origin (R-06, X-02). |
| Q-03 | closed | Reviewing store construction showed that sync mode is chosen when opening the container. Step 01 therefore captures admission before opening, checks it again before reuse and drains the old owner on a change. |
| Q-04 | closed | The user deferred splitting onboarding from the session model to STU-335 (X-04). |

## What changed after the merge

The merge introduced version 1, which also describes history written before the gate. It left the history format alone. A build that predates the check cannot enforce a later version increase. That is why rollout starts by distributing a build that understands the gate.

At `e7f6b738b`, the [version list](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and [tests for each explanation](../../Where/WhereCore/Tests/DataModelVersionTests.swift) reach **version 5**. This is the version in source. An individual account advances only when an eligible recorder publishes it.

| Version | Change that required newer readers |
| --- | --- |
| 2 | [Canadian province and territory visits](https://github.com/kyleve/Stuff/pull/563) |
| 3 | [Devices that recorded or corrected a location](https://github.com/kyleve/Stuff/pull/573) |
| 4 | [Device hardware models](https://github.com/kyleve/Stuff/pull/575) |
| 5 | [Devices that edited entries, evidence and plans](https://github.com/kyleve/Stuff/pull/577) |

The last change also tightened [share writes](01-unified-access.md#what-a-share-draft-must-prove). The [lockout](03-presentation-runtime.md#what-changed-after-the-merge) gained App Updates and an optional localized explanation. Those additions came after the checks recorded below. The original rollout called for deploying the private `WhereStoreCompatibility` schema with `requiredVersion` and `accountID`. Later builds also use the optional `changeReason` field. The review did not deploy that schema.

## Plan review and delivery

To repeat a particular check from the compatibility review, use the commands and source revisions in the [original verification records](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-17-compatibility-access).

Two decisions from review matter during recovery. Every caller waiting on an open or reusing a scope must check the original admission, even if the account matches again. The launcher also needs a registered compatibility gate while the outer view hides history. The numbered records explain the fixes and their tests.

The November 17 handoff recorded replies to 17 comments in 14 threads, updated screenshots and a delivery note in STU-334. Reviewers inspected representative images locally and checked GitHub markup and commit metadata through the API. They could not inspect the live PR layout or render the original design diagrams in a browser.

The initial full run in step 01 exposed two demo fixture failures. The handoff recorded a focused rerun after both fixes. The [merge record](https://github.com/kyleve/Stuff/commit/1678df6123dc49946284ae1de99b8c2c74050a06) adds a **later full run** on [integration revision `4b33c4044`](https://github.com/kyleve/Stuff/commit/4b33c40443686f01a493172181ac3771d4fcbe28), after bringing in `bb454d094`.

| Historical integration check | Reported result |
| --- | --- |
| `./test --all --no-generate` | All 3,000 iOS unit tests and 28 host macro tests passed, along with architecture and host checks. |
| Nine snapshot suites | 150 references and 176 captures passed. The root, lockout and widget images had no changed pixels. No references changed. |
| Tooling | 40 shard and hydration tests, five CircleCI helper tests, shard plan validation, formatting, guidance and whitespace checks passed. Independent integration review found no further issue. |

These results belong to the reviewed revisions. The December documentation review compared source and recorded results. It did not rerun tests or establish live CI, distribution or device outcomes. In particular, verify sign-in changes, offline cold launch, two-device publication, Siri and share delivery, widget refreshes and scene scheduling on devices.

## Feedback map

| Topic | Human threads |
| --- | --- |
| Development backend and build/account policy | [4605064573](https://github.com/kyleve/Stuff/pull/495#discussion_r4605064573), [4605082758](https://github.com/kyleve/Stuff/pull/495#discussion_r4605082758), [4605193700](https://github.com/kyleve/Stuff/pull/495#discussion_r4605193700) |
| Transport repetition and constants | [4605143998](https://github.com/kyleve/Stuff/pull/495#discussion_r4605143998), [4605151013](https://github.com/kyleve/Stuff/pull/495#discussion_r4605151013) |
| Widget access | [4605233370](https://github.com/kyleve/Stuff/pull/495#discussion_r4605233370) |
| Version and account identity naming | [4605261869](https://github.com/kyleve/Stuff/pull/495#discussion_r4605261869), [4605292193](https://github.com/kyleve/Stuff/pull/495#discussion_r4605292193) |
| Required share access / compiler boundary | [4605356076](https://github.com/kyleve/Stuff/pull/495#discussion_r4605356076), [4605373149](https://github.com/kyleve/Stuff/pull/495#discussion_r4605373149) |
| Deferred model split | [4605514550](https://github.com/kyleve/Stuff/pull/495#discussion_r4605514550) |
| Startup shutdown naming | [4605586498](https://github.com/kyleve/Stuff/pull/495#discussion_r4605586498) |
| Lockout presentation and runtime | [4605628078](https://github.com/kyleve/Stuff/pull/495#discussion_r4605628078), [4605644072](https://github.com/kyleve/Stuff/pull/495#discussion_r4605644072) |
