# Reuse InstallerKit for occasional phone builds

- Revision 569814b0-2d05-4e06-8ab5-b3f2e91ed929
- Recorded 2026-12-10T00:11:12Z by Codex
- Parents [9d1e8568-a254-49e2-a651-f22c0be1a273](../9d1e8568-a254-49e2-a651-f22c0be1a273-ship-app-updates-independently-and-keep-devices-/README.md)
- [Captured inputs and reading order](inventory.json)

## Why

The owner asked to keep iPhone distribution simple. The existing PR listing is enough for an occasional install.

- 06-api.md drops the proposed InstallerKit controller, separate channel and signing policy changes. Use the ordinary shared label when a phone build is requested. Check the actual listing because an earlier successful build can remain visible. Mac-only updates skip this step.
- README.md records the smaller scope and updates the handoff. No separate infrastructure PR is needed.


## Changed sources

- [06-api.md](../569814b0-2d05-4e06-8ab5-b3f2e91ed929-reuse-installerkit-for-occasional-phone-builds/files/06-api.md.source)
- [README.md](../569814b0-2d05-4e06-8ab5-b3f2e91ed929-reuse-installerkit-for-occasional-phone-builds/files/README.md.source)
