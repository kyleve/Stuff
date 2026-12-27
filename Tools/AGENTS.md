# Developer tooling

`Tools/` owns importable policy implementations for the repository's public
commands. Read the [repository rules](../AGENTS.md) and [tooling overview](README.md).
These rules also apply when changing a root command or installer that calls this directory.

## Ownership

- Use `Tools.repository.repository_root` (Python) or `Repository.root` from `Tools/repository.rb` (Ruby) for checkout resources. Resolve from the source file, not the current directory or a fixed parent count.

- A thin root launcher selects the checkout and forwards arguments and status.
  For Python commands, its entry module owns help, arguments and orchestration.
  Keep bootstrap with the caller and policy in importable functions with direct tests.
  Preserve each command's failure policy when sharing parsers.
- Follow [state modeling](../.agents/references/modeling-state.md) for Python and Ruby workflows and decisions with mutually exclusive outcomes. Validate incoming records at runtime. Type hints and field names alone cannot enforce the allowed combinations.
- Keep imports free of command execution. Do not turn this private directory
  into a new command framework or distributable package. [InstallerKit's catalog](InstallerKit/AGENTS.md)
  is a private workspace member. Check its installed form alongside the retained suites.
- Parse help and usage errors before requiring tools, devices, or network access.
  [Signing](InstallerKit/README.md#automated-signing-setup) may look up its pinned Python with mise first.
  Keep help independent of the bundle, signing credentials and installation.
  Preserve composable stdout, diagnostic stderr, child status, and interruption handling.

## Mutations

- Validate all destinations and staged sources before moving the first path.
  Use [`Tools.file_transaction.apply`](file_transaction.py) when changes to several paths must commit together in Python.
  Agent installation still uses [`FileTransaction`](file_transaction.rb).
- Keep backups until every replacement commits. On apply failure, restore changed paths.
  If rollback fails, retain recovery material and report both errors.
  After commit, report cleanup failures without attempting rollback.
  Defer handled interruptions across renames and recovery. Keep backups outside disposable staging.
  Guards: [Python](Tests/test_file_transaction.py) and [Ruby](Tests/file_transaction_test.rb).
- For icon removal read every Where primary with [Tuist](../Apple/Apps/Where/Tools/audiences.py), even for a dry run.
  Keep project evaluation out of list, add and refresh. Use each manifest entry’s own app and preview names.
  Guards: [command](../Apple/Apps/Where/Tools/Tests/Commands/test_icons.py) and [catalog](Icons/Tests/test_catalog.py).
- Before deleting a checkout's simulator, require a registry claim for that checkout, device model, and OS.
  Match the claim's UDID, expected name, and runtime to `simctl` inventory.
  A matching name alone never authorizes deletion or transfer of a stale claim.
  Keep a claim if any other device shares its name and runtime, even when unavailable.
  Otherwise the next lookup could adopt a different device after deletion or pruning.
  Recheck the saved claim and full inventory under the same owner lock before changes.
  Guard: [test_simulator_registry.py](Environments/Tests/test_simulator_registry.py).
- Remove DerivedData only when its regular `info.plist` identifies the owning checkout through `WorkspacePath`.
  Reject ownership paths with `..` components before resolving or normalizing them.
  Preserve shared caches, linked directories, and caches without usable ownership metadata.
  For orphan removal, require an absent checkout under an available Codex worktree root, including the legacy root.
  Treat only a missing-path error as checkout absence. Propagate permission and other inspection errors before removal.
  Recheck resolved ownership, directory identity, and checkout absence before removal.
  Run cleanup with stable checkout and cache paths. Validation and deletion do not coordinate concurrent path changes.
  Guards: [test_worktree_cleanup.py](Environments/Tests/test_worktree_cleanup.py) and [test_worktree_command.py](Environments/Tests/test_worktree_command.py).
- Keep dry runs free of the mutations they preview. Test the public command
  with fake processes and temporary destinations, not developer devices or installed apps.
- Propagate simulator creation failures before recording ownership, including failures that write diagnostics to stdout.
  Guard: `SimulatorCommandTests.test_interrupted_creation_never_records_an_owner`.

## Snapshot shard plans

- Discover each snapshot source root from its owning target's literal source array, including multiline arrays with shared support files. Reject unsupported declarations without borrowing the next target's sources. Guard: `test_snapshot_shards.py`.
- Keep measured timings in balance reports, not the persisted execution plan.
- Preserve assignments unless intake, the improvement threshold, or an explicit shard-count change requires an update.
  Guard: [test_snapshot_shards.py](Testing/Tests/test_snapshot_shards.py).

## CI validation

- Run the complete [validation matrix](README.md#continuous-integration) for every PR targeting main directly and every main push. Upper PRs keep guidance and lint. The `NO-CI` title marker applies only to PR validation. Keep manual and publication gates independent.
- Keep the required check names stable. Check both parents before executing the PR merge on CircleCI. Keep privileged archive and publication jobs on trusted main. Guards live in [test_ci_workflows.py](CI/Tests/test_ci_workflows.py) and [test_circleci_pipeline.py](Tests/test_circleci_pipeline.py).
- Verify actual results against the full native inventory, including grouped bundles and the empty intake shard. Keep website checks in the required CircleCI workflow. See [the coverage tests](../.circleci/Tests/test_verify_coverage.py) and [web worker tests](CI/Tests/test_web_worker.py).

## Agent skills

- Validate every manifest entry before installation. Exclusions are relative paths within the selected upstream skill directory.
- Install exactly one root `SKILL.md` with the manifest name. Reject symlinks and nested entry points after exclusions.
- Repair invalid installations at the pinned revision. Stage and validate each candidate before replacing its directory and manifest through `FileTransaction`.
  Guards: [agent_skill_installer_test.rb](Agents/Tests/agent_skill_installer_test.rb), [sync_agents_test.rb](Agents/Tests/sync_agents_test.rb), and [sync_agents_command_test.rb](Agents/Tests/sync_agents_command_test.rb).
- Keep Claude skills as relative links to canonical folders. Remove only marked generated instructions and replace only matching skill copies or recognized links.
  Reject conflicting local content and linked parent directories before mutation. Guard: [agent_compatibility_test.rb](Agents/Tests/agent_compatibility_test.rb).
- Keep `--check` read-only and offline. Allow absent external installations and skill links, but reject legacy copies and incorrect links.
  Count UTF-8 bytes with directory override precedence. Check Markdown links from both canonical and Claude skill paths.
  Guards: [agent_guidance_test.rb](Agents/Tests/agent_guidance_test.rb), [agent_markdown_test.rb](Agents/Tests/agent_markdown_test.rb), and [sync_agents_command_test.rb](Agents/Tests/sync_agents_command_test.rb).

## Prototype servers

Use Astro's own background lifecycle and the shared `astro_site.py` launcher.
Keep status read-only; distinguish missing or dead processes from inspection errors.
Before reuse or stop, require the Astro command, absolute project argument, and working directory to agree.
Discover and HTTP-check current network addresses at handoff; cached startup URLs are not current evidence.
Guards: [test_prototype.py](Web/Tests/test_prototype.py) and [test_prototype_command.py](Web/Tests/test_prototype_command.py).

## Static sites

The three Astro sites share the root npm workspace and [launcher](Web/astro_site.py).
Keep each site's data and output checks with its builder. The caller chooses where to mount the result.
Keep generated Astro and Vite state isolated per invocation.

## Flyover publication

- Keep app registration in `.github/flyover-apps.json`. Keep CircleCI credentials on the GitHub controller, not the capture worker.
- Skip shared cache restore and save for publication builds. Guard: `test_flyover_workflows.py`.
- Report only error categories and HTTP status codes from credential-bearing CircleCI controllers. Never print arbitrary exception text, headers, or response data.
- Bound CircleCI discovery retries with the polling deadline. Close discarded HTTP error responses before retrying. Keep job and artifact HTTP failures visible. Guard: `test_circleci_pipeline.py`.
- Reserve the main commit before starting a shared Mac. A lost reply can hide a successful start. Never replay it or rerun the worker directly. Guard: `test_flyover_distribution.py`.
- Retry only a failed hosted command, in fresh staging for that app. Discard everything it wrote. Keep successful siblings independent. Guard: `test_flyover_ci.py`.
- Verify each immutable capture against the requested app, clean revision and default profiles at every handoff. Reject unsafe ZIP paths and oversized inputs. Keep website files out of capture ZIPs.
- Rebuild the complete Pages tree for each deployment attempt. After confirmed deployment only, protect seven days plus each app’s deployed and newest releases. Never delete tags, drafts or unrelated releases. Guards: `test_pages_deployment.py` and `test_flyover_retention.py`.
- Keep filesystem access out of the pure schema, canvas, and image validators.
- Validate, allowlist, and version every declared thumbnail size. Guards: `test_flyover_images.py`, `test_flyover_manifest.py`, `test_flyover_pages.py`.
- Keep local directory replacement and recovery in `flyover_publication.py`.
- Pin the validated preview root with `flyover_artifact_access.py`. Use `Tools.file_access.open_file_beneath` to open individual files without following replacement links.
- Preserve the previous atlas until installation succeeds. Never overwrite a competing destination during recovery.
  Guards: `test_flyover_publication.py` and the public Flyover command tests.

Shared installer tools have scoped rules in [`InstallerKit/AGENTS.md`](InstallerKit/AGENTS.md).

## Install-site snapshots

- Generate the HTML fixtures through `installer_update_site.render_site` and the production
  [Astro project](../Web/InstallerKit/AGENTS.md). Render fresh fixtures locally and on the iOS builder, including registered artwork.
  Keep fixture catalogs deterministic and offline.
  Inline the generated CSS and artwork in those fixtures without changing the rendered layout.
  Do not copy generated HTML into the test sources.
- Capture through `SnapshotKitTesting.assertHTMLSnapshots` in the shared
  `StuffSnapshotTests` scheme. Keep WebKit capture mechanics in SnapshotKitTesting.
  Keep every page state at phone baseline; choose representative page layouts for
  dark/tablet coverage and focused status-page variants for distinct styling or wrapping.
  Guard: [InstallerSiteSnapshotTests.swift](SnapshotTests/InstallerSiteSnapshotTests.swift).

## Validation

- Use `xcode_results.test_duration` for profiler and JUnit execution totals.
  Sum argument and repetition durations instead of Xcode's parent averages or rounded display durations.
  Guards: `test_xcode_results.py`, `test_profile_results.py`, and `.circleci/Tests/test_xcresult_to_junit.py`.
- For policy changes, [test the combinations directly](../.agents/references/test-design.md#where-do-the-cases-belong) and exercise the public command with representative success and failure cases.
  Assert exit status, stdout, stderr, and resulting filesystem or process operations.
  For example, [simulator commands](Environments/Tests/test_simulator_command.py) use fake `xcrun` but real competing processes to check locking.
- Inject failures at the affected write, rename, process, or parsing boundary.
  For ownership or concurrency changes, include stale state and competing processes.
- Preserve the wrapper's supported interpreter and environment contract.
  Include help from an unrelated directory, minimal `PATH`, and paths with spaces or Unicode.
- Use [README testing commands](README.md#testing) and the applicable checks in
  [running-tests](../.agents/skills/running-tests/SKILL.md).
  The [adversarial plan](ADVERSARIAL_TEST_PLAN.md) records the original acceptance scenarios and mutation evidence.
