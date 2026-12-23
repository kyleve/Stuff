"""Synthetic archive requests, grants and signed-identity IPAs."""

import plistlib
import zipfile

from Tools.InstallerKit.Distribution.Sources.circleci_archive import ArchiveRequest
from Tools.Tests.Fixtures.where_distribution_fixtures import BUNDLE_IDS, SHA


def write_ipa(path, changes=None, omit=None):
    info = {
        "CFBundleIdentifier": BUNDLE_IDS[0],
        "CFBundleVersion": "1",
        "CFBundleShortVersionString": "0.9.2",
        "MinimumOSVersion": "27.0",
        "WhereAudience": "development",
        "WhereGitStatus": "clean",
        "WhereConfiguration": "Debug",
        "WhereSwiftOptimizationLevel": "-O",
        "WhereGitSHA": SHA[:12],
        "InstallerAppID": "where",
        "InstallerGitStatus": "clean",
        "InstallerGitSHA": SHA,
    }
    info.update(changes or {})
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr("Payload/Where.app/Info.plist", plistlib.dumps(info))
        for bundle in (
            "Payload/Where.app",
            "Payload/Where.app/PlugIns/WhereWidgets.appex",
            "Payload/Where.app/PlugIns/WhereShareExtension.appex",
        ):
            for resource in (
                "embedded.mobileprovision",
                "_CodeSignature/CodeResources",
            ):
                name = f"{bundle}/{resource}"
                if name != omit:
                    archive.writestr(name, b"fixture signing resource")


def archive_request():
    return ArchiveRequest(
        "fixture/Stuff",
        "where",
        SHA,
        "pr-42",
        "12",
        "2",
        "https://fixture.github.io/Stuff/updates.json",
    )


def write_archive(path, changes=None):
    request = archive_request()
    write_ipa(
        path,
        {
            "InstallerRepositoryURL": f"https://github.com/{request.repository}",
            "InstallerChannel": request.channel,
            "InstallerRun": request.run,
            "InstallerAttempt": request.attempt,
            "InstallerFeedURL": request.feed_url,
            **(changes or {}),
        },
    )


def pull_request():
    return {
        "number": 42,
        "state": "open",
        "labels": [{"name": "installable"}],
        "mergeable": True,
        "base": {"repo": {"full_name": "fixture/Stuff"}},
        "head": {"sha": SHA, "repo": {"full_name": "fixture/Stuff"}},
    }
