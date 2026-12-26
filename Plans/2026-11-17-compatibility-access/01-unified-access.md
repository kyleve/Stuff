# 01 — Unified compatibility access

- Status: complete
- Depends on: none within this series. Builds on the [ownership review](../2026-11-17-compatibility-review/README.md).
- [Overview](README.md) · US-01–US-03, R-01–R-05 and R-09, especially X-01, X-03 and X-05

## Summary

A failed iCloud lookup can look like sign-out even when the account holds newer history.

1. **Allow local access after confirmed sign-out if the data is compatible.** An uncertain account lookup keeps history closed.
2. **Remember the highest data version seen across account changes.** Signing out cannot clear a known incompatibility.
3. **Recheck access before showing history or saving a share.**
4. **Let only an eligible recording device advance the account’s data version.**

## Decide which account the evidence belongs to

At `743f8c96a`, calling `userRecordID()` was the only way to identify an account. Apple documents overlapping [lookup errors](https://developer.apple.com/documentation/cloudkit/ckcontainer/fetchuserrecordid(completionhandler:)). The [account status](https://developer.apple.com/documentation/cloudkit/ckaccountstatus) gives Where the distinction the user approved on November 17.

The [host](../../Where/Where/Sources/WhereBuildEnvironment.swift) resolves build flags once. The [runtime](../../Where/Where/Sources/RegularApplicationRuntime.swift) creates one coordinator and one installation location owner. It supplies the [coordinator](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift) with both a version source and a receipt store. Isolated fixtures can keep receipts in memory, but even they start by verifying access. A **domain** identifies local operation or a particular iCloud container and user record.

| Configuration or result | What the coordinator can verify |
| --- | --- |
| Ordinary Development build | The local source reports the build’s version. Development can explicitly opt in to CloudKit validation. |
| Cloud build, confirmed `.noAccount` | Use the same local source and open the App Group store with sync disabled if verification succeeds. |
| Cloud build, `.available` | Resolve the user in the configured container and check that account’s version before enabling sync. |
| Restricted, indeterminate, temporarily unavailable or failed account lookup | Keep history closed. None confirms sign-out. |

The [CloudKit adapter](../../Where/WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift) checks the domain around operations that may suspend and again before a write. It centralizes setup, error classification and schema names. The rename to `PersistedDataModelVersion` makes the observed version and its conditional save revision distinct from the version this build understands. The zone, record and existing field identifiers stayed stable.

## Remember what an older build cannot open

The app loads its [receipt](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift) before looking up the account. It keeps the highest version it has seen, even if access was withdrawn or the account changes. For example, a build that understands version 1 and has already seen version 2 stays blocked after sign-out. Otherwise, losing the account could erase the very warning meant to protect the local copy.

The app atomically replaces the receipt outside SwiftData and excludes it from backups. A missing file can be normal on first launch. An unreadable or malformed file blocks access because it may contain a higher version. The new receipt format was still unpublished, so this change needed no migration. Deleting a damaged receipt or resetting user data would destroy evidence.

Knowing a version locally cannot establish that an account has adopted it. If the cloud record is missing, its effective version is 1. Only an eligible recorder may advance it by conditional save. That requires Automatic Recording, Always location permission and an installation that has not been removed. A newer viewer waits. A new installation can choose recording before opening history. Demo cannot publish with simulated permissions or bypass a lockout.

Offline access has a narrower exception. Where must first resolve the same domain. If a subsequent operation fails with a classified temporary error, a verified receipt for exactly this version can suffice when no higher version is known. A local receipt never authorizes offline cloud use.

## Why a successful open can still be discarded

SwiftData chooses whether to mirror to CloudKit when the container opens. Signing in while a local open is suspended therefore changes what kind of container Where needs. Changing a flag on the completed open would leave the wrong services running.

The November 17 review settled Q-03 by tying each opening to a process-local admission. This pairs the domain with a counter that changes when access is withdrawn. Even signing out and back into the same account invalidates the earlier admission.

1. [Bootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) captures admission and resolves storage before it starts opening. Callers waiting on the same open and callers reusing a prepared store must still hold that admission.
2. An account notification or a refresh that notices the change first revokes the old admission. Late verification replies cannot install a decision from before the change.
3. The [monitor](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift) tells the root to mask history and retires the whole group of services using the store. Recording stops before shutdown waits for outstanding work. The replacement can open after retirement and fresh verification.
4. A [real scope](../../Where/WhereUI/Sources/Model/WhereScope.swift) retains its admission too. While retirement drains, neither the UI nor onboarding discovery can reuse it just because the coordinator has recovered.

[Coordinator tests](../../Where/WhereCore/Tests/DataCompatibilityCoordinatorTests.swift) cover a notification before the first check, a higher cached version without shared publication and a return to the same account. [Launch regressions](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift) hold an opening across withdrawal and recovery, both with and without an account change. Review extended the same check to onboarding’s fallback to the active scope.

## What a share draft must prove

In [the merged share model](https://github.com/kyleve/Stuff/blob/1678df6123dc49946284ae1de99b8c2c74050a06/Where/WhereShareExtension/Sources/ShareEvidenceModel.swift), Save required a local check in every build, including Development. The app had to leave a verified receipt for exactly this version before the extension opened the shared store locally. Previews supplied an explicit checker. The extension has no CloudKit entitlement.

By `e7f6b738b`, [device attribution](https://github.com/kyleve/Stuff/pull/577) had added another question. If someone opens a share sheet, resets Where and then taps Save, which installation should get credit? [SharedEvidenceWriter](../../Where/WhereCore/Sources/Evidence/SharedEvidenceWriter.swift) captures the original domain and author authorization, including the installation and data generation. It checks them before opening and again before committing, and verifies the installation inside the transaction. A renewed authorization has a different ID even if the same device returns. [Writer tests](../../Where/WhereCore/Tests/SharedEvidenceWriterTests.swift) cover this later contract.

## Execution record and resume point

The reviewed plan was `a0f844ec9`. [Implementation `ddcc4a2f3`](https://github.com/kyleve/Stuff/commit/ddcc4a2f3e32a3723ff1e3aa34e10a87ccf6a46f) went into [PR #495](https://github.com/kyleve/Stuff/pull/495). The team replied individually to nine access threads and to the question about the deferred model split. It left thread resolution to the reviewer.

| Check at the time | Result |
| --- | --- |
| First build and focused tests | Marking the actor-isolated helper closures Sendable fixed the compile failure. The first selection passed 63 coordinator, receipt, transport, version, launch and build tests. |
| `./test --all --no-generate` | 2,984 of 2,986 iOS tests passed, along with 28 host macro tests. Two demo fixtures assumed immediate local access. Both now verify locally and assert that activation succeeds. |
| Rebuilt affected suites | All 55 passed, including those fixtures, a cold launch with a local receipt and the suspended opening cases. Independent reviewers checked the fixes and other activation callers. |
| Repository checks | Architecture enforcement, host helpers, SwiftFormat, safe symbols, guidance and whitespace passed. No dependency or catalog changes were needed. |

The final focused command was

```sh
./test --no-generate \
  --only WhereCoreTests/DataCompatibilityCoordinatorTests \
  --only WhereCoreTests/DataCompatibilityReceiptTests \
  --only WhereCoreTests/DataCompatibilityAccessTests \
  --only WhereCoreTests/CloudKitDataCompatibilityTransportTests \
  --only WhereUITests/WhereCompatibilityModelTests \
  --only WhereUITests/DemoModeTests \
  --only WhereUITests/DemoModeEnvironmentTests
```

### What the models added

The earlier publication model excluded local operation. The revision added ten local and transition cases, including three intentionally broken cases whose failure traces were inspected. Independent review then found that the models also needed to remember admission across an open and exercise a local viewer with a matching version.

Using the pinned Temurin runtime, the team ran

```sh
TLA_JAVA="$PWD/.build/tla/mise/data/installs/java/temurin-21.0.8+9.0.LTS/bin/java" \
  ./tla-check CompatibilityPublication CompatibilityLockout
```

The first sandbox blocked Java’s local management socket. The authorized rerun and final revisions matched every declared outcome, including the expected counterexamples. Reviewers inspected the new traces. The directories below identify historical runs under `.build/tla/runs/`. The linked specifications record the bounds.

| Model | First run | After review |
| --- | --- | --- |
| [Publication](../../Where/Specifications/CompatibilityPublication/README.md#assumptions-properties-and-bounds) | 30 in `CompatibilityPublication.99savO` | 31 in `CompatibilityPublication.xUKzT9` |
| [Lockout](../../Where/Specifications/CompatibilityLockout/README.md#properties-and-bounds) | 20 in `CompatibilityLockout.E9u5N2` | 22 in `CompatibilityLockout.DbwL0F` |

Publication holds recording eligibility fixed within each run. These checks cannot establish real account delivery timing or the later share transaction behavior. The [overview](README.md#plan-review-and-delivery) records the subsequent full integration pass. This step is complete and supplied the admission and receipt used by [widget access](02-widget-access.md).
