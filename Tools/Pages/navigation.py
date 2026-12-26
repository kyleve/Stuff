"""Check page navigation against the final public paths, without fetching any URLs."""

from html.parser import HTMLParser
import posixpath
import unicodedata
from urllib.parse import unquote, urlsplit


def check_navigation(base, directory, names):
    for name in sorted(names):
        if name.lower().endswith(".html"):
            links = _Navigation(base, name, names)
            links.feed((directory / name).read_text(encoding="utf-8"))
            links.close()


def _host(url):
    # Astro can spell a configured Unicode host using Punycode. Decoding the
    # labels directly avoids the legacy IDNA mapping from faß to fass.
    host = unicodedata.normalize("NFKC", unquote(url.hostname or "", errors="strict"))
    labels = (
        label[4:].encode("ascii").decode("punycode")
        if label.startswith("xn--")
        else label
        for label in host.lower().replace("。", ".").split(".")
    )
    return unicodedata.normalize("NFC", ".".join(labels))


class _Navigation(HTMLParser):
    """Products verify their assets and actions. Only Pages sees all local destinations."""

    def __init__(self, base, page, names):
        super().__init__()
        self.base = urlsplit(base)
        self.host = _host(self.base)
        self.page = page
        self.names = names

    def handle_starttag(self, tag, attrs):
        if tag == "base":
            raise ValueError(f"Unexpected base URL in {self.page}")
        if tag not in ("a", "area"):
            return
        for key, link in attrs:
            if key != "href":
                continue
            try:
                valid = self._resolves(link)
            except ValueError as error:
                raise ValueError(f"Invalid link in {self.page}: {link}") from error
            if not valid:
                raise ValueError(f"Broken link in {self.page}: {link}")

    def _resolves(self, link):
        if not link or "\\" in link:
            return False
        target = urlsplit(link.strip())
        if target.scheme and target.scheme != self.base.scheme:
            return True
        if target.netloc and (
            _host(target) != self.host or target.port not in (None, 443)
        ):
            return True
        if not target.path:
            # Fragments and queries refer to this page. The host has no root index.
            return not target.netloc
        # Resolve absolute and relative paths alike. urljoin can leave dot
        # segments in absolute URLs and discard a trailing semicolon.
        relative = unquote(target.path, errors="strict")
        path = posixpath.normpath(
            posixpath.join(self.base.path, posixpath.dirname(self.page), relative)
        )
        if not path.startswith(self.base.path):
            return False
        name = path[len(self.base.path) :]
        directory = relative.rsplit("/", 1)[-1] in ("", ".", "..")
        return (
            not directory and name in self.names
        ) or f"{name}/index.html" in self.names
