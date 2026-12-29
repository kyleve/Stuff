# Adversarial Tooling Test Plan

This document records the acceptance scenarios for PRs #283, #284, #287, and #288.
Current maintenance rules live in [`AGENTS.md`](AGENTS.md).
Apply the scenarios relevant to a change. The original stack-wide gate is not required for every tooling edit.

This review is behavior-first: prove what each command does without requiring
the reviewer to judge whether its Bash, Python, or Ruby is idiomatic.

For every scenario, record five observable facts:

1. Command and environment.
2. Exit status.
3. Standard output.
4. Standard error.
5. Files, processes, devices, or applications changed.

A test passes because the command behaved correctly, not because its internal
functions returned expected values.

## Contract ledger

| Command | Supported environment | Reads | May mutate | Critical contract |
|---|---|---|---|---|
| `test` | macOS/Xcode, local + CI | manifests, artifacts | build directories | Streams progress and propagates failures |
| `profile` | macOS/Xcode | Xcode results | profiling workdir | Test/build failures abort; reporting failures do not |
| `flaky` | macOS/Xcode | Xcode results | `FLAKY_TESTS.md` | Test failures are data; build failures abort |
| `simulator` | macOS/Xcode | simctl, registry | owned simulators | Never deletes an unowned or wrong-runtime device |
| `icons` | Python, macOS `sips` for images, pinned Tuist for removal | catalogs, manifest, Where audiences | tracked assets | Recover every original or report the saved paths |
| `attribution` | Python, Swift for package manifests, `gh` for generation | pins, package graph, notices | configured reports | Drift check stays offline. Failed retrieval preserves the prior report. |
| `Apple/Apps/Where/upgrade-backup` | Python, macOS/Xcode | original backup, optional mappings, decoder result | new ZIP and private test directory | Preserve existing files. Require a real decoder pass before import. |
| `Apple/Apps/Where/install` | macOS/Xcode/device | signing and device inventory | physical device | Dry run performs no build/install/launch |
| `tla-check` | macOS/Linux-compatible tooling | manifests/specs | retained run artifacts | Pinned tools and honest pass/fail policy |
| `flyover` | macOS/Xcode for capture, Python 3 and Node for tooling | catalog, generated atlas | generated directory | Export retains recovery material. Preview serves only validated files |

The original comparison used `main` before the retained-tooling changes.
Those changes added `--dry-run` modes to the mutating commands.
For later changes, compare against the actual base revision and identify intentional behavior changes.

## Differential review against `main`

Run the old and new implementations against identical fake dependencies and
compare:

- Generated command arguments and environment.
- Output stream selection and ordering.
- Exit status.
- Resulting fixture filesystem.
- Recorded process and device operations.

Normalize only inherently variable values: temporary paths, timestamps, PIDs,
and durations. Required comparisons cover every help path, unknown options,
missing values, scope combinations, process-launch and child failures, TTY and
CI progress, empty and zero-test results, malformed external JSON, and
invocation from outside the repository.

For `test`, `profile`, and `flaky`, fake `xcodebuild`, `xcrun`, `swift`, and
`mise` feed captured logs and JSON into both versions. This proves parity
without requiring a real Xcode run for every policy branch.

## Adversarial scenarios

### Shell and interpreter boundary

Exercise every retained public wrapper with:

- macOS `/bin/bash` 3.2.
- Apple system Python 3.9.
- The pinned mise Ruby.
- A minimal `PATH`.
- `HOME` and `TMPDIR` redirected into temporary directories.
- Paths containing spaces and Unicode.
- `LC_ALL=C`.
- Interactive and non-interactive stdin and stdout.
- Invocation by absolute path from another working directory.

Verify that `--help` exits zero without external tools, devices, or network;
unknown or incomplete arguments fail before work; composable stdout stays
clean; child statuses are preserved; and interruption or a closed output pipe
does not leave a child process alive.

### `test`, `profile`, and `flaky`

Captured Xcode output and xcresult JSON cover:

- High-volume stdout and stderr.
- Split UTF-8 and unexpected bytes.
- Unknown xcresult node kinds.
- Nested suites and parameterized tests.
- Missing duration, result, and name fields.
- Truncated or malformed JSON.
- Xcode success with zero matching tests.
- Xcode failure without a result bundle.
- Reporting failure after a valid test run.
- Snapshot timing without a cached count.
- Cached tests without image counts.
- Stale cached totals that are exceeded.
- Partial flaky-suite and tight-loop results.
- Tests that always fail versus genuinely alternate pass and fail.

