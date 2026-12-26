# Repair duplicate skill packages without changing their revision

Status: complete

Dependencies: [01](01-guidance.md)

Scope: [US-03, R-03 and exclusions X-01–X-04](README.md#outcome-and-requirements)

## Summary

Rerunning setup left two Swift Testing skills because the installer accepted a package as soon as it found its top-level entry.

1. **Make fresh installs and repairs expose exactly one skill.** Both use the same pinned revision.
2. **Keep the previous installation usable if fetching or validating its replacement fails.**

## Select the useful files before walking the package

The [manifest](../../.agents/external-skills.json) still pins `swift-testing-pro` to `2d6bba14a3c8bf3694f218b92fffe617c41ae43e`. It excludes `skills` and `.claude-plugin` for that package. The real plugin tree contained a symlink. Ignoring files only after traversing the tree would still encounter it. The [installer](../../Tools/agent_skill_installer.rb) skips excluded paths before descending and rejects symlinks in the retained package.

[Skill validation](../../Tools/agent_skill.rb) keeps exclusions inside the selected directory and protects the root entry. Add, install, and update all require a single entry whose declared name matches the manifest. Install leaves valid layouts alone and fetches missing or invalid ones at their pin. Update can deliberately select newer revisions.

## What happens when installation fails?

The installer stages and validates the candidate before replacing anything. When a pin changes, [FileTransaction](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Shared/Sources/file_transaction.rb) commits the directory and manifest together. A failed fetch or copy leaves the previous installation available. A failed replacement rolls back changes. If restoration fails, keep the recovery files and inspect both errors before retrying.

This guarantee applies to one replacement. [06](06-native-claude.md) explains why an earlier successful Claude migration survives a later fetch failure.

## Evidence from the repair

The implementation in `635682573` repaired the real install at the original pin. Each of the then-separate source and Claude trees contained one entry. A second install made no changes. `./attribution` and `./attribution --check` passed with an unchanged report.

The initial Ruby selection passed 24 tests and 163 assertions before the final assertion about the excluded symlink target. [Installer fixtures](../../Tools/Tests/agent_skill_installer_test.rb) cover that target, rejected symlinks elsewhere, and injected copy and replacement failures. [Sync tests](../../Tools/Tests/sync_agents_test.rb) cover repair and repeat installation. Public command contracts passed 2 tests and 130 assertions outside the sandbox after unrelated Xcode diagnostics from snapshot-shard help.

[03](03-validation.md) records the final combined run and independent review. [PR #499](https://github.com/kyleve/Stuff/pull/499) merged the repair. No follow-up installation is required for this plan.
