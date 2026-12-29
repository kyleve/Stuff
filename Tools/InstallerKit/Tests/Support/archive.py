"""Build matching archive requests, pull requests and signed-identity test IPAs."""

from functools import partial
from unittest.mock import patch

from Tools.InstallerKit.archive_request import ArchiveRequest
from Tools.InstallerKit.installer_apps import archive_product
from Tools.InstallerKit.Tests.Support.registrations import (
    copy_settings,
    settings,
    write_json,
)
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import (
    PRODUCT_MISMATCHES,
    RUN_MISMATCHES,
    SHA,
    WIDGET_PROFILE,
    publication_stamps,
    write_ipa,
)


def archive_request():
    return ArchiveRequest(
        repository="fixture/Stuff",
        app_id="where",
        sha=SHA,
        channel="pr-42",
        run="12",
        attempt="2",
        feed_url="https://fixture.github.io/Stuff/updates.json",
    )


def where_only_controller(directory):
    copy_settings(directory, "Where")
    return patch(
        "Tools.InstallerKit.archive_request.archive_product",
        partial(archive_product, root=directory),
    )


def mismatched_product(directory):
    controller = where_only_controller(directory)
    write_json(directory / settings("Where") / "signing.json", {"product": "Throw"})
    return controller


def write_archive(path, changes=None, *, omit=None):
    write_ipa(path, {**publication_stamps(attempt="2"), **(changes or {})}, omit=omit)


def invalid_archives(path):
    for key, value in {**RUN_MISMATCHES, **PRODUCT_MISMATCHES}.items():
        write_archive(path, {key: value})
        yield key
    write_archive(path, omit=WIDGET_PROFILE)
    yield WIDGET_PROFILE


def pull_request():
    return {
        "state": "open",
        "labels": [{"name": "installable"}],
        "mergeable": True,
        "base": {"repo": {"full_name": "fixture/Stuff"}},
        "head": {"sha": SHA, "repo": {"full_name": "fixture/Stuff"}},
    }
