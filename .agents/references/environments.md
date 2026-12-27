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
**Where** app require macOS (as in CI on the `xcode-27` runner image).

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
| Retained Python tool tests | `MISE_RUBY_VERSION="$(mise current ruby)" mise exec -- Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests --language python` |
| Agent file sync | `./sync-agents` for links. Use `--check` or `--install` after `./setup`. |
| Git LFS | `apt-get install git-lfs` — required by `.githooks/` |
| Pre-commit hook | works — `mise exec --` no longer pulls in Tuist |

These commands cover much of CI’s `format` job. Agent and workflow tests use the prepared Python environment. The mixed runner’s own fixtures still need Ruby.
Pass the checkout’s Ruby pin through the environment because [runner tests](../../Tools/Testing/Tests/test_tool_tests.py) start mise in temporary directories without the checkout configuration.
On Ubuntu 24.04 the [unlaunchable build fixture](../../Tools/Testing/Tests/test_xcode_command_contracts.py) still expects status 126 and receives 127.
The shared Ruby command test also launches `./xcstrings` and requires a host with Swift.

### What does not work on Linux

- **Where attribution without Swift.** Install Swift to run `./attribution --check` or regenerate Where’s report. SwiftPM evaluates any `swiftPackageManager` source. The portable CreditKit group, `--help`, `--list` and checks of other source types work with Python alone.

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

[The validation matrix](../../Tools/README.md#continuous-integration) lists each required check and its provider. Every ordinary PR directly targeting main and every main push runs the full matrix. Upper stacked PRs get guidance and lint. For a [manual run](../../Tools/README.md#manual-full-validation), start both providers on the same tip.

[GitHub Actions](../../.github/workflows/ci.yml) runs models and Python/web lint on Linux. The remaining lint, tool suites, architecture checks and Mac host tests use `xcode-27`. The required **Tool Tests** result includes the Linux models.

[CircleCI](../../.circleci/config.yml) runs all web and iOS checks inside **iOS CI**. See [the build handoff](../../Tools/README.md#native-handoff-on-circleci) for simulator workers and coverage diagnostics. A [daily schedule](../../Tools/README.md#daily-where-audience-builds) compiles **Where Beta** and **Where App Store** independently of validation.

PRs with `NO-CI` in their title skip both CI systems.
Use this marker only for prototypes and exploratory work. The marker does not
skip pushes to `main` or manual CircleCI full-gate runs. See the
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
