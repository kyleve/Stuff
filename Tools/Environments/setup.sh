#!/bin/bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: ./setup

Prepare this checkout for development on macOS or Linux.
Install missing tools, locked dependencies, agent skills and Git hooks.
On macOS, hydrate Git LFS files and generate the workspace without opening Xcode.

Run again after a dependency change. Use ./xcode for workspace generation alone.
EOF
}

if [ "$#" -gt 0 ]; then
    if [ "$#" = 1 ] && [[ "$1" = -h || "$1" = --help ]]; then
        usage
        exit 0
    fi
    echo "error: unknown option '$1'" >&2
    usage >&2
    exit 1
fi

# shellcheck source=Tools/Environments/mise.sh
source Tools/Environments/mise.sh

# Codex worktree setup can start without Homebrew's shell profile on PATH.
find_brew() {
    command -v brew 2>/dev/null && return
    local candidate
    for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        [ -x "$candidate" ] && { echo "$candidate"; return; }
    done
    return 0
}

install_homebrew_tools() {
    local brew_path installer shell_environment formula executable
    brew_path="$(find_brew)"
    if [ -z "$brew_path" ]; then
        echo "==> installing Homebrew"
        installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        /bin/bash -c "$installer"
        brew_path="$(find_brew)"
    fi
    if [ -z "$brew_path" ]; then
        echo "error: Homebrew installation did not provide brew. Install it from https://brew.sh and rerun ./setup." >&2
        exit 1
    fi

    shell_environment="$("$brew_path" shellenv bash)"
    eval "$shell_environment"
    for formula in git-lfs gh circleci cloc schpet/tap/linear; do
        executable="${formula##*/}"
        if ! command -v "$executable" >/dev/null 2>&1; then
            echo "==> brew install $formula"
            "$brew_path" install "$formula"
            if ! command -v "$executable" >/dev/null 2>&1; then
                echo "error: Homebrew did not put $executable on PATH." >&2
                exit 1
            fi
        fi
    done
}

# Idempotently add `mise activate` to the user's shell rc so mise and the pinned
# tools land on PATH in new interactive shells. This is a convenience only —
# ./xcode and the git hooks resolve mise directly (see find_mise), so nothing
# breaks without it. Only touches a known rc (zsh/bash), never duplicates the
# line, and prints a manual note for other shells.
ensure_mise_activation() {
    local shell_name rc activate_line
    shell_name="$(basename "${SHELL:-}")"
    case "$shell_name" in
        zsh)
            rc="$HOME/.zshrc"
            # shellcheck disable=SC2016 # Write this expression literally to the rc file.
            activate_line='eval "$(mise activate zsh)"'
            ;;
        bash)
            rc="$HOME/.bashrc"
            # shellcheck disable=SC2016 # Write this expression literally to the rc file.
            activate_line='eval "$(mise activate bash)"'
            ;;
        *)
            echo "note: add mise activation to your shell's rc so mise is on PATH in new shells (https://mise.jdx.dev/getting-started.html)"
            return
            ;;
    esac

    if [ -f "$rc" ] && grep -q "mise activate" "$rc"; then
        return
    fi

    printf '\n# Added by ./setup: put mise (and the pinned tools) on PATH\n%s\n' "$activate_line" >>"$rc"
    echo "==> added mise activation to $rc (restart your shell or run: source $rc)"
}

require_xcode() {
    local xcode_path status
    if xcode_path="$(xcode-select -p 2>/dev/null)" &&
        [[ -n "$xcode_path" && "$xcode_path" != *CommandLineTools* ]] &&
        xcodebuild -version >/dev/null 2>&1; then
        return 0
    else
        status=$?
        cat >&2 <<'EOF'
error: a full Xcode installation is required (Tuist can't run against the Command Line Tools alone).

Fix it, then re-run ./setup:
  1. Install Xcode from the App Store (or https://developer.apple.com/download).
  2. sudo xcode-select -s /Applications/Xcode.app
  3. sudo xcodebuild -runFirstLaunch
  4. sudo xcodebuild -license accept
EOF
        return "$status"
    fi
}

prepare_linux() {
    if ! command -v git-lfs >/dev/null 2>&1; then
        echo "==> installing git-lfs"
        if command -v sudo >/dev/null 2>&1; then
            sudo apt-get update -qq
            sudo apt-get install -y -qq git-lfs
        else
            apt-get update -qq
            apt-get install -y -qq git-lfs
        fi
    fi
}

step() {
    operation="$1"
    echo "==> $operation"
}

failure() {
    local result=$?
    if [ "$result" -ne 0 ]; then
        echo "error: setup failed during $operation (exit $result)" >&2
    fi
}
operation="platform detection"
trap failure EXIT
platform="$(uname -s)"
case "$platform" in
    Darwin)
        step "Xcode discovery"
        require_xcode
        step "Homebrew tools"
        install_homebrew_tools
        ;;
    Linux) step "Linux prerequisites"; prepare_linux ;;
    *) echo "error: ./setup supports macOS and Linux only" >&2; exit 1 ;;
esac

# Git hooks invoke git-lfs directly, even outside a mise environment.
step "Git LFS configuration"
git lfs install --local --skip-repo

if ! mise="$(find_mise)"; then
    step "mise installation"
    curl -fsSL https://mise.run | sh
    mise="$(find_mise)"
    if [ "$platform" = Darwin ]; then
        ensure_mise_activation
    fi
fi

step "mise trust"
"$mise" trust
step "mise install"
"$mise" install

if [ "$platform" = Darwin ]; then
    # Managed worktrees can start with LFS smudging disabled.
    step "git lfs pull"
    git lfs pull
    step "locked Fastlane dependencies"
    BUNDLE_PATH=vendor/bundle BUNDLE_FROZEN=true "$mise" exec -- bundle install
fi
step "npm ci"
"$mise" exec -- npm ci
step "Python tool dependencies"
"$mise" exec -- python -EsB -m Tools.Python.prepare
step "agent skills"
"$mise" exec -- ./sync-agents --install
step "Git hooks"
git config core.hooksPath .githooks

if [ "$platform" = Darwin ]; then
    step "workspace generation (retry with ./xcode --no-open)"
    ./xcode --no-open
fi
echo "==> checkout ready"
