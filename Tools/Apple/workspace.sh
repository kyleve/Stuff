#!/bin/bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: ./xcode [--no-open] [--team-id ID]

Resolve Tuist packages and generate the Xcode workspace.
For first use or a dependency refresh, run ./setup.

Options:
  --no-open     Generate without opening Xcode.
  --team-id ID  Save the Apple Developer Team ID for this checkout.
  -h, --help    Show this help.
EOF
}

open=true
team=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        --no-open) open=false ;;
        --team-id|--team-id=*)
            if [ "$1" = --team-id ]; then
                shift
                team="${1:-}"
            else
                team="${1#--team-id=}"
            fi
            if [[ -z "$team" || "$team" == -* ]]; then
                echo "error: --team-id requires a value (e.g. ./xcode --team-id ABCDE12345)" >&2
                exit 1
            fi
            ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown option '$1'" >&2; usage >&2; exit 1 ;;
    esac
    shift
done

# shellcheck source=Tools/Environments/mise.sh
source Tools/Environments/mise.sh
if ! mise="$(find_mise)"; then
    echo "error: mise not found. Run ./setup first." >&2
    exit 1
fi
# Generating a workspace must never bootstrap a checkout.
export MISE_NO_HOOKS=1 MISE_AUTO_INSTALL=0
if [ -n "$team" ]; then
    "$mise" set --file .mise.local.toml "TUIST_DEVELOPMENT_TEAM=$team"
fi

# Only Tuist can tell whether the local checkouts still match the lock.
echo "==> tuist install"
/bin/bash Tools/Apple/install-packages.sh "$mise"
echo "==> tuist generate"
if [ "$open" = true ]; then
    exec "$mise" exec -- tuist generate
else
    exec "$mise" exec -- tuist generate --no-open
fi
