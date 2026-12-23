# Developer tooling

`Tools/` owns importable policy implementations for the repository's public
commands. Read the [repository rules](../AGENTS.md) and [tooling overview](README.md).
These rules also apply when changing a root command or installer that calls this directory.

## Ownership

- Use `Tools.repository.repository_root` (Python) or `Repository.root` from `Tools/repository.rb` (Ruby) for checkout resources. Resolve from the source file, not the current directory or a fixed parent count.

- Keep public arguments, bootstrap, and process orchestration in the command wrapper.
  Keep parsing and policy in importable modules with direct tests.
  Preserve each command's failure policy when sharing parsers.
- Follow [state modeling](../.agents/references/modeling-state.md) for Python and Ruby workflows and decisions with mutually exclusive outcomes. Validate incoming records at runtime. Type hints and field names alone cannot enforce the allowed combinations.
- Keep imports free of command execution. Do not turn this private directory
  into a new command framework or distributable package.
- Parse help and usage errors before requiring tools, devices, or network access.
  Preserve composable stdout, diagnostic stderr, child status, and interruption handling.

## Mutations

- Validate inputs before the first mutation. Use the existing `FileTransaction`
  for staged replacements across multiple paths.
- Keep backups until every replacement commits. On apply failure, restore changed paths.
  If rollback fails, retain recovery material and report both errors.
  After commit, report cleanup failures without attempting rollback.
  Guard: [file_transaction_test.rb](Shared/FileTransaction/Tests/file_transaction_test.rb).
- Before deleting a checkout's simulator, require a registry claim for that checkout, device model, and OS.
  Match the claim's UDID, expected name, and runtime to `simctl` inventory.
  A matching name alone never authorizes deletion or transfer of a stale claim.
  Guard: [simulator_registry_test.rb](Environments/Tests/simulator_registry_test.rb).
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
  Guard: `SimulatorCommandTest#test_interrupted_creation_never_records_an_owner`.

## Snapshot shard plans

- Discover each snapshot source root from its owning target's literal source array, including multiline arrays with shared support files. Reject unsupported declarations without borrowing the next target's sources. Guard: `test_snapshot_shards.py`.
- Keep measured timings in balance reports, not the persisted execution plan.
- Preserve assignments unless intake, the improvement threshold, or an explicit shard-count change requires an update.
  Guard: [test_snapshot_shards.py](Testing/Tests/test_snapshot_shards.py).

## CI selection

- **Design a well-structured monorepo with a small test selector.** Before adding a special case, ask what the owning module could expose through its layout, build targets, shared resources or declared inputs.
  Prefer a boundary that the build or test also uses. Check that the next similar module can use it without another selector change. Keep coverage broad where the boundary is uncertain.
- Keep both CI providers on `ci_changes.py` and share path ownership with local tests through `ci_paths.py`.
  Compare the complete PR from its merge base to the event's head SHA, including both sides of renames.
  Empty diffs, unavailable history, and classification failures must select full CI.
- Add Markdown build, rendered-content, or fixture directories to the classifier's exclusions before introducing those consumers.
  Keep build and test inputs outside the top-level `Plans/` directory because all file extensions there qualify as documentation.
  Keep executable and symlink changes outside the documentation shortcut.
- Preserve required check names when skipping work. Allocate CircleCI macOS runners only after selection.
  Reuse validation on a non-forced main push only when the landed tree matches one merged PR and both providers completed its required checks. For documentation or product shortcuts, require matching evidence from both providers and reclassify the entire landed range under the same policy. If another product starts consuming a scoped product, expand coverage or disable that shortcut before relying on it. Run full validation when evidence is missing or ambiguous.
  Manual full runs and publication workflows keep their own gates.
  Guards: [test_ci_changes.py](CI/Tests/test_ci_changes.py), [test_ci_circleci.py](CI/Tests/test_ci_circleci.py), and [test_ci_workflows.py](CI/Tests/test_ci_workflows.py).
- Infer tool groups and web consumers across the original and changed trees. A deleted import can still affect its former consumer. Widen uncertain selections to all groups or all sites.
  Verify each selected language and group, including the Pages group where assigned. A language with no cases needs an explicit empty result.
  Derive helper, shard and lint-rule checks from the verified groups and direct readers. Keep fixed command arguments shared with the preview. A wrapper's success cannot replace a missing child result.
  Use `.ciconfig` only to add consumers. A declared suite never authorizes a skip. Keep compiler inputs in the same list the compiler reads.
  See [test_tool_consumers.py](CI/Tests/test_tool_consumers.py) and [test_ci_observation.py](CI/Tests/test_ci_observation.py).
- Keep the web assignment independent of iOS selection. Run selected sites together on one CircleCI Mac. GitHub must recompute the assignment and match the setup, merge tree and job results for the same attempt. An empty assignment requires setup evidence and no web worker. Missing or contradictory evidence fails the required check.
  See [test_web_selection.py](CI/Tests/test_web_selection.py), [test_web_evidence.py](CI/Tests/test_web_evidence.py) and [test_ci_web_verifier.py](CI/Tests/test_ci_web_verifier.py).
