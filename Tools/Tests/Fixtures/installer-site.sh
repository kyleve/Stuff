#!/bin/bash
set -euo pipefail
cd "$STUFF_ROOT"
exec python3 -B -m Tools.Tests.Fixtures.installer_update_site_snapshots \
    --output "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/InstallerSiteSnapshots.json"
