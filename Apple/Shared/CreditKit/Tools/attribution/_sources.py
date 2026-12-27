"""Derive CreditKit's ordered list of credits without looking up notices."""

from dataclasses import dataclass
import json
from pathlib import Path
import re
import unicodedata

from ._swift import packages_for


KINDS = ("library", "developmentTool")
SLUG = re.compile(r"[A-Za-z0-9-]+/(?!\.{1,2}$)[A-Za-z0-9_.-]+")
GITHUB_LOCATION = re.compile(
    r"(?:(?:https?://|git://|ssh://(?:git@)?)github\.com/|git@github\.com:)([^/]+/[^/]+?)(?:\.git)?/?"
)


def _text(value, field):
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"expected a nonempty {field}")
    value.encode("utf-8")
    return value


def _names(source, field):
    names = source[field]
    if not isinstance(names, list):
        raise ValueError(f"expected a list in {field}")
    return [_text(name, field) for name in names]


def _path(root, value):
    path = Path(_text(value, "path"))
    if path.is_absolute() or ".." in path.parts:
        raise ValueError(f"expected a checkout-relative path, got {path}")
    return root / path


def read_object(path):
    def unique_fields(pairs):
        result = dict(pairs)
        if len(result) != len(pairs):
            raise ValueError(f"duplicate field in {path}")
        return result

    data = json.loads(path.read_bytes(), object_pairs_hook=unique_fields)
    if not isinstance(data, dict):
        raise ValueError(f"expected an object in {path}")
    return data


@dataclass(frozen=True)
class Credit:
    name: str
    kind: str
    slug: str
    ref: str
    version: str

    @property
    def fields(self):
        return {
            "name": self.name,
            "kind": self.kind,
            "version": self.version,
            "homepageURL": f"https://github.com/{self.slug}",
        }


def _credit(name, kind, slug, ref, version):
    if not SLUG.fullmatch(_text(slug, "GitHub repository")):
        raise ValueError(f"invalid GitHub repository for {name}")
    if not re.fullmatch("[0-9a-fA-F]{40}", _text(ref, "revision")):
        raise ValueError(f"{name} requires a full Git revision")
    display = ref[:12] if version is None else _text(version, "version")
    return Credit(_text(name, "credit name"), kind, slug, ref, display)


def _repository(location):
    match = GITHUB_LOCATION.fullmatch(_text(location, "location"))
    if not match or not SLUG.fullmatch(match[1]):
        raise ValueError("expected a GitHub repository URL")
    return match[1]


def _resolved(path, linked, shipped):
    pins = read_object(path)["pins"]
    if not isinstance(pins, list):
        raise ValueError(f"expected a list of pins in {path}")
    seen = set()
    for pin in pins:
        identity = _text(pin["identity"], "package identity").lower()
        if identity not in linked:
            continue
        if identity in seen:
            raise ValueError(f"ambiguous pin for {identity} in {path}")
        seen.add(identity)
        slug = _repository(pin["location"])
        # A fork can have the same SwiftPM identity as the original. Do not
        # fetch the old owner's notice from a stale lockfile.
        declared = linked[identity]
        if declared is not None and _repository(declared).lower() != slug.lower():
            raise ValueError(
                f"pin for {identity} in {path} names a different repository"
            )
        state = pin["state"]
        kind = "library" if identity in shipped else "developmentTool"
        yield _credit(
            slug.split("/")[1], kind, slug, state["revision"], state.get("version")
        )
    if missing := linked.keys() - seen:
        raise ValueError(f"linked but unresolved in {path}: {sorted(missing)}")


def _credits(root, source):
    source_type = source["type"]
    if "kind" in source and source["kind"] not in KINDS:
        raise ValueError(f"unknown kind {source['kind']!r}")
    if source_type in ("agentSkills", "developmentTools"):
        kind = source["kind"]
        for name, entry in read_object(_path(root, source["manifest"])).items():
            yield _credit(name, kind, entry["repo"], entry["ref"], entry.get("version"))
        return
    if source_type == "swiftPackageManager":
        linked, shipped = packages_for(
            _path(root, source["manifest"]), _names(source, "shippedFrom")
        )
    elif source_type == "shippedBinaryPackages":
        shipped = {name.lower() for name in _names(source, "identities")}
        linked = dict.fromkeys(shipped)
        if not shipped:
            raise ValueError("expected at least one binary package identity")
    else:
        raise ValueError(f"unknown source type {source_type!r}")
    yield from _resolved(_path(root, source["resolved"]), linked, shipped)


def read_sources(root, config):
    data = read_object(_path(root, config))
    try:
        output = _path(root, data["output"])
        sources = data["sources"]
        if not isinstance(sources, list) or not sources:
            raise ValueError("expected a list of sources")
        credits = []
        for source in sources:
            credits.extend(
                sorted(
                    _credits(root, source),
                    key=lambda c: (KINDS.index(c.kind), c.name.casefold()),
                )
            )
    except KeyError as error:
        raise ValueError(f"missing field {error}") from error
    except TypeError as error:
        raise ValueError("invalid attribution source or pin") from error
    if not credits:
        raise ValueError("report has no credits")
    names = set()
    for credit in credits:
        # Swift compares canonically equivalent names as the same row ID.
        key = unicodedata.normalize("NFC", credit.name.casefold())
        if key in names:
            raise ValueError(f"duplicate credit name {credit.name}")
        names.add(key)
    return output, credits
