# Let Claude read the same instructions and skills

Status: complete

Dependencies: [05](05-deduplication.md)

Scope: [US-06, R-04, R-06 and exclusions X-01–X-04](README.md#outcome-and-requirements). Preserve the earlier requirements. The user requested the migration and bootstrap rename in [Q-08 and Q-09](README.md#shared-decisions-and-questions). Review baseline `aaae5b0f8`.

## Summary

Claude could read stale instructions or skills until someone regenerated its copies.

1. **Read edits directly from the shared files.** Claude uses native instruction discovery and links to installed skills.
2. **Protect local work during migration.** Sync preserves manual instructions and stops on conflicting skill copies.

## Which files Claude reads

The design used Anthropic's documentation for [native instruction discovery](https://code.claude.com/docs/en/memory) and [linked skill folders](https://code.claude.com/docs/en/skills#choose-where-skills-load). Instructions stay in `AGENTS.md`. Claude still looks for project skills under `.claude/skills/`, so sync creates an untracked relative link for each installed folder in `.agents/skills/`. Editing the canonical skill then updates what the link exposes immediately.

The [maintenance guide](../../.agents/references/agent-maintenance.md) records native support from Claude Code 2.1.277 with its built-in AGENTS plugin enabled. It recommends 2.1.281 or newer to avoid early exceptions. Local Claude instructions, including ancestor files, can suppress discovery under the default setting. Sync preserves manual instructions and warns about that possibility. Anyone keeping both formats can select both in project settings and inspect loaded files with `/context all`.

## Why migration commits before an update

Suppose an old Claude copy matches version A of a skill. If an update installs version B first, the old copy now differs. On retry the tool cannot tell whether someone edited that copy. [AgentCompatibility](../../Tools/agent_compatibility.rb) checks while the old source is still available.

1. Validate the requested action and inspect local paths before mutation. Linked parent directories, unknown skill entries, and copies with different contents or modes stop migration. Reconcile the reported path while the originals are intact.
2. When old skill copies match, replace them with a staged directory of relative links before fetching updates. A later fetch failure leaves those links usable. Retry the failed installation under the [per-skill replacement guarantee](02-installation.md).
3. After installation, validate the canonical tree and reconcile links with the installed skills. When there were no copies to migrate, this is the first time sync applies changes to Claude files.

Each migration uses [FileTransaction](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/file_transaction.rb). Sync removes only old generated instructions identified by their first-line marker outside `.claude/`. It preserves handwritten instructions and instruction symlinks. If applying changes fails, the transaction restores the old directory and marked files. Keep recovery material if rollback fails.

The offline checker tolerates absent local links on a clean checkout. It rejects legacy copies and incorrect links. It cannot inspect outside ancestors, user settings, or the installed Claude version.

## What testing caught

[Migration fixtures](../../Tools/Tests/agent_compatibility_test.rb) cover fresh setup, matching binary copies, conflicting edits, linked paths, and rollback. Independent review found three more cases. Interrupted multi-skill updates needed a safe retry, nested `.claude/CLAUDE.md` files needed warnings, and invalid action inputs had to fail before migration. [Sync](../../Tools/Tests/sync_agents_test.rb) and [command](../../Tools/Tests/sync_agents_command_test.rb) regressions cover the ordering. The author also aligned sync and check so both reject symlinks in canonical skill assets.

The real migration removed 57 marked instruction copies and created 18 skill links. A second sync changed nothing. The checker passed for 57 instructions and 13 owned skills, with a largest chain of 27,697 bytes. The link count included external installations present then.

The Ruby file inventory, Markdown, guidance, compatibility, skill, installer, sync, command, and transaction suites passed 54 tests and 396 assertions. Public command contracts passed 2 tests and 130 assertions. The Python CI suites passed 33 tests. Independent re-review found no remaining actionable issue. These checks did not exercise live Claude loading or a network install during migration.

## The Linux setup script also had a retired owner

In a [review comment](https://github.com/kyleve/Stuff/pull/499#discussion_r4576693763), the user pointed out that Cursor was no longer used. The separate rename moved the bootstrap to [Tools/setup-linux.sh](https://github.com/kyleve/Stuff/blob/49994d97a51af36668af7cd09c48fcbad21b74e1/Tools/setup-linux.sh), updated the [Codex caller](../../.codex/environments/environment.toml), and removed the unused launcher. Source comparison confirmed the executable body and mode survived. Pinned ShellCheck and static inspection passed. This review did not execute the Linux bootstrap.

[PR #499](https://github.com/kyleve/Stuff/pull/499) merged the migration (`31e50ce0d`) and rename (`90fa9ea7c`). The [review reply](https://github.com/kyleve/Stuff/pull/499#discussion_r4576744748) records the rename. No implementation remains. An older checkout with generated files can use ordinary `./sync-agents` to migrate.
