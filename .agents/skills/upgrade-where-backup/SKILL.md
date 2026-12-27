---
name: upgrade-where-backup
description: Upgrade a Where app backup directory or ZIP with Apple/Apps/Where/Tools/upgrade-backup.rb. Make sure that archive integrity and record preservation hold. Prove the result loads through WhereCore BackupService. Use when a user asks to upgrade, migrate, repair, validate, or test-import a legacy Where backup.
---

# Upgrade a Where backup

Read the root `AGENTS.md`, `Apple/Apps/Where/AGENTS.md`, and `Apple/Apps/Where/WhereCore/AGENTS.md`.
Load the `running-tests` skill. Run both commands from the repository root and retain each result. A focused Swift test only verifies that archive. The Ruby suite checks the migration rules independently.

```bash
mise exec -- ruby Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb
```

Run the bundled driver even if the regression suite failed. Report a failed or unavailable check separately. A decoder that never ran gives no verification result.

```bash
ruby .agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb INPUT [OUTPUT] [--source-profile FILE] [--device-models FILE]
```

`INPUT` may be an unpacked backup directory or ZIP. `OUTPUT` defaults to a
sibling named `<input>-upgraded.zip`. When older entries have no identifiable author, pass the original phone's reusable profile JSON.
See the [v9 mapping format](../../../Apple/Apps/Where/WhereCore/BACKUP_FORMAT.md#version-9-contents).
To enrich older device profiles, optionally supply their original hardware identifiers
with the [v10 device model map](../../../Apple/Apps/Where/WhereCore/BACKUP_FORMAT.md#version-10-contents).
A v10 archive containing only manual entries may require the original profile to identify its author. See the
[v11 action fields](../../../Apple/Apps/Where/WhereCore/BACKUP_FORMAT.md#version-11-contents).
Keep mapping files with the original backup for repeat upgrades. The driver:

1. Reads the source manifest and records the counts that migration must preserve.
2. Creates a temporary input ZIP when necessary.
3. Runs the repository's pinned Ruby and `Apple/Apps/Where/Tools/upgrade-backup.rb`.
4. Checks ZIP integrity, the current manifest version, required tables, original records, and each profile’s migrated nickname and model.
5. Writes the backup path and expected counts to a temporary JSON configuration.
6. Enables and runs `BackupServiceTests.upgradedBackupDecodesAndLoadsAssets`
   through `./test`, exercising `BackupService.readArchive(at:)` and all
   referenced asset bytes. The test is compiled but disabled during normal runs.

Keep every manifest transformation in `Apple/Apps/Where/Tools/upgrade-backup.rb`. The
driver only packages input, invokes that authority, and independently verifies
its output. Do not duplicate migration rules in the skill.

## Safety and recovery

- Never modify or delete the input.
- Do not pass `--force` unless the user explicitly approves replacing the exact
  output path. Without it, an existing output is rejected.
- Expect filesystem approval when the output is outside the workspace.
- The upgraded ZIP remains available if Swift verification fails. Diagnose the
  failure. Do not represent the backup as verified.

## Handoff

Report the output path, source and destination format versions, preserved record
counts, ZIP result, Ruby regression result, Swift production-decoder result, and
whether the repository is clean. Do not expose backup contents in logs or the
response.
