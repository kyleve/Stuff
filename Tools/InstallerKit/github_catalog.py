"""Read and conditionally replace the installer catalog on GitHub."""

import argparse
import base64
from dataclasses import dataclass
from http.client import HTTPException
import json
import os
from pathlib import Path
import re
import sys
from urllib.error import HTTPError
from urllib.request import Request

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import read_catalog
from Tools.InstallerKit.catalog_snapshot import (
    FIRST_USE,
    CatalogSnapshot,
    checked_revision,
)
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
            or "\r" in token
            or "\n" in token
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
        if (
            not isinstance(response, dict)
            or response.get("encoding") != "base64"
            or not isinstance(response.get("content"), str)
        ):
            raise ValueError("Expected a base64 catalog from the GitHub Contents API")
        revision = checked_revision(response.get("sha"))
        # Contents wraps base64 across lines. Reject other non-alphabet characters.
        content = response["content"].replace("\n", "").replace("\r", "")
        try:
            return read_catalog(
                json.loads(base64.b64decode(content, validate=True))
            ), revision
        except (KeyError, TypeError, ValueError) as error:
            raise ValueError("Invalid published update catalog") from error

    def _branch_exists(self):
        return (
            self.request("GET", f"git/ref/heads/{BRANCH}", allow_missing=True)
            is not None
        )

    def load_for_deployment(self):
        """Use an empty catalog only before the publication branch exists."""
        catalog, revision = self.load()
        if revision is None:
            if self._branch_exists():
                raise ValueError(
                    f"{FILE} is missing from {BRANCH}; restore the catalog before deploying"
                )
            # GitHub can conceal a private repository behind 404s. Prove this
            # credential can read a known ref before declaring first use.
            main = self.request("GET", "git/ref/heads/main")
            if not isinstance(main, dict) or not isinstance(main.get("object"), dict):
                raise ValueError("Cannot verify read access to main")
            checked_revision(main["object"].get("sha"))
        return CatalogSnapshot(self.repository, catalog, revision)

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


def _feed_values(catalog):
    # Dict equality treats true and 1 as equal. Ignore only formatting and key order.
    return json.dumps(catalog, sort_keys=True, allow_nan=False)


def _verify(client, source, path):
    if source != FIRST_USE:
        checked_revision(source)
    public = _feed_values(json.loads(path.read_bytes()))
    current = client.load_for_deployment()
    if current.source != source or _feed_values(current.catalog) != public:
        raise ValueError(
            "The built feed or its source differs from the current catalog"
        )


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Fetch a private Pages snapshot or verify the built feed before upload.",
        allow_abbrev=False,
    )
    parser.add_argument("--repository", required=True)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--output", type=Path, help="New private snapshot path")
    mode.add_argument("--verify-source", help="Accepted Git blob revision or first-use")
    parser.add_argument("--feed", type=Path, help="Built updates.json for verification")
    args = parser.parse_args(argv)
    if (args.feed is None) != (args.verify_source is None):
        parser.error("--verify-source and --feed must be supplied together")
    try:
        feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
        if args.output is not None:
            if (
                args.output.exists()
                or args.output.is_symlink()
                or not args.output.parent.is_dir()
            ):
                raise ValueError(
                    "Expected a new catalog file in an existing private directory"
                )
            feed.load_for_deployment().write(args.output)
        else:
            _verify(feed, args.verify_source, args.feed)
    except (HTTPException, OSError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        if args.verify_source is not None:
            print(
                "Check the catalog and start a fresh App Install Site run on main.",
                file=sys.stderr,
            )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
