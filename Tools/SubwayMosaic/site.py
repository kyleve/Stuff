"""Build and verify the Station Type editor for its final public URL."""

import argparse
from collections import defaultdict
from html.parser import HTMLParser
from pathlib import Path
import re
from subprocess import run
import sys
import tempfile
from urllib.parse import urljoin, urlsplit

from Tools.repository import MOSAIC_WORKSPACE, repository_root
from Tools.Web.astro_site import (
    build_astro,
    build_environment,
    node_command,
    stage_workspace,
)
from Tools.Web.site_files import read_tree, require_new_output, write_site


PROJECT = repository_root(__file__) / MOSAIC_WORKSPACE


def editor_url(value):
    url = urlsplit(value)
    if (
        not value.startswith("https://")
        or not url.hostname
        or any(c in url.netloc for c in "\\@:%")
        or url.query
        or url.fragment
        or not value.endswith("/")
        or any(c.isspace() for c in value)
        or not re.fullmatch(r"/[A-Za-z0-9_./~-]*", url.path)
        or "//" in url.path
        or any(part in (".", "..") for part in url.path.split("/"))
    ):
        raise ValueError("Expected an HTTPS editor directory URL ending in /")
    # Use Astro's URL parser for the canonical form. Python's IDNA codec can
    # turn a name like faß.example into a different domain, fass.example.
    result = run(
        node_command("-p", "new URL(process.argv[1]).href", value),
        cwd=PROJECT,
        env=build_environment(),
        capture_output=True,
        text=True,
    )
    if result.returncode:
        raise ValueError("Invalid Station Type URL")
    return result.stdout.strip()


class EditorLinks(HTMLParser):
    """Only page assets and share previews belong to us. Reference links can be external."""

    def __init__(self):
        super().__init__()
        self.targets = defaultdict(list)

    def handle_starttag(self, tag, attrs):
        fields = dict(attrs)
        if tag == "link" and fields.get("rel") in ("canonical", "icon", "stylesheet"):
            self.targets[fields["rel"]].append(fields.get("href"))
        elif tag == "script" and "src" in fields:
            self.targets["script"].append(fields["src"])
        elif tag == "meta":
            key = fields.get("property") or fields.get("name")
            if key in ("og:url", "og:image", "twitter:image"):
                self.targets[key].append(fields.get("content"))


def check_editor(files, url):
    if "index.html" not in files:
        raise ValueError("Station Type build did not produce an index page")
    page = EditorLinks()
    page.feed(files["index.html"].decode())
    page.close()
    for name in ("canonical", "og:url"):
        if page.targets[name] != [url]:
            raise ValueError(f"Incorrect editor {name}, expected {url}")
    for name in ("icon", "stylesheet", "script", "og:image", "twitter:image"):
        if not page.targets[name]:
            raise ValueError(f"Missing editor {name}")
        for target in page.targets[name]:
            # Previews are read outside the page, so the URL must stand on its own.
            asset = (
                target
                if name in ("og:image", "twitter:image")
                else urljoin(url, target)
            )
            if not asset or not asset.startswith(url) or asset[len(url) :] not in files:
                raise ValueError(f"Missing or invalid editor {name}: {target}")


def build_editor(site_url):
    url = editor_url(site_url)
    root = PROJECT / ".build"
    root.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="editor-", dir=root) as temporary:
        workspace = Path(temporary)
        stage_workspace(PROJECT, workspace)
        environment = {
            **build_environment(),
            "ASTRO_TELEMETRY_DISABLED": "1",
            "SUBWAY_TILE_URL": url,
            "SUBWAY_TILE_CACHE": str(workspace / "cache"),
        }
        files = read_tree(build_astro(PROJECT, workspace, environment))
        check_editor(files, url)
        return files


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--site-url", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        require_new_output(args.output)
        files = build_editor(args.site_url)
        write_site(files, args.output)
        print(f"Prepared {len(files)} Station Type files in {args.output}")
    except (OSError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
