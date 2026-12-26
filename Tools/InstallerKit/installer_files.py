"""Check the public InstallerKit tree before staging a preview or Pages upload."""

from html.parser import HTMLParser
import json
from urllib.parse import urljoin, urlsplit

from Tools.InstallerKit.installer_installation import install_url, site_url
from Tools.Web.site_files import join_files


class PageLinks(HTMLParser):
    def __init__(self, page, root, files):
        super().__init__()
        self.page = page
        self.root = root
        self.files = files
        self.installs = set()

    def handle_starttag(self, tag, attrs):
        for key, value in attrs:
            if key in ("href", "src"):
                self.check(value, anchor=tag == "a" and key == "href")
            elif key == "srcset":
                if not value:
                    raise ValueError(f"Empty source set on {self.page}")
                for candidate in value.split(","):
                    self.check(candidate.strip().partition(" ")[0])

    def check(self, value, *, anchor=False):
        if not value:
            raise ValueError(f"Empty link on {self.page}")
        if anchor and value.startswith("itms-services:"):
            self.installs.add(value)
            return
        target = urlsplit(urljoin(self.root + self.page, value))
        base = urlsplit(self.root)
        if anchor and target.scheme == "https" and target.netloc == "github.com":
            return
        if (
            target.scheme == "https"
            and target.netloc == base.netloc
            and target.path.startswith(base.path)
        ):
            path = target.path[len(base.path) :]
            if not path or path.endswith("/"):
                path += "index.html"
            if path in self.files:
                return
        raise ValueError(f"Invalid installer link on {self.page}: {value}")


def install_links(install, root):
    """The site offers the latest build, but clients need every active manifest."""
    catalog = json.loads(install["updates.json"])
    manifests = set()
    actions = {"apps/index.html": set()}
    for app in catalog["apps"]:
        app_path = f"apps/{app['id']}"
        actions[f"{app_path}/index.html"] = set()
        for channel in app["channels"]:
            page = f"{app_path}/{channel['name']}/index.html"
            actions[page] = set()
            if not channel["active"]:
                continue
            for release in channel["releases"]:
                manifests.add(release["manifestURL"])
            action = install_url(channel["releases"][0]["manifestURL"])
            actions[page].add(action)
            actions[f"{app_path}/index.html"].add(action)
            if channel["name"] == "main":
                actions["apps/index.html"].add(action)
    if manifests != {root + path for path in install if path != "updates.json"}:
        raise ValueError("Installer files do not match the active manifests")
    return actions


def assemble(rendered, install, feed_url):
    files = join_files(rendered, install, {".nojekyll": b""})
    if "updates.json" not in install or "apps/index.html" not in rendered:
        raise ValueError("Missing installer feed or app library")
    root = site_url(feed_url)
    expected = install_links(install, root)
    for name, contents in rendered.items():
        if not name.startswith(("apps/", "assets/", "_astro/")) or name.endswith(
            "site.json"
        ):
            raise ValueError(f"Unexpected installer output: {name}")
        if name.endswith(".html"):
            links = PageLinks(name, root, files)
            links.feed(contents.decode())
            links.close()
            if links.installs != expected.pop(name, None):
                raise ValueError(f"Unexpected installation actions on {name}")
    if expected:
        raise ValueError(f"Missing installer page: {next(iter(expected))}")
    return files
