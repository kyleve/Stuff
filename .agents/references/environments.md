# Development environments and CI

## Codex worktree specific instructions

[`.codex/environments/environment.toml`](../../.codex/environments/environment.toml)
owns setup, cleanup, and toolbar actions for Codex-managed worktrees. Keep it
idempotent. Regenerate it through the ChatGPT desktop app's local environment
editor when changing its schema.

- Both platforms run [`./setup`](../../setup). On macOS it also hydrates this checkout’s Git LFS files, installs Fastlane and runs `./xcode --no-open`.
- Setup first runs `./worktree --check-main`, which refreshes `origin/main` and
  warns without moving `HEAD` when the selected checkout does not contain it.
  An unavailable remote warns without blocking setup.
- The **Update to latest main** action runs `./worktree --update-main`. It only
  fast-forwards a checkout directly behind `origin/main`. It refuses divergent
  history.
- [`.worktreeinclude`](../../.worktreeinclude) copies only ignored machine-local files
  required by a new managed worktree. `AGENTS.override.md` is copied by Codex
  automatically and must not be listed there.
- Cleanup uses `./worktree --cleanup` for that checkout's DerivedData and
  registered simulator. Use `--dry-run` to preview both actions.
- `./worktree --prune-derived-data --dry-run` previews cache removal for deleted
  Codex worktrees. [Tools/AGENTS.md](../../Tools/AGENTS.md) owns cache ownership rules.

## Linux cloud instructions

Cloud agent VMs run **Linux**, not macOS. This repo targets **iOS 27** with
**Xcode 27+** and **Tuist** (macOS-only). Treat Linux as a partial dev
environment. Formatting and agent sync work on Linux. Builds, tests, and running the
**Where** app require macOS with the pinned Xcode.

### Setup is committed

[`./setup`](../../setup) uses [the same script](../../Tools/Environments/setup.sh) locally and on cloud agents.
The Codex environment runs it after checkout. Other Linux environments can run it from the repository root.
It installs `mise`, trusts the config, installs pinned tools, Python and site dependencies, and configures Git LFS and hooks.
Setup remains idempotent for cached environments.

`git-lfs` is required on both platforms. The `.githooks/` LFS hooks fail when the binary is absent.
Setup installs it before setting `core.hooksPath`.

### What works on Linux

**Tuist is scoped to `os = ["macos"]`** in `.mise.toml`. Mise skips an
OS-restricted tool entirely rather than failing on it. `mise install` and
every `mise exec --` now succeed here instead of dying on `unsupported env:
linux/amd64`. `./setup` installs external skills explicitly. They are gitignored and absent from a bare checkout.

| Check | Command |
|-------|---------|
| Prepare a checkout | `./setup` (skips Tuist) |
| Website type checks | `mise exec -- npm run check --workspaces --if-present` (install dependencies first) |
| SwiftFormat lint | `./swiftformat --lint` |
| Shell lint | `./shellcheck` |
| Agent tests without Ruby | `Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests --group Agents` |
| General tool tests | `mise exec -- Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests` |
| Agent file sync | `./sync-agents` for links. Use `--check` or `--install` after `./setup`. |
| Git LFS | `apt-get install git-lfs` — required by `.githooks/` |
| Pre-commit hook | [Staged ownership](../../Tools/README.md#native-ownership) needs only Python and Git after formatting and agent sync. [Index tests](../../Tools/Architecture/Tests/test_staged_ownership.py) exercise partial staging. |

These commands cover much of the `lint-mac` job. Agent and workflow tests use the prepared Python environment. Provide Git LFS and install site dependencies with `mise exec -- npm ci` for the general suite. The suite works with `MISE_DISABLE_TOOLS=ruby`. [Fastlane import lint](../../Tools/README.md#ruby-imports) needs the pinned Ruby. CI runs the [Fastlane suite](../../Tools/InstallerKit/README.md#validation) separately on Mac.
The [public command tests](../../Tools/Tests/test_public_commands.py) report a Mac-only skip for `./xcstrings --help` because its launcher runs `/usr/bin/swift`.

### What does not work on Linux

- **Where attribution without Swift.** Install Swift to run `./attribution --check` or regenerate Where’s report. SwiftPM evaluates any `swiftPackageManager` source. The portable CreditKit group, `--help`, `--list` and checks of other source types work with Python alone.

- **Native ownership.** Complete `./lint ownership` needs SwiftPM and Tuist on a prepared Mac. CI runs it even when no iOS build is scheduled. The offline hook can check snapshot paths, but cannot evaluate target membership or resource folders.
- **Tuist** — `tuist test`, `tuist build`, and `./xcode` (which generates the
  Xcode project)
- iOS Simulator, and running the **Where** app
- **Anything needing a Swift toolchain** — the VM ships none, so `swift run
  bumper` (the architecture lint) and `./xcstrings` (a `#!/usr/bin/swift`
  script) both fail here even though neither needs Xcode. Diagnostic signature
  for the latter: ``mise ERROR "./xcstrings" couldn't exec process: No such file
  or directory``.
- Anything else needing Xcode

These are limits of the **VM**, not of cloud agents generally. A remote-control
session runs iOS. Anything that needs the app actually running — reproducing
a bug, checking a screen, exercising a flow by hand — goes there rather than
being written off as untestable from a cloud agent.

### Full build & test (macOS only)

[CircleCI](../../.circleci/config.yml) selects [iOS work](../../Tools/README.md#explain-an-ios-decision) for the proposed merge on bottom PRs and for the whole range of each main push. Other checks still run. Only a fresh [PR validation](../../Tools/README.md#continuous-integration) counts toward merging. [Upper stacked PRs](../../Tools/README.md#stacked-pull-requests) get guidance and lint. [Manual validation](../../Tools/README.md#manual-full-validation) always runs in full.

Linux runs the models, Python and web lint, lint rule tests and final verification. Macs run the other lint, architecture, tools, host, browser and iOS checks. See [the build handoff](../../Tools/README.md#native-handoff-on-circleci) for simulator workers and coverage diagnostics. A [daily schedule](../../Tools/README.md#daily-where-audience-builds) runs full validation unless that exact main commit already passed a full push or daily run. It always compiles **Where Beta** and **Where App Store** independently.

PRs with `NO-CI` in their title skip PR validation.
Use this marker only for prototypes and exploratory work. The marker does not
skip pushes to `main` or manual validation. See the
[`running-tests`](../skills/running-tests/SKILL.md) skill for simulator
setup and the full validation recipe.

The separate [app distribution workflow](../../.github/workflows/installer-distribution.yml)
requests signed device archives on CircleCI and publishes them through GitHub Releases and Pages when enabled.
Its `installable` label is independent of the test workflows' `NO-CI` title marker.

The [daily Flyover workflow](../../.github/workflows/flyover-daily.yml) requests unsigned
simulator captures on CircleCI. `.github/flyover-apps.json` registers each app's
hosted test. One Mac records each app separately. The Pages build combines
each app’s latest validated capture with the current viewer at `/flyover/<id>/`.
[Start a fresh build](../../Tools/InstallerKit/README.md#retry-a-pages-deployment)
to retry deployment without signing or recording.