- Validate guidance in Linux classification before the documentation shortcut and repeat it in required lint.
  A guidance failure must fail classification and reach required lint through its failure fallback.
- Stop publication polling when a setup workflow fails before the requested publication workflow exists.
  Guards: [test_circleci_pipeline.py](Shared/CircleCI/Tests/test_circleci_pipeline.py) and the installer and Flyover controller command tests.

## Agent skills

- Validate every manifest entry before installation. Exclusions are relative paths within the selected upstream skill directory.
- Install exactly one root `SKILL.md` with the manifest name. Reject symlinks and nested entry points after exclusions.
- Repair invalid installations at the pinned revision. Stage and validate each candidate before replacing its directory and manifest through `FileTransaction`.
  Guards: [agent_skill_installer_test.rb](Agents/Tests/agent_skill_installer_test.rb), [sync_agents_test.rb](Agents/Tests/sync_agents_test.rb), and [sync_agents_command_test.rb](Agents/Tests/sync_agents_command_test.rb).
- Keep Claude skills as relative links to canonical folders. Remove only marked generated instructions and replace only matching skill copies or recognized links.
  Reject conflicting local content and linked parent directories before mutation. Guard: [agent_compatibility_test.rb](Agents/Tests/agent_compatibility_test.rb).
- Keep `./check-agents` read-only, offline and separate from developer setup. Allow absent external installations and skill links, but reject legacy copies and incorrect links.
  Count UTF-8 bytes with directory override precedence. Check Markdown links from both canonical and Claude skill paths.
  Guards: [agent_guidance_test.rb](Agents/Tests/agent_guidance_test.rb), [agent_markdown_test.rb](Agents/Tests/agent_markdown_test.rb), and [sync_agents_command_test.rb](Agents/Tests/sync_agents_command_test.rb).

## Prototype servers

Use Astro's own background lifecycle and the shared `astro_site.py` launcher.
Keep status read-only; distinguish missing or dead processes from inspection errors.
Before reuse or stop, require the Astro command, absolute project argument, and working directory to agree.
Discover and HTTP-check current network addresses at handoff; cached startup URLs are not current evidence.
Guards: [test_prototype.py](Web/Tests/test_prototype.py) and [test_prototype_command.py](Web/Tests/test_prototype_command.py).

## Installer publication

Both websites share the root npm workspace and `astro_site.py` launcher.
Keep each site's data validation and publication policy with its owning tool.
Keep generated Astro and Vite state isolated per invocation.

## Flyover publication

- Keep app registration in `.github/flyover-apps.json`. Keep CircleCI credentials on the GitHub controller, not the capture worker.
- Skip shared cache restore and save for publication builds. Guard: `test_flyover_workflows.py`.
- Report only error categories and HTTP status codes from credential-bearing CircleCI controllers. Never print arbitrary exception text, headers, or response data.
- Bound CircleCI discovery retries with the polling deadline. Close discarded HTTP error responses before retrying. Keep job and artifact HTTP failures visible. Guard: `test_circleci_pipeline.py`.
- Publish immutable release bundles only after validation. The existing Pages workflow owns the complete site, including `/flyover/`.
- Run release retention only after successful Pages deployment. Keep seven days, the deployed bundle, and the newest published bundle. Never delete drafts or unrelated releases.
- Reject unsafe ZIP entries, wrong capture identities, dirty captures, and oversized bundles before deployment. Retain the previous release on capture failure.
- Keep filesystem access out of the pure schema, canvas, and image validators.
- Validate, allowlist, and version every declared thumbnail size. Guards: `test_flyover_images.py`, `test_flyover_manifest.py`, `test_flyover_pages.py`.
- Keep publication and recovery in `flyover_publication.py`, not the shell launcher or Astro adapter.
- Use `flyover_artifact_access.py` for descriptor-based access to validated preview files.
- Preserve the previous atlas until installation succeeds. Never overwrite a competing destination during recovery.
  Guards: `test_flyover_publication.py` and the public Flyover command tests.

Shared installer tools have scoped rules in [`InstallerKit/AGENTS.md`](InstallerKit/AGENTS.md).

## Install-site snapshots

- Generate the HTML fixtures through `installer_update_site.render_site` and the production
  [Astro project](../Web/InstallerKit/AGENTS.md). Local builds generate fresh fixtures. The iOS test builder may reuse verified output keyed by all renderer inputs, including registered artwork.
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
  For example, [simulator commands](Environments/Tests/simulator_command_test.rb) use fake `xcrun` but real competing processes to check locking.
- Inject failures at the affected write, rename, process, or parsing boundary.
  For ownership or concurrency changes, include stale state and competing processes.
- Preserve the wrapper's supported interpreter and environment contract.
  Include help from an unrelated directory, minimal `PATH`, and paths with spaces or Unicode.
- Use [README testing commands](README.md#testing) and the applicable checks in
  [running-tests](../.agents/skills/running-tests/SKILL.md).
  The [adversarial plan](ADVERSARIAL_TEST_PLAN.md) records the original acceptance scenarios and mutation evidence.
