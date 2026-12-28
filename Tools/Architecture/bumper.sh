#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."

export BUMPER_CACHE_DIR="${BUMPER_CACHE_DIR:-.build/bumper-cache}"
export BUMPER_RUNNER_BUILD_CONFIGURATION="${BUMPER_RUNNER_BUILD_CONFIGURATION:-debug}"

echo "==> Validating Bumper Bowling configuration"
swift run bumper config .
echo "==> Testing Bumper Bowling rules"
swift run bumper test .
echo "==> Enforcing Where architecture"
swift run bumper lint . --timings
