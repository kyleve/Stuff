"""Build and compare RegionKit resources offline. The caller owns the scratch directory."""

import json

from .. import release_format as fmt
from .. import tiny_wkb
from ..release_format import require
from . import _artwork, _release, _sources
from ._catalog import catalog

__all__ = ["build", "catalog", "compare", "inventory"]


def _verify_frames(entry, required):
    code = entry["id"]
    seen = set()
    for frame in entry["artwork"]:
        projection = frame["projection"]
        require(
            all(
                type(projection[key]) in (int, float)
                for key in ("centerLongitude", "midLatitude", "width", "height")
            )
            and -180 <= projection["centerLongitude"] <= 180
            and -90 <= projection["midLatitude"] <= 90
            and 0 < projection["width"] <= 360
            and 0 < projection["height"] <= 180,
            f"Invalid artwork projection for {code}",
        )
        sizes = frame["sizes"]
        require(isinstance(sizes, list) and sizes, f"Empty artwork frame for {code}")
        for name in sizes:
            require(
                name in required and name not in seen,
                f"Unexpected or duplicate artwork {code}/{name}",
            )
            seen.add(name)
    require(seen == required, f"Missing artwork for {code}: {sorted(required - seen)}")


def _verify_files(output, originals, required):
    require(
        {path.name for path in output.iterdir()} == set(fmt.BUNDLE_FILES),
        f"Unexpected or missing bundle files at {output}",
    )
    regions = fmt.directory(output / "Regions")
    expected = set(originals)
    for code, names in required.items():
        expected.update((code, f"{code}/display"))
        expected.update(f"{code}/display/{name}.twkb" for name in names)
    paths = {path.relative_to(regions).as_posix() for path in regions.rglob("*")}
    require(
        paths == expected,
        f"Unexpected or missing geometry files: {sorted(paths ^ expected)}",
    )
    for name in paths:
        path = regions / name
        if not name.endswith(".twkb"):
            fmt.directory(path)
            continue
        data = fmt.regular(path).read_bytes()
        if name in originals:
            require(data == originals[name], f"Changed boundary {name}")
        # The drawing step already decoded every full display boundary.
        if not name.endswith("/full.twkb"):
            tiny_wkb.decode(data)


def build(root, release, output):
    """Rebuild from pinned inputs into an unused directory and return the verified lock."""
    lock, certificates = _release.verify(release)
    tools = root / "Tools"
    features, originals = _sources.read(tools, release, lock, certificates)
    entries = catalog(features, fmt.read_json(tools / "aliases.json"))
    required = {
        entry["id"]: _artwork.views(entry["id"])
        for entry in entries
        if entry["isLoggable"]
    }

    output.mkdir()
    regions = output / "Regions"
    for name, data in originals.items():
        path = regions / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    for entry in entries:
        if entry["isLoggable"]:
            code = entry["id"]
            entry["artwork"] = _artwork.draw(required[code], regions / code / "display")

    manifest = output / "regions.json"
    data = (
        json.dumps(entries, indent=2, ensure_ascii=False, allow_nan=False) + "\n"
    ).encode()
    manifest.write_bytes(data)
    staged = fmt.regular(manifest).read_bytes()
    for node in fmt.parse_json(staged):
        if node["isLoggable"]:
            _verify_frames(node, required[node["id"]].keys())
    require(staged == data, "Changed staged catalog")
    _verify_files(output, originals, required)
    return lock


def compare(expected, actual):
    """Compare only generated resources. The app's localization is managed separately."""
    for name in fmt.BUNDLE_FILES:
        path = fmt.directory(actual) / name
        if name == "Regions":
            fmt.directory(path)
        else:
            fmt.regular(path)
        require(
            fmt.digest(expected / name) == fmt.digest(path),
            f"Generated {name} differs from {path}",
        )


def inventory(output):
    """Count shared country files once on disk and separately for each logical use."""
    entries = fmt.read_json(output / "regions.json")
    regions = output / "Regions"
    originals = {}
    by_id = {}
    drawings = []
    for entry in entries:
        if not entry["isLoggable"]:
            continue
        code = entry["id"]
        by_id[code] = {}
        for role, boundary in entry["geometry"].items():
            name = boundary["file"]
            originals[name] = (regions / name).stat().st_size
            by_id[code][role] = originals[name]
        for frame in entry["artwork"]:
            for name in frame["sizes"]:
                drawings.append(
                    (regions / code / "display" / f"{name}.twkb").stat().st_size
                )
    return {
        "uniqueBytes": sum(originals.values()) + sum(drawings),
        "uniqueFiles": len(originals) + len(drawings),
        "artworkBytes": sum(drawings),
        "artworkFiles": len(drawings),
        "logicalReferences": sum(map(len, by_id.values())) + len(drawings),
        "bytesByRole": {
            role: sum(sizes[role] for sizes in by_id.values())
            for role in fmt.NORMALIZED
        },
        "defaultTrackingBytes": sum(
            by_id[code]["tracking"] for code in ("us-CA", "us-NY")
        ),
        "bytesByID": by_id,
    }