Policy invariants:

- `test`: any selected test failure or zero-test run fails.
- `profile`: build and test failures fail; a report parser failure warns and
  continues.
- `flaky`: test failures become observations; only infrastructure or build
  failure aborts.

### Simulator ownership

Fake `xcrun` and temporary registries cover:

- Same name on different runtimes.
- Duplicate same-name devices on one runtime.
- Missing, malformed, unwritable, and stale registry entries.
- A registered UDID renamed or moved to another runtime.
- An uninstalled runtime.
- Interrupted creation before registration.
- Failed registration after successful creation.
- Failed device and registry deletion.
- Active and abandoned locks.
- Concurrent first-time resolution from several processes.
- A prune paused while another process replaces the claim.
- Killing the parent while a mutating child still holds the kernel lock.
- A blocked boot while another caller resolves the same device.
- `--delete`, `--recreate`, and `--prune --dry-run`.

No destructive `simctl` call may occur unless checkout, registry entry, UDID,
name, and runtime all agree. Keep the claim if any other device has the same
name on that runtime, even when unavailable. Check again after deletion.
Repeat lookup and cleanup to prove the second device stays unowned.

### Transactional mutations

Inject failures before any rename, after each rename, during rollback, during
backup cleanup, with a missing staged file, with symlinked targets or parents,
with an unreadable directory, across filesystems, with unknown manifest
metadata, and with malformed, truncated, or wrong-size PNGs.

Interrupt between moving an original and installing its replacement.
Check a directory with relative links that resolve only at its final location.
Exercise a near-limit filename, overlapping paths and a failure restoring several changes.
After an apply failure with successful rollback, all original values must remain intact.
If cleanup fails after commit, preserve the complete new state.
Report the remaining backups.

If rollback itself fails, report both failures and preserve recovery material.
Do not claim that restoration succeeded. Guard: `test_surfaces_apply_and_rollback_failures_together`.

Reject repeated JSON fields and names that collide after Unicode normalization.
In temporary catalogs, try to remove a computed primary, Classic and an ambiguous entry.
Include a fourth audience. Use different asset and preview names. Verify refresh covers
Classic, missing dark artwork or resize failure preserves earlier previews and tinted images stay out of previews.
A dry run checks all outputs but leaves every destination alone.

### Where backup verification

Use synthetic backups and never import them. Race the exclusive destination, change a
saved ZIP during verification and substitute an unrelated passing result. Kill the
supervisor or suppress its shutdown confirmation. Keep the private files until the
writers are known to have stopped. If cleanup also fails, preserve the child status
and identify the workspace without showing record data.

### Flyover export and preview

Cover unsafe output aliases, replacement races, invalid markers, incomplete
manifests, missing or extra images, symbolic links, path traversal, paths with
spaces, automatic ports, occupied ports, loopback and LAN binding, and clean
Control-C shutdown.

The preview server must expose only files in its validated allowlist. It must
limit listeners to loopback and available Tailscale IPv4 unless the user selects LAN access.

### Installers

For `Apple/Apps/Where/install`, cover unset teams and malformed mise configuration;
empty, malformed, and schema-shifted `devicectl` JSON; mixed device families;
no, exact, and ambiguous matches; unusual names; confirmation EOF; list,
build, install, and launch failures. Evaluate computed Tuist settings and
reject ambiguous schemes or conflicting primaries before building. Pause two
same-named checkouts at the build boundary and inspect the installed paths.
Run the DerivedData cleaner for one of them and keep the other build.
A dry run checks settings and inventory without project generation, build,
installation or launch.

Installer unit and command tests use temporary destinations. Public commands
that target a physical device use dry-run or fake-process
paths unless a real operation is explicitly approved.

### TLA and generators

Cover manifest path traversal, missing modules and configurations, duplicate
cases, unknown expectations, TLC checksum mismatch, interrupted download,
missing Java or mise, translator and TLC statuses, absent expected-failure
text, source changes during execution, concurrent first-time cache population,
byte-identical region and attribution output, and output permission and disk
write failures.

## Mutation review

The suite must catch representative temporary mutations:

