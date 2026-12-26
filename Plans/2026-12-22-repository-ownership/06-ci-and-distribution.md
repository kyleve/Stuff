# 06 · Simplify CI and distribution

**Status** · `complete` · [STU-407](https://linear.app/kve/issue/STU-407) · [Revision and requirements](README.md#review-and-delivery)

## Summary

Routine PR events launched redundant distribution jobs, and Tool Tests spent minutes installing unused dependencies.

1. **Plan distribution once per event and retire related channels together.** A PR that was never eligible needs no catalog write.
2. **Skip an app archive only when all relevant changes have shipped.** An older unpublished fix still requires a build.
3. **Limit setup to the tools in use and run Python and Ruby together.** Either runner can fail the job.

## Which events should cause work?

Opening and closing [#810](https://github.com/kyleve/Stuff/pull/810) each ran seven distribution jobs. [Tool Tests on #811](https://github.com/kyleve/Stuff/actions/runs/51162241138/job/158010570850) took 19m18s, including 11m26s for Python and 2m14s for npm and Bundler.

Use the [tool groups](03-developer-tools.md), [Apple layout](04-apple-and-specifications.md) and [landed selectors](05-weekly-audit.md#cutover). The weekly audit and remaining phase 05 samples stay independent. [US-01–04, R-03, R-09–12](README.md#requirements) and [X-01–05](README.md#not-required-and-explicitly-avoided) apply.

| Event | Expected outcome |
| --- | --- |
| PR was never eligible for installation | One planner, no catalog write or deployment |
| Remove the label with two active channels | One write and one Pages request. Keep both release histories. |
| Web-only push after the last native change shipped | No new app archive |
| Same push while a native fix remains unpublished | Build the affected app |

## Steps

1. **Plan distribution once.** Queue manual and event runs together per PR or main. Recheck live eligibility before publication and on each catalog retry. Retire active and status-only channels together, including disabled or removed apps. Recover a missed deployment without rewriting the feed. Keep per-app progress, failure handling and IPA verification.
2. **Remove obsolete CI paths.** Retire superseded worker flags, host routing and rollout controls. Keep full comparison, empty web verification, required checks and historical cost evidence. Update checkout and mise.
3. **Shorten Tool Tests.** Infer dependency setup from consumers. Preserve real Git, shell and production rendering checks while testing routing combinations directly. Run Python and Ruby together only if faster with complete, isolated results. Keep previews and reuse checks aligned.
4. **Select archives from dependencies.** On a normal main push, load SwiftPM and Tuist on a Mac at that trusted revision. Check the push and the full range since each app’s last verified release against its signed targets, extensions, libraries and resources. Keep builds on uncertainty or pending or failed state. Validate nested source directories, reject links and never evaluate PR manifests. Manual requests and installable PRs retain their gates. CircleCI owns signing.

## Acceptance and recovery

Use temporary histories and fake providers. Exercise stale events, relabeling during a write conflict and deployment recovery with deterministic tests. No existing protocol model owns distribution. Revert a failing step with its workflow and readers. Restore full setup or all eligible archives if evidence is incomplete.

## Execution

- Distribution and routing fixtures passed. Review caught a Python module identity mismatch during retirement and a bad source path blocking valid siblings. The command entry point and workflow conditions now cover both.
- Across 140 matched Python cases, summed local time fell from 122.0s to 71.7s. Running both languages together took 291s versus 379s serial on the same Mac. All 1,028 Python and 154 Ruby cases passed in both trials, plus two more regression cases in the concurrent run. Either runner failing fails the job.
- Without npm or Bundler installs, the Reports route passed 74 cases, 81 CircleCI helpers, 85 snapshot shard assignments and empty Ruby verification. Flyover keeps npm and InstallerKit keeps both installs. All 17 RegionKit converter tests passed separately.
- A two-app fixture retained only the app with an unpublished change. Fourteen comparisons using main’s real manifests and synthetic Git history confirmed site skips, shared library and widget builds, and the unpublished native change case.

The final local run of `python3 -m Tools.CI.ci_observation tools` passed 1,031 Python and 155 Ruby tests in 5m00s. The job verifier reconciled all groups, both named publication cases, CircleCI helpers and the shard plan. Lint, eight lint guards and guidance checks passed. No live feed, label or signing changes were made in rehearsal.

## Outcome

[PR #812](https://github.com/kyleve/Stuff/pull/812) delivers phase 06 and its [named revision](README.md#review-and-delivery). The implementation and local verification are at `545da72e9`. Hosted CI will measure the new Tool Tests job. Distribution uses trusted main, so its first live run with this controller follows merge.
