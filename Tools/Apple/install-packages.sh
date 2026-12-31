#!/bin/bash
# Shared by workspace generation and graph export. Neither installs tools.
set -euo pipefail
export MISE_NO_HOOKS=1 MISE_AUTO_INSTALL=0
exec "${1:-mise}" exec -- tuist install
