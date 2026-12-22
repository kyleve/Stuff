# 06 · Simplify CI and distribution

**Status** · `executing` · [STU-407](https://linear.app/kve/issue/STU-407) · [Revision and requirements](README.md#review-and-delivery)

Opening an ordinary PR should leave the installation site alone. An edit in Tools/Reports should run those tests and the tests of tools that use the report. A web edit should trigger a Where build only if the app needs one, including when an earlier native change never reached testers.

Use the [tool groups](03-developer-tools.md), [Apple layout](04-apple-and-specifications.md) and [landed selectors](05-weekly-audit.md#cutover). The outstanding 05 samples remain independent. [US-01–04, R-03, R-09–12](README.md#requirements) and [X-01–05](README.md#not-required-and-explicitly-avoided) apply. Leave the weekly audit and historical catalog entries alone.

| Event | Expected outcome |
| --- | --- |
| PR was never eligible for installation | No catalog write or deployment |
| Remove the label with two active channels | One write and one deployment. Keep both release histories. |
| Web-only push after the last native change shipped | No new app archive |
| Same push while a native fix remains unpublished | Build the affected app |

On [#810](https://github.com/kyleve/Stuff/pull/810) opening and closing an ordinary PR each ran seven distribution jobs. [Tool Tests on #811](https://github.com/kyleve/Stuff/actions/runs/51162241138/job/158010570850) took 19m18s, including 11m26s for Python and 2m14s for npm and Bundler.

## Steps

1. **Plan distribution once.** Queue manual and event runs together per PR or main, preserving pending events across stale retries. This serializes each app in the channel. Update the local contract. Trusted main resolves enabled apps and live eligibility before creating an archive matrix. Retire active or status-only channels (even for disabled or removed apps) together in one catalog write and one Pages request. Preserve release history, in-flight state checks, conflict retries and deployment recovery. Keep immediate per-app progress, independent failures and signed IPA verification on real builds. Recheck eligibility under the channel lock. Retry a missed deployment even when the previous catalog write succeeded.
2. **Remove obsolete CI paths.** Retire unused web host routing, duplicate flags and old rollout controls. Keep full rollback, live coverage, historical cost evidence, empty web proof and required names. Update the deprecated checkout and mise actions together with workflow tests.
3. **Shorten Tool Tests.** Derive setup from selected consumers, keeping full setup on uncertainty. Test routing combinations directly and retain real Git, shell and production rendering boundaries. Keep the job catalog, previews, evidence and nightly reuse aligned. Check Reports without npm or Bundler, Flyover with npm, InstallerKit with both, empty Ruby and named publication cases. Measure serial versus concurrent Python and Ruby once with isolated outputs. Keep concurrency only if faster with complete results and correct failure propagation.
4. **Select archives from dependencies.** Replace Where Dev’s special exemption for Subway Mosaic edits. On a normal main push load the SwiftPM and Tuist graph on a Mac at the exact trusted push SHA. Never evaluate PR manifests. Walk from each registered app and its extensions to the inputs changed since its last verified release. Require safe history, source availability and known ownership. Build on ambiguity, changed build inputs or failed or pending builds. Support nested registrations and existing branch-only apps. Check missing directories and symlinks in the registry, Git tree and signing preflight. Manual and installable PR builds keep their gates.

## Acceptance and recovery

Use temporary repositories and fake providers for no-op, close, relabel, overlapping writes, stale SHA, failed deployment and retries. Verify one planner and no mutation for a never-installable PR. Check mixed apps, missing history, shared code, resources, moved files and an unpublished native edit followed by a web edit. Run `python3 -m Tools.Testing.tool_tests`, the CircleCI helper suite, focused Reports and workflow fixtures, lint and guidance checks. Compare case inventories, times and required jobs against [#811](https://github.com/kyleve/Stuff/pull/811). Keep signing on CircleCI. No live label, feed or signing mutations during rehearsal.

Revert a failing step with its workflow and readers. Restore full preparation or all eligible archives if proof is incomplete. Existing per-channel serialization and catalog conflict checks remain the coordination guarantees. Exercise them with deterministic interleavings. No existing protocol model owns distribution.

## Execution

1. Ran 72 offline planner, app, feed, push-history and workflow cases. Verified one matrix, no work for an empty channel, status cleanup, relabel on conflict and dispatch recovery.

2. Removed the old web host route, duplicate worker outputs, test-only switch and legacy comparison formats. Retained full comparison and current evidence. Passed 180 focused CI tests, 81 CircleCI helper tests and 48 workflow tests after upgrading checkout and mise.

3. On the same Mac the 140 matched Python cases fell from 122.0s to 71.7s summed across cases. Running the languages together took 291s versus 379s serial. All 1,028 Python and 154 Ruby cases passed in both trials, plus two new regression tests in the concurrent trial. Kept concurrency with isolated results and tested failure of either process. A Reports checkout without npm or Bundler installs passed 74 cases, 81 helpers, 85 shard assignments and explicit empty Ruby verification. All 17 RegionKit converter tests passed separately.

4. The planner now checks the trusted graph once per main push and keeps uncertain builds. Passed 51 planner, graph, registry and workflow tests, four signing preflight cases and five route checks. The two-app fixture selects only the unpublished native edit across a later web push. A bad source path blocks that app while verified siblings proceed.

## Resume point

Implement steps 1–4 in order. Record verification and delivery here.
