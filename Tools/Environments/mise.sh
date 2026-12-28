#!/bin/bash
# Managed worktrees and Git hooks can run without a login shell.
find_mise() {
    command -v mise 2>/dev/null && return
    local candidate
    for candidate in "$HOME/.local/bin/mise" /opt/homebrew/bin/mise /usr/local/bin/mise; do
        if [ -x "$candidate" ]; then
            echo "$candidate"
            return
        fi
    done
    return 1
}
