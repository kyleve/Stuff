# When Where checks the iCloud data version

When can launch skip a second version read, and will an active phone keep
checking if silent notifications stop?

**Verified for these model bounds and assumptions.** Launch can share a recent
success. Once another verification starts, every caller joins it, even if the old
decision still permits access. A phone that stays active keeps requesting checks
after external requests stop, provided the timer and verification tasks make progress.
The model checks when Where requests verification. CloudKit can still be unreachable.

```sh
./tla-check CompatibilityRefresh
```

The 2026-12-18 baseline rerun at `aff98d4b1fe823ac375ac4be0dd84813a98813bb`
matched all 15 expectations and the recorded counts below
(`.build/tla/runs/CompatibilityRefresh.3x8uJF/`).
[CompatibilityCheckpoint](../CompatibilityCheckpoint/README.md) extends this
check to local progress with no fairness for identity lookup and to racing
history imports. Run `./tla-check CompatibilityCheckpoint` separately.

## Where the decision happens

The model follows [the Swift changes at `7bdcb2ed0`](https://github.com/kyleve/Stuff/commit/7bdcb2ed078d0b9df0677efab079bc7dbc00fe46).
Consider a launch that just verified access. A push arrives before the store opens.
While that read is running, the coordinator still reports the previous decision.
If launch trusted that decision alone, it could proceed just before the push
revealed an incompatible version.

The main actor chooses whether to join, reuse, or start work synchronously at
`Request`. A handle remains installed from task creation until its owner clears it
or access is revoked. Even a caller that requests fresh verification can join a
finished task during that brief cleanup window. The five-second limit applies
when reusing a result without a handle. It imposes no deadline on a running task.

| Model state and action | Swift behavior |
| --- | --- |
| `active`, `activation`, `promoted` · `SceneChange`, `EnterForeground`, `AfterPromotion` | [RegularApplicationRuntime](../../Where/Sources/RegularApplicationRuntime.swift#L255) starts the foreground timer and queues activation. [LifecycleRunner](../../../Shared/LifecycleKit/Sources/LifecycleRunner.swift#L227) changes its reason before the new drive finishes. Losing activity cancels the pending caller. When an already promoted app returns, it requests verification in the same main-actor step. |
| `inputs` · `ExternalRequest` | [CompatibilityGate and ResolveScopeStep](../../WhereUI/Sources/Launch/WhereLaunchSteps.swift) can each request launch reuse. The direct path groups compatibility pushes, remote imports, Retry, setup discovery and [ordinary scope resolution](../../WhereUI/Sources/Model/WhereModel.swift#L592). Account changes can invalidate a check during any of its awaits. |
| `decision`, `stamp`, `handle` · `Request`, `LeaveReuseWindow`, `PublishResult` | [DataCompatibilityCoordinator](../../WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L91) clears the timestamp when starting a check. A successful receipt save records a fresh instant. The instant can outlive an account change, so reuse also requires a verified decision. Cancellation leaves the decision unchanged. |
| `FinishTask`, `ClearHandle` | The verifier publishes before its task returns. A joiner can resume before the creator clears the handle. Revocation detaches the old handle immediately. Epoch checks prevent its late cleanup from clearing a replacement. |
| `interval`, `poll` · `Publish`, `ReplaceTimer`, `FirstWait` | [WhereCompatibilityModel](../../WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift#L43) handles a decision change synchronously. A different interval cancels the prior timer. An equal interval preserves the existing wait, including a poll already awaiting verification. Inactivity removes the owner. |
| `obsolete` · `Wake`, `CheckCancellation`, `LateWake`, `NextWait` | [The polling loop](../../WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift#L126) checks cancellation after sleep. A wake can be ready when its owner is replaced. A check already requested can still publish. A surviving poll may have to wait for a detached check to return before sleeping again. |
| `fault`, `joinedPending`, `witness` | Observations used only by TLC. They capture the dispatch decision, a launch joining a possible revocation, and the outcomes used by the reachability checks. |

## What TLC checks

- `JoinBeforeReuse`, `OnlyFreshLaunchReuse` and `NoRepeatLaunchRead` check the route
  at request time. Without a handle, only a launch request with a verified result
  at most five seconds old can skip a read. Every other request starts a check.
- `OneForegroundTimer`, `WaitBeforePolling` and `NoCancelledPoll` check timer ownership,
  the initial wait and late wakes. `RecoveryCadence` requires 600 seconds while
  verified, 30 while waiting for a recording device, and 60 while checking, offline
  or otherwise blocked. Switching from verified to offline shortens the wait even
  though both decisions allow access.
- `FallbackContinues` requires an app that remains active to repeatedly start new
  checks and return to sleep. Weak fairness applies to starting the timer, waking,
  resuming the loop, publishing a result, finishing a task and clearing its handle.
  A continuously enabled step must eventually run. A stuck verification or an
  indefinitely suspended app falls outside that assumption. There is no fairness
  assumption for pushes, successful reads, user actions or completing setup.
- `TypeOK` covers every variable. TLC checks deadlocks. An inactive app with no
  installed handle may stay idle indefinitely.

## Bounds and assumptions

`MaxInputs` counts changes in aggregate scene activity, requests from outside
the timer and activation tasks, and account invalidations. Each activation
can also issue one request. Repeated identical scene phases have no effect.
TLC explores all orderings within the input bound. Polls and verification
completions can repeat indefinitely. No state constraint truncates the search.

The clock can cross the reuse cutoff between actions. Wakes are independent
of that clock, so the model checks the selected interval and ordering without
predicting elapsed time. It retains one representative cancelled wake. Since
a cancelled wake has no effect, any one of several late wakes can stand for
the first that would incorrectly request work. Sleep cancellation that throws
simply exits.

Launch callers can arrive independently. The model does not replay the entire
launch plan, count CloudKit operations, or assume notification delivery. It
collapses the transport and persistence awaits into a pending check that can
succeed, fail, wait for a recorder, fall back to an offline receipt or be cancelled.
To avoid assuming a particular receipt history, the model permits offline fallback
after any decision. For example, an attempt to replace a saved grant with a blocked
receipt can fail. This permits some sequences that a particular receipt would rule
out. [CompatibilityPublication](../CompatibilityPublication/README.md) checks receipt
and publication rules separately. [CompatibilityLockout](../CompatibilityLockout/README.md)
covers stale completions, scope admission and retirement. This model assumes their
epoch guards and stops at the decision to request work. It makes no claim about
foreground promotion racing with teardown or the time until history is visible.

## Evidence

The two current configurations exhausted their queues with no safety, progress
or deadlock failures. Each deliberately broken variant was **falsified** by its
named property. The last three cases negate a target state on purpose. Their
traces establish that the current model actually reaches those situations.
All cases except `CurrentMoreInputs.cfg` use three inputs. The larger run uses five.

| Configuration | Generated / distinct / depth | Result or observed sequence |
| --- | ---: | --- |
| `Current.cfg` | 56,170 / 10,837 / 38 | All properties passed. |
| `CurrentMoreInputs.cfg` | 167,070 / 25,192 / 39 | All properties passed. |
| `AlwaysRead.cfg` | 575 / 207 / 6 | `NoRepeatLaunchRead` failed when launch started another read immediately after a success. |
| `TrustOldGrant.cfg` | 1,099 / 368 / 7 | `JoinBeforeReuse` failed when a new verification started and launch used the earlier grant. |
| `IgnoreExpiry.cfg` | 1,094 / 368 / 7 | `OnlyFreshLaunchReuse` failed when launch reused an expired result after cleanup. |
| `ReuseOnReturn.cfg` | 5,868 / 1,551 / 12 | `OnlyFreshLaunchReuse` failed when a foreground return reused a poll that finished while activation was queued. |
| `ReuseOnPush.cfg` | 576 / 207 / 6 | `OnlyFreshLaunchReuse` failed when a direct request reused the previous success. |
| `TrustStamp.cfg` | 250 / 102 / 5 | `OnlyFreshLaunchReuse` failed when an account change blocked access but launch trusted the surviving timestamp. |
| `EagerPoll.cfg` | 12 / 9 / 3 | `WaitBeforePolling` failed when the foreground timer requested a check on startup. |
| `KeepLongWait.cfg` | 1,596 / 530 / 8 | `RecoveryCadence` failed when offline access kept the ten-minute interval. |
| `MatchInterval.cfg` | 1,021 / 353 / 7 | `NoCancelledPoll` failed when the phone went inactive and returned with the same interval. The old wake requested work. |
| `SkipPoll.cfg` | 5,677 / 1,281 / — | `FallbackContinues` failed. The active timer woke and slept forever without requesting another check. |
| `JoinedRevocation.cfg` | 1,902 / 585 / 8 | Launch joined a pending check that then withdrew access. |
| `PollRecovery.cfg` | 3,945 / 1,107 / 10 | A 30-second poll restored verified access and scheduled a ten-minute wait. |
| `DrainingPoll.cfg` | 525 / 195 / 6 | Invalidation detached a poll’s check while the 60-second interval stayed in effect. |

Safety counterexamples stop the search early. TLC reported a cycle for
`SkipPoll.cfg` without a graph depth. The run used PlusCal 1.11, TLC 2.19
(`tla2tools` 1.7.4, revision `5a47802`) and Temurin 21.0.8+9.
The root checker verified the tools JAR against SHA-256
`936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`.
Translation succeeded in `.build/tla/runs/CompatibilityRefresh.c8iZ4B/generated/CompatibilityRefresh.tla`.
Each run retains its own logs and `summary.json` alongside the generated directory.

The [coordinator tests](../../WhereCore/Tests/DataCompatibilityCoordinatorTests.swift#L245)
exercise reuse, expiry and an overlapping revocation. The [runtime tests](../../Where/Tests/WhereRuntimeActivityTests.swift#L46)
count reads through promotion and reactivation. The [monitor tests](../../WhereUI/Tests/WhereCompatibilityModelTests.swift#L445)
drive missed pushes and interval changes with a controllable timer.
Recheck the mapping and rerun TLC when these entry points or task boundaries change.
