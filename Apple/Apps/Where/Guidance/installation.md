# Device installation

## Installing to a device

`./Apple/Apps/Where/install` builds, signs and installs Where on a connected iPhone or iPad.
Use macOS with the pinned Tuist and configure a team once with `./xcode --team-id <id>`.
The default Debug build uses the **Where Development** scheme with optimizations on, so
developer features survive at near-Release speed. Pass `--configuration Beta` for the
TestFlight-style identity or `--configuration Release` for the App Store audience.

Use `--dry-run` to check the team, audience and device without generating a project,
building or installing. The [project reader](../Tools/audiences.py) evaluates
[Apps/Project.swift](../../../../Apps/Project.swift) with Tuist. Each Where configuration needs
one visible shared scheme that builds and runs Where, a bundle ID and a matching pair of
primary icon settings. Add new audience settings there.
If multiple devices match, use `--device` with an exact name, hardware UDID or identifier.
See `./Apple/Apps/Where/install --help` for launch and confirmation options.

The [installer](../Tools/install.py) keeps build products under `where-install-<checkout ID>`
in Xcode’s DerivedData directory. The physical path distinguishes checkouts with the same name.
`./worktree --cleanup` uses Xcode’s workspace metadata to identify the matching directory.
Run only one install per checkout at a time. Older directories keyed by name stay untouched.

`./Apple/Apps/Where/archive` exports the same optimized Development audience for ad hoc
distribution. [DISTRIBUTION.md](../DISTRIBUTION.md) owns account setup and operation.
Keep CI profile overrides scoped to the Development device configuration in
`Apps/Project.swift`; validate all three profiles against generated target settings
before archiving. Sign the app and extensions during archive, not only export.
Shared publication rules live in [Tools/InstallerKit/AGENTS.md](../../../../Tools/InstallerKit/AGENTS.md#publication).
The [Where wrapper test](../Tools/Tests/Commands/test_where_archive.py) checks forwarding and exit status.
InstallerKit owns the [signing command](../../../../Tools/InstallerKit/Tests/test_signing_command.py) and
[profile checks](../../../../Tools/InstallerKit/Tests/test_signing_profiles.py).
