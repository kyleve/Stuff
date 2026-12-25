"""Read and conditionally replace the installer catalog on GitHub."""

import base64
from dataclasses import dataclass
import json
import re
from urllib.error import HTTPError
from urllib.request import Request

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import read_catalog
from Tools.InstallerKit.github_api import API_VERSION, request_json


BRANCH = "installer-update-feed"
FILE = "updates.json"


@dataclass(frozen=True)
class _MissingBranch:
    base_sha: str


class GitHubUpdateFeed:
    """GitHub branch, file and workflow operations for the shared update feed."""

    def __init__(self, repository, token, transport=request_json):
        if (
            not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)
            or not token
        ):
            raise ValueError(
                "GitHub repository and token are required for the update feed"
            )
        self.repository = repository
        self.token = token
        self.transport = transport

    def request(self, method, path, value=None, allow_missing=False):
        request = Request(
            f"https://api.github.com/repos/{self.repository}/{path}",
            method=method,
            data=json.dumps(value).encode() if value is not None else None,
            headers={
                "Authorization": f"Bearer {self.token}",
                "Accept": "application/vnd.github+json",
                "Content-Type": "application/json",
                "X-GitHub-Api-Version": API_VERSION,
            },
        )
        return self.transport(request, allow_missing=allow_missing)

    def load(self):
        response = self.request(
            "GET", f"contents/{FILE}?ref={BRANCH}", allow_missing=True
        )
        if response is None:
            return {"schemaVersion": 3, "apps": []}, None
        if response.get("encoding") != "base64":
            raise ValueError(
                "Update catalog exceeds the GitHub Contents API size limit"
            )
        return read_catalog(
            json.loads(base64.b64decode(response["content"]))
        ), response["sha"]

    def _branch_exists(self):
        return (
            self.request("GET", f"git/ref/heads/{BRANCH}", allow_missing=True)
            is not None
        )

    def load_for_deployment(self):
        """Use an empty catalog only before the publication branch exists."""
        catalog, revision = self.load()
        if revision is None and self._branch_exists():
            raise ValueError(
                f"{FILE} is missing from {BRANCH}; restore the catalog before deploying"
            )
        return catalog

    def load_for_update(self):
        """Read any branch base before the writer makes its final freshness check."""
        catalog, revision = self.load()
        if revision is None and not self._branch_exists():
            main = self.request("GET", "git/ref/heads/main")
            revision = _MissingBranch(main["object"]["sha"])
        return catalog, revision

    def _create_branch(self, main: str) -> bool:
        try:
            self.request(
                "POST", "git/refs", {"ref": f"refs/heads/{BRANCH}", "sha": main}
            )
            return True
        except ValueError as error:
            if (
                not isinstance(error.__cause__, HTTPError)
                or error.__cause__.code != 422
            ):
                raise
            # If another writer won, recheck permission even if the first
            # file is still absent and an unconditional create would succeed.
            self.request("GET", f"git/ref/heads/{BRANCH}")
            return False

    def replace(self, catalog, *, revision, message) -> bool:
        """Return False only when another writer may have changed the catalog."""
        content = json.dumps(
            catalog, ensure_ascii=False, separators=(",", ":")
        ).encode()
        if len(content) > 900_000:
            raise ValueError(
                "Update catalog is too large; reduce retained history before retrying"
            )
        body = {
            "branch": BRANCH,
            "message": message,
            "content": base64.b64encode(content).decode(),
        }
        if isinstance(revision, _MissingBranch):
            # Pages treats a branch without updates.json as damaged. Create
            # the branch only after the writer has approved the first save.
            if not self._create_branch(revision.base_sha):
                return False
        elif revision is not None:
            body["sha"] = revision
        try:
            self.request("PUT", f"contents/{FILE}", body)
            return True
        except ValueError as error:
            if not isinstance(
                error.__cause__, HTTPError
            ) or error.__cause__.code not in (409, 422):
                raise
            return False

    def deploy(self):
        self.request(
            "POST", "actions/workflows/installer-pages.yml/dispatches", {"ref": "main"}
        )
