# Catch broken instructions even when a PR changes only Markdown

Status: complete

Dependencies: [01](01-guidance.md) and [02](02-installation.md)

Scope: [US-04, R-04 and exclusions X-01–X-04](README.md#outcome-and-requirements)

## Summary

A documentation-only PR could break a skill’s links without triggering any checks.

1. **Catch broken references locally and in CI.** Both checks work offline on a clean checkout.
2. **Leave the checkout untouched.** The check reports problems without installing skills or rewriting files.

## How the broken links escaped review

Moving a reference can leave a link that works in one skill directory and fails in another. The first checker found seven such links in the Claude copies. A documentation-only PR could previously skip lint and merge those errors. Contributors needed the same check locally and in CI, including on a clean checkout with no installed skills.

## What the offline check can establish

`mise exec ruby -- ./sync-agents --check` reads the checkout without installing, rewriting, or staging anything. It reports problems and exits unsuccessfully on errors. It rejects combinations with mutating options. The [tool contract](../../Tools/README.md#agent-guidance-tools) describes the parser's limits.

- [AgentFiles](../../Tools/agent_files.rb) asks Git for tracked and nonignored untracked inputs, including hidden directories. [AgentGuidance](../../Tools/agent_guidance.rb) selects a nonempty override ahead of ordinary instructions in the same directory. An empty override falls back. The root and separators count even for relative paths.
- The checker enforces the three [byte limits](README.md#how-much-guidance-fits), validates skill names and YAML metadata, and catches duplicate or nested entries. A missing external installation is reported and allowed. A present one must have a valid layout.
- The [Markdown parser](../../Tools/agent_markdown.rb) checks local destinations and headings while ignoring examples in code and comments. Skill links must resolve from both project locations. Routing the seven broken links through the repository root fixed both paths.
- The initial implementation checked generated copies when present. [06](06-native-claude.md) changed that rule. Legacy copies and incorrect links now fail. Missing local links are allowed, and manual Claude instructions produce a warning.

These checks cover repository inputs. They cannot fetch proof that a remote URL works or establish which guidance a model actually read.

## Why CI runs the command twice

In the [GitHub workflow](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml), Linux classifies the change and checks guidance before dependent jobs can skip expensive validation. A clean documentation PR keeps the shortcut. If guidance fails, classification fails too. Required lint then runs and repeats the check, so a skip decision made earlier in classification cannot hide the error. [Workflow tests](../../Tools/Tests/test_ci_workflows.py) cover that dependency.

## Defects caught before merge

The initial boundary tests exposed a missing root in relative ancestor accounting. The first focused run passed 33 tests and 215 assertions after correction. Independent review then compared `b629d56ac` with `2df3ec197`, `635682573`, and the changes delivered in `2aeb63e0b`. It checked major moved rules, installation rollback, discovery, links, command behavior, and CI.

| Reproduction | Correction |
| --- | --- |
| An empty Markdown destination raised an exception. | [Link tests](../../Tools/Tests/agent_guidance_test.rb) require it to resolve to its own document. |
| Sync generated copies for ignored instructions that validation rejected. | Both operations used the Git inventory for canonical inputs. [Sync tests](../../Tools/Tests/sync_agents_test.rb) retain the ignored-file case. |
| An unqualified mise invocation could install unrelated tools. | CI invokes `mise exec ruby --`. Linux setup also selects Ruby through the [action's install argument](https://github.com/jdx/mise-action/blob/v3/action.yml). |

Re-review found no remaining actionable defect in that scope.

## Verification and handoff

At this step, the checker passed for 57 instructions and 12 owned skills. The largest chain used 27,801 of 28,672 bytes. The Ruby guidance, installer, sync, command, and transaction suites passed 43 tests and 278 assertions. Public command contracts passed another 2 tests and 130 assertions outside the sandbox for the [reason recorded in 02](02-installation.md).

The Python classifier, CircleCI selection, and GitHub workflow suites passed 33 tests. Ruff lint and formatting for the changed Python test, attribution validation, and `git diff --check` passed. After integrating `2e27fc5ba`, the 43 Ruby tests, 33 Python tests, and guidance check passed again. Merge review confirmed one reachable copy of the new Device Layout Lab rule.

[PR #499](https://github.com/kyleve/Stuff/pull/499) merged this work. [06](06-native-claude.md) records the larger final tooling run. These are local results. Swift, catalogs, and image references matched main, so the change needed no native build, snapshots, or SwiftFormat run. No implementation remains here.
