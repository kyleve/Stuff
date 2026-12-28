"""Join the two boundary roles by stable ID, preserving the tracking catalog's order."""

import gzip
from hashlib import sha256

from .. import release_format as fmt
from .. import tiny_wkb
from ..release_format import require
from ._release import read_product


def _country(code, name, *, loggable):
    return dict(id=code, name=name, kind="country", isLoggable=loggable)


def _subdivision(properties, role, certificates):
    code = properties["id"]
    require(code in certificates, f"Unexpected {role} region {code}")
    state = code.startswith("us-")
    parent = "united-states" if state else "canada"
    kind = "state" if state else "province"
    if code == "us-DC":
        kind = "federalDistrict"
    elif code in ("us-PR", "ca-NT", "ca-NU", "ca-YT"):
        kind = "territory"
    require(
        properties["parentID"] == parent
        and properties["kind"] == kind
        and properties["isLoggable"] is True,
        f"Wrong parent, kind or logging eligibility for {role} region {code}",
    )
    require(
        properties["source"] == fmt.PRODUCTS[parent][role],
        f"Wrong {role} product for {code}",
    )
    return code


def _north_america(release, lock, certificates, files):
    entries = {}
    for role, name in fmt.NORMALIZED.items():
        data = read_product(release, name, lock["normalized"][role])
        collection = fmt.parse_json(gzip.decompress(data))
        require(
            collection["type"] == "FeatureCollection", f"Expected features in {name}"
        )
        seen = set()
        for feature in collection["features"]:
            props = feature["properties"]
            code = _subdivision(props, role, certificates)
            require(code not in seen, f"Duplicate {role} region {code}")
            seen.add(code)
            data = tiny_wkb.encode(feature["geometry"])
            if role == "tracking":
                require(
                    sha256(data).hexdigest() == certificates[code],
                    f"Uncertified tracking geometry for {code}",
                )
                # The display product can have a different order, vintage or spelling.
                entries[code] = {
                    key: props[key]
                    for key in ("id", "name", "kind", "isLoggable", "parentID")
                }
                entries[code]["geometry"] = {}
                path = f"{code}/tracking.twkb"
            else:
                path = f"{code}/display/full.twkb"
            product = props["source"]
            year = lock[fmt.YEAR_KEYS[product]]
            entries[code]["geometry"][role] = dict(
                file=path, product=product, year=year
            )
            files[path] = data
        require(seen == certificates.keys(), f"Missing {role} regions")
        del collection
    return list(entries.values())


def _europe(tools, files):
    directory = fmt.directory(tools / "source" / "europe")
    pinned = fmt.regular(directory / fmt.LOCK).read_bytes()
    require(
        sha256(pinned).hexdigest()
        == fmt.regular(tools / "europe.sha256").read_text().strip(),
        "Changed European release lock",
    )
    lock = fmt.parse_json(pinned)
    require(
        type(lock["format"]) is int
        and lock["format"] == 1
        and lock["release"] == "2026-11-18.0",
        "Unknown European release",
    )
    for path, expected in (
        (tools / "europe.json", lock["inputs"]),
        (directory / "countries.geojson.gz", lock["geojson"]),
    ):
        require(
            fmt.digest(fmt.regular(path)) == expected, f"Changed European input {path}"
        )
    year = int(lock["release"][:4])
    countries = fmt.european_countries(lock)
    for code in fmt.EUROPE_IDS:
        member = countries[code]
        geometry = member["geometry"]
        require(
            geometry.keys() == fmt.NORMALIZED.keys(),
            f"Incomplete European boundaries for {code}",
        )
        cert = member["trackingAccuracy"]
        bound = cert["upperBoundMetres"]
        require(
            type(bound) in (int, float)
            and bound == 0
            and cert["sha256"] == geometry["tracking"]["sha256"],
            f"Uncertified tracking geometry for {code}",
        )
        shared = geometry["display"]["file"] == geometry["tracking"]["file"]
        entry = _country(code, member["name"], loggable=True)
        entry["geometry"] = {}
        for role, area in geometry.items():
            data = fmt.regular(directory / area["file"]).read_bytes()
            require(
                sha256(data).hexdigest() == area["sha256"],
                f"Changed European {role} geometry for {code}",
            )
            path = (
                f"{code}/display/full.twkb"
                if role == "display" or shared
                else f"{code}/tracking.twkb"
            )
            files[path] = data
            entry["geometry"][role] = dict(file=path, product="overture", year=year)
        yield entry


def read(tools, release, lock, certificates):
    files = {}
    subdivisions = _north_america(release, lock, certificates, files)
    entries = [
        *(node for node in subdivisions if node["parentID"] == "united-states"),
        _country("canada", "Canada", loggable=False),
        *(node for node in subdivisions if node["parentID"] == "canada"),
        _country("united-states", "United States", loggable=False),
        *_europe(tools, files),
    ]
    return entries, files
