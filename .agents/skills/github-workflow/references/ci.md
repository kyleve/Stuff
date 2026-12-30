# GitHub workflow: ci

## CI

- Start with `gh pr checks <pr>` to identify the failing provider, check, and
  job URL. Use GitHub Actions logs for GitHub-hosted checks.
- For a failed CircleCI check, use the repository-owned
  `./circleci-artifacts <job-uuid-or-url>` script instead of scraping the web
  UI. It downloads the job bundle to
  `.build/circleci-artifacts/<job-uuid>` by default and requires an
  authenticated CircleCI CLI.
- For image failures open `snapshots/diagnostics/` on a snapshot worker
  or `build-ios-tests/diagnostics/` on a serial builder. Start with
  `test-output/snapshots-<index>/diffs.jsonl` and the test log in that
  directory. Inspect the corresponding actual and reference images under
  `snapshot-images/` before recording any reference.
- Before writing a fix, run `git fetch origin main` and check whether `origin/main` already addresses the same failure.
- **Don't block the conversation polling CI.** Report what's running and hand
  the turn back. Delegate a genuine watch to a background subagent.
