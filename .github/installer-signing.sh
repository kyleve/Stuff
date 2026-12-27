#!/bin/bash
# CircleCI always schedules cleanup, including after a partial prepare failure.
set -euo pipefail
umask 077

if [ "$#" -ne 1 ] || { [ "$1" != prepare ] && [ "$1" != cleanup ]; }; then
    echo 'Usage: .github/installer-signing.sh prepare|cleanup' >&2
    exit 1
fi
if [ "${CIRCLECI:-}" != true ]; then
    echo 'error: Temporary signing is restricted to CircleCI isolated runners' >&2
    exit 1
fi

# A failed lookup can also mean that the parent is inaccessible. Let Python
# diagnose ambiguous paths, including dangling links, before declaring success.
confirmed_absent() {
    # macOS also returns false for a name or path over its byte limit.
    local LC_ALL=C name="${2##*/}"
    [[ ${#name} -le 255 && ${#2} -lt 1024 && -d "$1" && -x "$1" && ! -e "$2" && ! -L "$2" ]]
}
runner="${RUNNER_TEMP:-}"
state="${INSTALLER_SIGNING_DIR:-}"
if [[ "$1" == cleanup && "$runner" == /* && ! -L "$runner" &&
      "$runner/" != *//* && "$runner/" != */./* && "$runner/" != */../* &&
      "${state%/*}" == "$runner" && "${state##*/}" == installer-signing-?* ]] &&
    { confirmed_absent "$runner" "$state" || confirmed_absent "$(dirname "$runner")" "$runner"; }; then
    exit 0
fi

CDPATH='' cd -P -- "$(dirname "$0")/.."
if [[ "$1" == prepare ]]; then
    exec Tools/InstallerKit/signing-python.sh Tools.InstallerKit.signing_state prepare
fi
exec /usr/bin/python3 -E -B -S -m Tools.InstallerKit.signing_state cleanup
