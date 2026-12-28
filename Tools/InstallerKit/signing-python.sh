#!/bin/bash
# Start signing from the controller. A local mise override must not replace its pin.
set -euo pipefail

if ! python="$(
    unset GH_REPO MATCH_PASSWORD INSTALLER_API_KEY_PATH MATCH_DEPLOY_KEY
    export MISE_ENABLE_TOOLS=python MISE_OFFLINE=1 MISE_NO_HOOKS=1
    version="$(mise config get --file .mise.toml tools.python)" &&
        mise which python --tool="python@$version"
)"; then
    echo 'error: Signing needs the pinned Python. Install mise and run mise install python.' >&2
    exit 1
fi
exec "$python" -E -B -S -m "$@"
