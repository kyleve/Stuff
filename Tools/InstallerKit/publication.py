"""Verify one build for publication without consulting the signing registry."""

from collections.abc import Mapping
from dataclasses import dataclass, field
import io
import os
from pathlib import Path
from types import MappingProxyType
from typing import Optional

from Tools.InstallerKit.catalog_manager import latest_release
from Tools.InstallerKit.distribution_checks import approved_state
from Tools.InstallerKit.distribution_policy import Publication
from Tools.InstallerKit.github_releases import validate_ipa_size
from Tools.InstallerKit.installer_apps import InstallerApp
from Tools.InstallerKit.installer_installation import (
    build_id,
    build_order,
    manifest_url,
    site_url,
    validate_build_details,
    validate_bundle_version,
)
from Tools.InstallerKit.ipa import open_for_run


def read_ipa(path: Path) -> bytes:
    # Stat the open file. A later replacement at this path cannot change our upload.
    with path.open("rb") as source:
        size = os.fstat(source.fileno()).st_size
        validate_ipa_size(size)
        contents = source.read(size + 1)
        if len(contents) != size:
            raise ValueError("Release IPA changed length during the read")
        return contents


@dataclass(frozen=True)
class CheckedBuild:
    repository: str
    app: InstallerApp
    plan: Publication
    run: str
    attempt: str
    identifier: Mapping[str, int]
    manifest_url: str
    page_url: str
    bundle_version: str
    details: Mapping[str, object]
    contents: bytes = field(repr=False)

    def publish_if_approved(self, fetch, service) -> Optional[dict]:
        """Issue a receipt only for a current source and a verified, published IPA."""
        if approved_state(self.plan, self.repository, fetch) is None:
            return None
        ipa_url = service.publish(
            self.contents,
            app_id=self.app.id,
            channel=self.plan.channel,
            identifier=self.identifier,
            source_sha=self.plan.sha,
            notes=f"{self.app.name} — {self.plan.channel}",
        )
        if ipa_url is None:
            return None
        return {
            "action": "publish",
            "appID": self.app.id,
            "channel": self.plan.channel,
            "sha": self.plan.sha,
            "manifestURL": self.manifest_url,
            "ipaURL": ipa_url,
            "bundleVersion": self.bundle_version,
            "buildDetails": dict(self.details),
            "run": self.run,
            "attempt": self.attempt,
        }


def check_build(
    path, app, plan, *, repository, run, attempt, feed_url, load_catalog
) -> Optional[CheckedBuild]:
    """A strictly newer release supersedes this run. Equal IDs can need recovery."""
    identifier = build_id(run, attempt)
    contents = read_ipa(path)
    with open_for_run(
        io.BytesIO(contents),
        app,
        plan,
        repository=repository,
        run=run,
        attempt=attempt,
        feed_url=feed_url,
    ) as inspection:
        latest = latest_release(load_catalog(), app.id, plan.channel)
        if latest and build_order(latest["id"]) > build_order(identifier):
            return None
        fields = inspection.check_product()

    url = manifest_url(feed_url, app.id, plan.channel, identifier)
    version = validate_bundle_version(fields.bundle_version)
    details = validate_build_details(
        {
            "version": fields.short_version,
            "minimumOSVersion": fields.minimum_os,
            "sizeBytes": len(contents),
        }
    )
    return CheckedBuild(
        repository=repository,
        app=app,
        plan=plan,
        run=run,
        attempt=attempt,
        identifier=MappingProxyType(identifier),
        manifest_url=url,
        page_url=f"{site_url(feed_url)}apps/{app.id}/{plan.channel}/",
        bundle_version=version,
        details=MappingProxyType(details),
        contents=contents,
    )
