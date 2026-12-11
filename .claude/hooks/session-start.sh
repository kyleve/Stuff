#!/bin/bash
# Prepare Claude Code's skill links on session start.
#
# Claude Code reads AGENTS.md natively (v2.1.277+), so no CLAUDE.md is
# generated. Project skills live in .agents/skills/; Claude discovers them
# through gitignored symlinks in .claude/skills/ that ./sync-agents creates.
# External skills (.agents/external-skills.json) are gitignored too and arrive
# through `mise install` locally. A fresh clone or an ephemeral remote container
# (Claude Code on the web) has neither, so this hook installs the pinned
# external skills and links every skill. If fetching fails (for example, a
# network policy blocks github.com), it still links the repo-owned skills.
# ./sync-agents is incremental and idempotent, and needs only Ruby + git.
set -euo pipefail

cd "${CLAUDE_PROJECT_DIR:-.}"

if ! command -v ruby >/dev/null 2>&1; then
  echo "session-start: ruby not found; skipping ./sync-agents" >&2
  exit 0
fi

if ! ./sync-agents --install; then
  echo "session-start: external skill install failed; linking repo-owned skills only" >&2
  ./sync-agents
fi
