"""App identities for tests that exercise Where's real publication paths."""

from Tools.InstallerKit.Examples.releases import catalog, identity


WHERE_DEV = identity("where", "Where Dev", "com.stuff.where.development")
UNREGISTERED = identity("example", "Example Dev", "com.example.development")


def where_and_example(*, latest_subjects=()):
    value = catalog(WHERE_DEV, latest_subjects=latest_subjects)
    value["apps"] += catalog(UNREGISTERED)["apps"]
    return value


def swift_feed_catalog():
    # The reviewed feed includes the subjects and their synthetic commit IDs.
    # Keep this input independent of visual examples and installed app settings.
    return where_and_example(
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