- Restore `rm_f` or `rm_rf` where failure must be visible.
- Change exact device matching to substring matching.
- Delete runtime validation.
- Make `--dry-run` perform one real operation.
- Drop `pipefail`.
- Convert a child failure to exit zero.
- Ignore malformed JSON.
- Remove rollback of the second icon catalog.
- Treat zero tests as success.
- Route simulator diagnostics to stdout.

Mutations are never committed. Record which test killed each mutation. A
surviving important mutation identifies a test gap.

## Real-environment smoke tests

After fixture tests pass, run the smallest real operations:

- `./simulator --no-boot`
- `./simulator --list`
- `./profile --tests-only --no-snapshots`
- `./flaky --suite-runs 1 --iterations 2 --no-update`
- Icon add and remove dry runs.
- `./Apple/Apps/Where/install --dry-run`

Then run the repository's full macOS gate:

```bash
mise install
./xcode --no-open
./swiftformat --lint
./shellcheck
./test --everything
```

CircleCI exercises the rebased stack tip in a clean VM, including non-TTY
progress and artifact handoff.

## Stack execution order

Add a test to the earliest PR that owns its behavior:

1. PR #283: ShellCheck, TLA, generators, and interpreter portability.
2. PR #284: Xcode reports, progress, and failure policies.
3. PR #288: simulator ownership, locking, and concurrency.
4. PR #287: transactions, icons, and installers.

After each layer, rebase the layers above it. The stack tip runs the complete
suite.

## Harness constraints

- Prefer temporary directories and tiny fake executables.
- Share a fixture helper only after three tests need it.
- Add no external testing dependencies.
- Name the production failure each test prevents.
- Simplify a harness that grows larger than the policy it tests.
- Keep real destructive operations out of automated tests.

## Acceptance criteria

The stack is ready only when:

- Public behavior matches `main`, except documented additions.
- All important mutations are caught.
- Every injected failure remains observable.
- Successful rollback restores the original state; failed rollback remains observable with recovery material retained.
- Simulator deletion always requires exact ownership.
- Dry runs produce no mutation.
- Apple Bash 3.2, system Python 3.9, and pinned Ruby all pass.
- Commands work from local and CI-style environments.
- Every rebased PR has fresh required checks.

## Mutation evidence

These mutations were applied locally, the named test failed, and the mutation
was removed before commit:

| Removed or weakened behavior | Test that killed the mutation |
|---|---|
| Treat a successful Xcode run with zero tests as success | `test_test_rejects_a_successful_xcode_run_that_matched_zero_tests` |
| Replace the `xcodebuild` pipeline status with zero | `test_test_preserves_xcode_failure_through_the_progress_pipeline` |
| Ignore a failed `tee` or progress stage after successful Xcode | `test_test_surfaces_a_progress_process_failure_after_xcode_succeeds` |
| Trust a schema-shifted xcresult root instead of validating it | `test_tolerates_unknown_nodes_parameterized_names_and_missing_fields` |
| Match simulator names by substring | `test_near_match_name_never_counts_as_owned_or_claimable` |
| Flatten runtimes before validating a registered simulator | `test_rejects_registry_metadata_or_runtime_drift` |
| Let `--prune --dry-run` execute `simctl delete` | `test_prune_dry_run_and_delete_use_the_exact_registered_target` |
| Ignore registry removal errors | `test_forget_surfaces_removal_failures_and_preserves_a_changed_claim` |
| Bypass the kernel lock during concurrent first resolution | `test_concurrent_first_resolution_creates_and_records_exactly_one_device` |
| Suppress errors removing committed backups | `test_cleanup_failure_never_rolls_back_an_already_committed_value` |
| Skip one applied entry while rolling an icon mutation back | `test_mid_commit_failure_restores_catalogs_and_manifest` |
| Commit an icon add while `dry_run` is true | `test_add_dry_run_validates_every_output_without_mutating` |
| Drop existing icons on add | `test_add_preserves_metadata_and_uses_swift_string_identity_for_ids` |
| Protect only the first three audiences | `test_even_a_removal_preview_protects_every_evaluated_audience` |
| Accept repeated fields while reading a manifest | `test_repeated_manifest_fields_cannot_silently_replace_the_catalog` |
| Fold before normalizing combining marks | `test_canonical_ordering_precedes_case_folding_for_combining_letters` |
| Publish an indexed, interlaced or low-depth Flyover capture | `test_non_native_encodings_remain_valid_for_other_consumers` |
| Accept a symlinked source application bundle | `test_rejects_missing_malformed_and_symlinked_source_bundles` |
