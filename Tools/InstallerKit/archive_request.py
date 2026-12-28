"""Validate the trusted archive request shared by the controller and signing worker."""

from dataclasses import dataclass, field
import re

from Tools.InstallerKit.distribution_policy import Publication
from Tools.InstallerKit.installer_apps import ArchiveProduct, archive_product
from Tools.InstallerKit.installer_installation import build_id, manifest_url
from Tools.InstallerKit.ipa import open_for_run


@dataclass(frozen=True)
class ArchiveRequest:
    """GitHub run identity stays stable across the CircleCI artifact handoff."""

    repository: str
    app_id: str
    sha: str
    channel: str
    run: str
    attempt: str
    feed_url: str
    product: ArchiveProduct = field(init=False)

    def __post_init__(self):
        if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", self.repository) or any(
            part in (".", "..") for part in self.repository.split("/")
        ):
            raise ValueError("Invalid GitHub repository")
        if not re.fullmatch(r"[0-9a-f]{40}", self.sha):
            raise ValueError("An exact source commit is required")
        # Use one trusted registration for the export name and the IPA check.
        object.__setattr__(self, "product", archive_product(self.app_id))
        manifest_url(
            self.feed_url, self.app_id, self.channel, build_id(self.run, self.attempt)
        )

    @property
    def plan(self):
        number = None if self.channel == "main" else int(self.channel[3:])
        return Publication(self.sha, number)

    @property
    def parameters(self):
        return {
            "installer_archive": "true",
            "installer_app": self.app_id,
            "installer_sha": self.sha,
            "installer_channel": self.channel,
            "installer_run": self.run,
            "installer_attempt": self.attempt,
            "installer_feed_url": self.feed_url,
        }

    def validate_ipa(self, path):
        with open_for_run(
            path,
            self.product.app,
            self.plan,
            repository=self.repository,
            run=self.run,
            attempt=self.attempt,
            feed_url=self.feed_url,
        ) as inspection:
            inspection.check_product()
