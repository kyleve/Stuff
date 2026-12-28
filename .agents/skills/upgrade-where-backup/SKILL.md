---
name: upgrade-where-backup
description: Upgrade a Where backup ZIP or directory and verify it with WhereCore. Use when a user asks to upgrade, migrate, repair, validate, or test-import a legacy Where backup.
---

# Upgrade a Where backup

Read the root, [Where](../../../Apple/Apps/Where/AGENTS.md) and [WhereCore](../../../Apple/Apps/Where/WhereCore/AGENTS.md) instructions and load [running-tests](../../../.agents/skills/running-tests/SKILL.md). Use a prepared Mac. Run from the repository root. Record `git status --short` before and after.

## Check the upgrader

Run the Python migration and archive regressions independently. Keep each status. Neither command needs a user backup.

```sh
python3 -B -E -S -m unittest Apple.Apps.Where.Tools.Tests.Commands.test_backup
python3 -B -E -S -m Tools.Testing.run_unittests Apple/Apps/Where/Tools/Tests/Host
```

## Check this backup

Run the [product command](../../../Apple/Apps/Where/WhereCore/BACKUP_FORMAT.md#upgrade-and-verify) even if a regression check failed. Keep the input, mappings and output outside the checkout. Request filesystem access when needed.

```sh
./Apple/Apps/Where/upgrade-backup INPUT [OUTPUT] [--source-profile FILE] [--device-models FILE]
```

- Choose a new ZIP path. Never delete or replace the source or a previous output.
- Ask for the [original installation](../../../Apple/Apps/Where/WhereCore/BACKUP_FORMAT.md#version-9-contents) if authorship is ambiguous. Never guess. Reuse the same profile and optional [hardware models](../../../Apple/Apps/Where/WhereCore/BACKUP_FORMAT.md#version-10-contents) for overlapping backups.
- The command runs the opt-in WhereCore decoder and loads the attachments. Only a successful command confirming `Verified by Where` proves it read this ZIP. Keep any saved ZIP after a failed or interrupted run and mark it **unverified**. Diagnose the failure and use a new output for retries. Never import into a live store.

## Handoff

Report the output path, versions, counts, integrity, both regression results, Swift decoder result and checkout state separately. Do not show manifest records, mappings, attachment contents or raw test logs.
