# 09 — Give each tool group a Sources directory

- Status: complete
- Depends on: [08](08-website-conventions.md)
- Shared context: [Overview](README.md)

## Deliverable

A developer adds an ordinary Python or Ruby tool and its tests within one group. A private helper should have the same scope as its callers. Today editing Flyover’s PNG test selects one group, while editing the helper it imports adds all 30 iOS bundles and three sites.

## How it works

Use this proposed layout even for small implementations. A group needs only the directories it uses.

```text
Tools/
  Reports/
    Sources/ci_cost.py
    Tests/
      test_ci_cost.py
      Support/
      Fixtures/
  Shared/Sources/
  Tests/Fixtures/
```

Group identity comes from the directory. Tests remain importable as `Tools.<Group>.Tests`. Python implementations use `Tools.<Group>.Sources`, and Ruby uses literal relative requires. Keep shared test fixtures in `Tools/Tests/Fixtures`. A helper used by several groups belongs in shared support or must keep the union of those readers.

### What stays callable?

Keep root commands thin. For example, `python3 -m Tools.ci_cost` continues to run `Tools/ci_cost.py`, which delegates to `Tools/Reports/Sources/ci_cost.py`. Preserve `python3 -m Tools.Testing.tool_tests`, the repository locators and Linux bootstrap. Prefer updating internal callers in the same commit. Keep a forwarder only for a documented external caller or a deployed checkout that still needs it. A deployed controller must continue loading its own trusted workflow even when a proposed source tree has moved to the new layout.

## Steps

1. **Capture discovery.** Save `python3 -m Tools.Testing.tool_tests --list` by language, group, file and case. Extend [group discovery tests](../../Tools/Testing/Tests/test_grouped_tests.py) and [consumer tests](../../Tools/CI/Tests/test_tool_consumers.py) with a temporary sixteenth group containing both languages, a private helper, a same-named file elsewhere, and a second group that imports it. Include an untracked local test and a deleted reader in the base tree.
2. **Pilot Reports.** Move implementation with imports, root callers and tests. Keep the weekly entry point working from a clean checkout. Teach [discovery](../../Tools/repository.py), [path validation](../../Tools/CI/Sources/ci_paths.py) and the consumer graph the same group shapes. Keep discovery broader than eligibility to skip. Preserve the old Reports scope during the move. Compare the test inventory and preview before broadening the convention.
3. **Migrate in verified groups.** Move shared support, Agents, Architecture, Environments, Flyover, Icons, TLA, Web and remaining implementations with all consumers. Preserve the Swift helper invocation and RegionKit’s copied checkout. Update the [Python import embedded in TypeScript](../../Web/InstallerKit/tests/site-data.test.ts) and run `mise exec -- npm run test:unit --workspace stuff-installer-site`. Migrate InstallerKit with Fastlane, the Where stamp script, [trusted preflight](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/signing_preflight.rb), setup branches and packaging inputs. Keep the old controller-local workflow path callable across the transition. Test deployed and candidate controllers separately. Keep tests and CI-owned named publication cases at their existing paths.
4. **Move the runners last.** Move Testing's Python implementation with its sibling Ruby runner. Then move CI with both workflows, sparse setup, the two-file skip checkout, npm shell, cached paths and [policy input detection](../../Tools/CI/Sources/ci_declarations.py). Include literal paths inside fixtures, tool dependency setup, dynamic-loader exceptions, docs, skills and active plan links. Keep metadata such as the job catalog at the group root. Resolve any imported cycle in one verified commit.
5. **Narrow only proven edits.** Require a discovered test reader for private support, check all readers and reject production use. Keep shared fixture consumers, literal commands, native scripts and generated inputs. Replace comment matching with validated imports and command references where supported. Test hidden dynamic reads and unsupported loads before removing a heuristic. Preserve broad coverage on uncertainty. Use Reports and then Environments as implementation pilots. Record the remaining reasons for widening.

## Acceptance and verification

Run from the root under the [tool contract](../../Tools/AGENTS.md), [installer guidance](../../Tools/InstallerKit/AGENTS.md) and [target rules](../../.agents/references/targets.md).

| Requirement | Check | Expected result |
| --- | --- | --- |
| R-06, R-18 | Compare `python3 -m Tools.Testing.tool_tests --list` after each move. Run the moved and consuming groups with `--group`, then run the whole command without filters. | Existing cases preserved exactly, intentional additions accounted for. Both languages and named publication tests run. If no selected group has Ruby cases, require the explicit empty Ruby result. Mix that group with a bilingual one and require its actual Ruby results. Apply the same check to Python. |
| R-18, X-03 | In the fixture add only the group, then edit implementation and support separately. Repeat `./test --explain PATH --json` for the [Flyover pair](README.md#what-still-causes-unexpected-work) and `Tools/Environments/Sources/worktree_cleanup.py`. | New group discovered with no shared edit. Private Flyover cases agree. Environments includes Shared. Removing an import retains the old reader. Unknown or unsafe reads widen. |
| R-03, X-02 | Run `python3 -m Tools.Testing.tool_tests --group CI --group InstallerKit --group Shared --group RegionKit`, `python3 -m unittest discover -s .circleci/Tests` and both unsigned installer preflights in CI. | Fresh sparse processes work, moved policy files trigger full comparison and mixed controllers never import PR signing logic as trusted code. |
| R-18 | Run `./sync-agents --check`, `./shellcheck`, `mise exec -- npm run lint`, `./test --audit-ownership --json` and inspect tracked references to each old path. | Live callers resolve. No new violations or accidental loss of consumers. Only intentional compatibility paths and history remain. |

## Recovery

Separate moves from selection changes. Restore broad routing if inventories disagree. Revert the affected group and callers together, retaining any forwarder still needed by a deployed controller. Recheck sparse and ordinary checkouts before resuming.

## User stories and requirements

[US-02, US-06](README.md#user-stories) use [R-18 and R-06](README.md#requirements) to preserve existing commands and discover new groups. R-03 governs every shortcut.

## Not required and explicitly avoided

[X-01–03, X-06](README.md#not-required-and-explicitly-avoided) apply. Leave the independent Linear CLI lock, BacklogMigration records and Swift snapshot target under their existing owners. Product command tests keep their own locations. No new package manager or test framework.

## Decisions and revisions

On 2026-12-22 the owner approved consistent source directories even for small groups in [Q-14](README.md#q-14). See the [planning horizon](README.md#planning-horizon) and [shared constraints](README.md#shared-decisions).

## Progress

- [x] Complete the ordered steps and record the [short comparison](README.md#adding-a-project-after-phase-07).
- [x] Verify acceptance, review the diff and publish.

## Execution record

Compared all 1,233 discovered cases after Reports, the next 62 moves and the final runner migration. Their identities were unchanged. The synthetic group, private helper, reader and mode checks passed, as did the 53 focused selection and discovery cases, the ownership audit, InstallerKit unit tests, signed-controller isolation fixtures and the CircleCI test suite. The combined tool run is recorded in 12.

## Resume point

Complete on [#814](https://github.com/kyleve/Stuff/pull/814). See the [overview](README.md#planning-checkpoint).

## Outcome

The sixteenth group needs no shared routing changes. Editing either the Flyover PNG test or its support file now selects Flyover with zero native bundles and zero sites. Worktree cleanup retains Environments and Shared. Missing readers, policy changes and unverified modes stay broad. The deployed signing controller retains one compatibility entry point. The inventory audit moved from 186 to 183 gaps. Phase 09 added about 160 net production lines, mainly for caller checks and stable entry points.
