"""Assemble independently checked sites without contacting their builders."""

from dataclasses import dataclass
from hashlib import sha256
from html.parser import HTMLParser
import os
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit

from Tools.Web.site_files import check_paths, open_files, staged_site, write_site


MAX_BYTES = 1_000_000_000


@dataclass(frozen=True)
class Site:
    """The caller grants either one mount or explicit files and subtrees at the root."""

    key: str
    inputs: tuple[str, ...]
    mount: str = ""
    root_paths: tuple[str, ...] = ()
    required: tuple[str, ...] = ("index.html",)

    def claims(self):
        if self.mount and self.mount.endswith("/") and not self.root_paths:
            return (self.mount,)
        if not self.mount and self.root_paths:
            return self.root_paths
        raise ValueError(f"Expected a mount or root paths for {self.key}")

    def public_name(self, name):
        if self.mount:
            return self.mount + name
        for path in self.root_paths:
            if name == path or (path.endswith("/") and name.startswith(path)):
                return name
        raise ValueError(f"{self.key} does not own {name}")


@dataclass(frozen=True)
class File:
    size: int
    digest: bytes


@dataclass(frozen=True)
class CheckedSite:
    key: str
    inputs: tuple[str, ...]
    directory: Path
    files: dict[str, File]

    @classmethod
    def from_bytes(cls, key, inputs, directory, files):
        """Keep the builder's bytes as the reference, even if staging changes them."""
        write_site(files, directory)
        inventory = {
            name: File(len(data), sha256(data).digest()) for name, data in files.items()
        }
        return cls(key, inputs, directory, inventory)

    @classmethod
    def from_directory(cls, key, inputs, directory, names):
        """Only fingerprint the exact files checked by the renderer."""
        names = tuple(names)
        check_paths(names)
        inventory = {
            name: _measure(source)
            for name, source in _exact_files(key, directory, names)
        }
        return cls(key, inputs, directory, inventory)


def _exact_files(key, directory, names):
    remaining = set(names)
    for name, source in open_files(directory):
        if name not in remaining:
            raise ValueError(f"Unexpected output for {key}: {name}")
        remaining.remove(name)
        yield name, source
    if remaining:
        raise ValueError(f"Missing output for {key}: {min(remaining)}")


def _measure(source, destination=None):
    digest = sha256()
    size = 0
    while chunk := source.read(1024 * 1024):
        size += len(chunk)
        digest.update(chunk)
        if destination is not None:
            destination.write(chunk)
    return File(size, digest.digest())


def _copy(site, result, staging):
    for name, source in _exact_files(site.key, result.directory, result.files):
        expected = result.files[name]
        target = staging / site.public_name(name)
        target.parent.mkdir(parents=True, exist_ok=True)
        if os.fstat(source.fileno()).st_size != expected.size:
            raise ValueError(f"Size changed for {site.key}: {name}")
        with target.open("xb") as destination:
            if _measure(source, destination) != expected:
                raise ValueError(f"Content changed for {site.key}: {name}")


class _Navigation(HTMLParser):
    """Products verify their assets and actions. Only Pages sees all local destinations."""

    def __init__(self, base, page, names):
        super().__init__()
        self.base = urlsplit(base)
        self.url = base + page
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
            if not link or "\\" in link:
                raise ValueError(f"Invalid link in {self.page}: {link}")
            target = urlsplit(urljoin(self.url, link))
            if (
                target.scheme != self.base.scheme
                or target.hostname != self.base.hostname
                or target.port not in (None, 443)
            ):
                continue
            path = unquote(target.path, errors="strict")
            if path.startswith(self.base.path):
                name = path[len(self.base.path) :]
                if name in self.names or name.rstrip("/") + "/index.html" in self.names:
                    continue
            raise ValueError(f"Broken link in {self.page}: {link}")


def _by_key(units):
    result = {}
    for unit in units:
        if unit.key in result:
            raise ValueError(f"Repeated site: {unit.key}")
        result[unit.key] = unit
    return result


def assemble(layout, results, *, base, directory_page, output):
    """Accept the whole deployment or leave the destination untouched."""
    if output.parent.is_symlink():
        raise ValueError("Expected a private Pages work directory")
    expected = _by_key(layout)
    received = _by_key(results)
    if expected.keys() != received.keys():
        raise ValueError(
            f"Unexpected or missing sites: {sorted(expected.keys() ^ received.keys())}"
        )

    shared = {".nojekyll": b"", "flyover/index.html": directory_page}
    claims = [
        path.removesuffix("/") for site in expected.values() for path in site.claims()
    ]
    # The root intentionally has no homepage. Reserve it alongside the shared files.
    check_paths([*shared, "index.html", *claims])
    paths = []
    total = sum(map(len, shared.values()))
    for key, site in expected.items():
        result = received[key]
        if result.inputs != site.inputs:
            raise ValueError(f"Wrong inputs for {key}")
        if not site.required or not set(site.required).issubset(result.files):
            raise ValueError(f"Missing entry point for {key}")
        for name, info in result.files.items():
            public = site.public_name(name)
            if any(part.startswith(".") for part in public.split("/")):
                raise ValueError(f"Hidden output: {public}")
            paths.append(public)
            total += info.size
    check_paths([*shared, *paths])
    if total > MAX_BYTES:
        raise ValueError("Combined Pages site exceeds the 1 GB publication budget")

    with staged_site(output) as staging:
        for key, site in expected.items():
            _copy(site, received[key], staging)
        for name, data in shared.items():
            target = staging / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
        names = set(paths).union(shared)
        for name in sorted(names):
            if name.lower().endswith(".html"):
                links = _Navigation(base, name, names)
                links.feed((staging / name).read_text(encoding="utf-8"))
                links.close()
