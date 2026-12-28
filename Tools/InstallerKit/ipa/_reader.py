"""The run can be checked before deciding whether an older product still matters."""

from contextlib import contextmanager
import plistlib
from typing import NamedTuple
from zipfile import ZipFile


class _VersionFields(NamedTuple):
    # Staging does not require display versions. Publication validates the raw values.
    bundle_version: object
    short_version: object
    minimum_os: object


class _Inspection:
    def __init__(self, archive, info, app):
        self._archive = archive
        self._info = info
        self._app = app

    def check_product(self):
        """Require the registered product and signing resources of every bundle."""
        if self._archive is None:
            raise ValueError("IPA inspection has ended")
        expected = {
            **self._app.required_info,
            "CFBundleIdentifier": self._app.bundle_identifier,
            "InstallerGitStatus": "clean",
        }
        for key, value in expected.items():
            if self._info.get(key) != value:
                raise ValueError(f"IPA {key} does not match the registered app build")
        for bundle in self._app.signed_bundles:
            for resource in (
                "embedded.mobileprovision",
                "_CodeSignature/CodeResources",
            ):
                if not self._archive.getinfo(f"{bundle}/{resource}").file_size:
                    raise ValueError(f"IPA has no signing resource for {bundle}")
        return _VersionFields(
            self._info.get("CFBundleVersion"),
            self._info.get("CFBundleShortVersionString"),
            self._info.get("MinimumOSVersion"),
        )


@contextmanager
def open_for_run(source, app, plan, *, repository, run, attempt, feed_url):
    """Match a path or binary stream to this run before exposing the product check."""
    with ZipFile(source) as archive:
        info = plistlib.loads(archive.read(f"{app.bundle_path}/Info.plist"))
        if not isinstance(info, dict):
            raise ValueError("IPA host metadata must be a dictionary")
        expected = {
            "InstallerAppID": app.id,
            "InstallerGitSHA": plan.sha,
            "InstallerRepositoryURL": f"https://github.com/{repository}",
            "InstallerChannel": plan.channel,
            "InstallerRun": run,
            "InstallerAttempt": attempt,
            "InstallerFeedURL": feed_url,
        }
        for key, value in expected.items():
            if not value or info.get(key) != value:
                raise ValueError(f"IPA {key} does not match the requested run")
        inspection = _Inspection(archive, info, app)
        try:
            yield inspection
        finally:
            # ZipFile.getinfo still works after close. Invalidate the inspection too.
            inspection._archive = None
