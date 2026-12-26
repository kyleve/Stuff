"""Write the offline presentation examples to stdout as one JSON array."""

import json

from Tools.InstallerKit.Website.Fixtures.installer_update_fixtures import (
    FEED_URL,
    REPO,
    site_scenarios,
)
from Tools.InstallerKit.Website.Sources.installer_site_data import prepare_site


if __name__ == "__main__":
    # The data contract is independent of the checkout's registered artwork.
    print(
        json.dumps(
            [
                prepare_site(catalog, REPO, FEED_URL, registered_apps={}).data
                for catalog in site_scenarios().values()
            ]
        )
    )
