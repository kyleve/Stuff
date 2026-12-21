#!/bin/bash
set -euo pipefail

needed=yes
# Only skip enumeration with the same pinned PR input used by the builder.
# A missing base, a failed diff or a forced full run needs the complete scheme.
if [[ ${CI_EVENT:-} == pull_request && ${CI_VALIDATION_SCOPE:-} == candidate &&
      ${CI_BASE_SHA:-} =~ ^[a-f0-9]{40}$ && ${CI_HEAD_SHA:-} == "$(git rev-parse HEAD)" ]] &&
    git diff --quiet "$CI_BASE_SHA...$CI_HEAD_SHA" -- Apps/Project.swift Tests/Project.swift Workspace.swift \
        Tuist/Package.swift Tuist/ProjectDescriptionHelpers Tools/test_selection.py Tools/snapshot_shards.py \
        ':(glob)**/SnapshotTests/**/*.swift' .circleci/validate_snapshot_inventory.sh; then
    needed=no
fi

# The builder must include the snapshot scheme even if enumeration is
# the unit worker's only reason to use it.
if [[ ${1:-} == --needed ]]; then
    echo "$needed"
    exit 0
fi
if [[ "$needed" == no ]]; then
    echo "Snapshot definitions and inventory check are unchanged. Skipping Xcode enumeration."
    exit 0
fi

./test --snapshots --shared --os 27.2 \
    --test-artifacts "$CIRCLE_WORKING_DIRECTORY/ci-test-build" \
    --enumerate-suites "$TEST_WORKDIR/suites.txt" \
    --skip-architecture
./snapshot-shards compare-enumeration --enumeration "$TEST_WORKDIR/suites.txt"
