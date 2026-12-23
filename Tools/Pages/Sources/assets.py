"""Check static asset references against one validated workspace output."""

from html.parser import HTMLParser
from urllib.parse import unquote, urljoin, urlsplit


def _candidates(srcset):
    # A data URL can contain commas. Take the URL token before dropping its
    # optional density or width descriptor.
    while srcset := srcset.lstrip(" \t\r\n\f,"):
        pieces = srcset.split(None, 1)
        url = pieces[0]
        yield url.rstrip(",")
        if len(pieces) == 1:
            break
        srcset = pieces[1] if url.endswith(",") else pieces[1].partition(",")[2]


class _Assets(HTMLParser):
    def __init__(self, files, base_url, name):
        super().__init__()
        self.files = files
        self.base = urlsplit(base_url)
        self.page = urljoin(base_url, name)

    def check(self, value):
        if not value.strip():
            raise ValueError(f"Missing asset URL in {self.page}")
        target = urlsplit(urljoin(self.page, value.strip()))
        if target.scheme in ("data", "blob") or target.hostname != self.base.hostname:
            return
        path = unquote(target.path)
        if (
            not path.startswith(self.base.path)
            or path[len(self.base.path) :] not in self.files
        ):
            raise ValueError(f"Missing or misplaced asset in {self.page}: {value}")

    def handle_starttag(self, tag, attrs):
        attributes = {key: value or "" for key, value in attrs}
        if tag == "base" and "href" in attributes:
            self.page = urljoin(self.page, attributes["href"])
        if tag in ("script", "img", "source") and "src" in attributes:
            self.check(attributes["src"])
        if tag == "link" and {
            "stylesheet",
            "icon",
            "preload",
            "modulepreload",
        }.intersection(attributes.get("rel", "").lower().split()):
            self.check(attributes.get("href", ""))
        if tag in ("img", "source"):
            for value in _candidates(attributes.get("srcset", "")):
                self.check(value)


def validate_assets(files, base_url):
    for name, path in files.items():
        if name.lower().endswith((".html", ".htm")):
            parser = _Assets(files, base_url, name)
            with path.open(encoding="utf-8") as stream:
                while chunk := stream.read(65536):
                    parser.feed(chunk)
            parser.close()
