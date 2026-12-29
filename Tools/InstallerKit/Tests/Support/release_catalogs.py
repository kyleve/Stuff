"""Fixed release inputs for the catalog read by existing Swift clients."""

from Tools.InstallerKit.Examples.installer_update_fixtures import catalog


def swift_feed_catalog():
    # The reviewed feed includes the subjects and their synthetic commit IDs.
    # Keep this input independent of visual examples and installed app settings.
    value = catalog(
        "where",
        "Where Dev",
        "com.stuff.where.development",
        latest_subjects=(
            "Install development updates directly from Settings",
            "Keep the update badge visible until the newer build is installed",
            "Show every incoming commit, including changes from skipped builds",
            "Improve long region names on narrow screens and large displays",
            "Preserve the last successful update check while offline",
            "Keep main and pull request builds available from the install site",
            "Clarify installation confirmation and preserve existing Where Dev data",
            "Retain complete release notes when several builds arrive between checks",
        ),
    )
    value["apps"] += catalog("example", "Example Dev", "com.example.development")[
        "apps"
    ]
    return value
