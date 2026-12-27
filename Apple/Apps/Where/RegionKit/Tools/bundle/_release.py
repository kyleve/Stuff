"""Validate the reviewed North American release without importing a converter."""

from hashlib import sha256
import math
import re
from urllib.parse import parse_qsl

from .. import release_format as fmt
from ..release_format import require
from ..tiny_wkb import DECIMALS


def _number(value):
    return type(value) is int or (type(value) is float and math.isfinite(value))


def _checksum(value):
    return isinstance(value, str) and re.fullmatch("[0-9a-f]{64}", value)


def _text(record, fields):
    for field in fields:
        value = record.get(field)
        require(isinstance(value, str) and value.strip(), f"Missing or invalid {field}")


def _provenance(lock):
    sources = lock["sources"]
    require(sources.keys() == fmt.YEAR_KEYS.keys(), "Expected all four source products")
    for product, key in fmt.YEAR_KEYS.items():
        year = lock[key]
        require(type(year) is int and 2000 <= year <= 2099, f"Invalid {key}")
        source = sources[product]
        _text(source, ("product", "publisher", "includes", "license"))
        require(
            source["referenceDate"] == f"{year}-01-01",
            f"Wrong {product} reference date",
        )

    toolchain = lock["toolchain"]
    _text(toolchain, ("python", "GEOS", "PROJ"))
    _text(toolchain["packages"], ("numpy", "pyproj", "pyshp", "shapely", "certifi"))
    require(
        _checksum(toolchain["projectionDatabaseSHA256"])
        and toolchain["projectionNetworkEnabled"] is False,
        "Incomplete offline projection pins",
    )

    conversion = lock["conversion"]
    _text(conversion, ("algorithm", "winding"))
    tracking = conversion["tracking"]
    _text(tracking, ("restorationMethod",))
    request = conversion["canadianRequest"]
    require(
        conversion["normalizedEPSG"] == 4326
        and conversion["coordinateDecimals"] == DECIMALS
        and request
        == {
            "outSR": 4326,
            "displayGeometryPrecision": DECIMALS,
            "serverReprojects": True,
        }
        and request["serverReprojects"] is True
        and conversion["usSourceEPSG"] == 4269
        and conversion["canadianProjection"] == 3347
        and all(
            type(conversion["usProjections"][group]) is int
            for group in ("continental", "AK", "HI", "PR")
        ),
        "Incorrect WGS84 or source projections",
    )
    require(
        conversion["canadianNearDuplicateToleranceMetres"] == 0.02
        and tracking["maximumDisplacementMetres"] == fmt.CAP_METRES
        and tracking["initialToleranceMetres"] == 180,
        "Incorrect tracking simplification settings",
    )
    for role in ("usDisplay", "caDisplay"):
        tolerance = conversion[role]["toleranceMetres"]
        require(_number(tolerance) and tolerance >= 0, f"Invalid tolerance for {role}")


def _publisher_urls(lock, pins):
    urls = {
        f"{product}-state": fmt.census_url(product, lock[fmt.YEAR_KEYS[product]])
        for product in fmt.PRODUCTS["united-states"].values()
    }
    for product in fmt.STATCAN_SERVICES:
        layer_key = f"{product}-layer"
        require(layer_key in pins, f"Missing input pin {layer_key}")
        # The service chooses the numeric layer ID. Verify its host, service,
        # vintage and every dependent query against that same layer.
        root = fmt.statcan_service(product, lock["caYear"])
        match = re.fullmatch(
            re.escape(root) + r"/([0-9]+)\?f=pjson", pins[layer_key]["url"]
        )
        require(match, f"Wrong publisher URL for {layer_key}")
        urls.update(fmt.statcan_requests(product, lock["caYear"], int(match[1])))
    return urls


def _pins(lock):
    inputs = lock["inputs"]
    require(isinstance(inputs, list) and inputs, "Expected release input pins")
    pins = {pin["key"]: pin for pin in inputs}
    urls = _publisher_urls(lock, pins)
    require(
        len(inputs) == len(pins) and pins.keys() == urls.keys(),
        "Missing or duplicate release input pins",
    )
    for key, url in urls.items():
        pin = pins[key]
        require(
            type(pin["bytes"]) is int and pin["bytes"] > 0 and _checksum(pin["sha256"]),
            f"Invalid checksum or size for {key}",
        )
        # Query order is immaterial. Preserve repeated parameters so an extra
        # coordinate precision or geometry filter cannot masquerade as the pin.
        path, separator, query = pin["url"].partition("?")
        expected, question, params = url.partition("?")
        if question:
            valid = (
                path == expected
                and separator
                and "#" not in query
                and sorted(
                    parse_qsl(query, keep_blank_values=True, strict_parsing=True)
                )
                == sorted(parse_qsl(params))
            )
        else:
            valid = pin["url"] == url
        require(valid, f"Wrong publisher URL for {key}")
    return {key: pin["sha256"] for key, pin in pins.items()}


def _membership(rows, year):
    """Validate every member, including the four territories outside the catalog."""
    us = {}
    canada = {}
    for row in rows:
        if row["countryID"] == "united-states":
            code, fips = row["STUSPS"], row["STATEFP"]
            catalog_id = None if code in fmt.UNTRACKED_US_CODES else f"us-{code}"
            require(
                code not in us
                and re.fullmatch("[0-9]{2}", fips)
                and row["GEOID"] == fips
                and row["catalogID"] == catalog_id,
                f"Invalid US source member {code}",
            )
            us[code] = fips
        else:
            uid = row["PRUID"]
            code = fmt.CANADA[uid]
            require(
                uid not in canada
                and row["countryID"] == "canada"
                and row["postalCode"] == code
                and row["DGUID"] == f"{year}A0002{uid}"
                and row["catalogID"] == f"ca-{code}",
                f"Invalid Canadian source member {uid}",
            )
            canada[uid] = code
    require(
        us.keys() == fmt.US_CODES and len(set(us.values())) == len(us),
        "Invalid US source inventory",
    )
    require(canada == fmt.CANADA, "Invalid Canadian source inventory")
    return us


def _certificates(accuracy, pins):
    require(
        accuracy["capMetres"] == fmt.CAP_METRES, "Incorrect tracking displacement cap"
    )
    sources = {
        f"us-{code}": ("censusTIGER-state",)
        for code in fmt.US_CODES - fmt.UNTRACKED_US_CODES
    }
    for uid, code in fmt.CANADA.items():
        key = f"statcanDigital-{uid}"
        sources[f"ca-{code}"] = (key, f"{key}-topology")
    members = accuracy["members"]
    require(
        members.keys() == sources.keys(),
        "Tracking certificate membership differs from the source inventory",
    )
    bounds = []
    for code, keys in sources.items():
        member = members[code]
        require(
            member["sourceSHA256"] == {key: pins[key] for key in keys},
            f"Incorrect source hashes for {code}",
        )
        bound = member["upperBoundMetres"]
        require(
            _number(bound)
            and 0 <= bound <= fmt.CAP_METRES
            and _checksum(member["sha256"]),
            f"Invalid tracking accuracy certificate for {code}",
        )
        bounds.append(bound)
    maximum = accuracy["maximumUpperBoundMetres"]
    require(
        _number(maximum) and max(bounds) == maximum, "Incorrect maximum tracking bound"
    )
    return {code: member["sha256"] for code, member in members.items()}


def read_product(release, name, pin):
    """Consume exactly the verified bytes, even if someone replaces the source."""
    require(pin["file"] == name, f"Unexpected filename for {name}")
    data = fmt.regular(release / name).read_bytes()
    require(sha256(data).hexdigest() == pin["sha256"], f"Hash mismatch for {name}")
    return data


def verify(release):
    lock = fmt.read_json(fmt.directory(release) / fmt.LOCK)
    require(
        type(lock["version"]) is int and lock["version"] == 4,
        "Unsupported release lock version. Run north-america refresh with the three source years.",
    )
    _provenance(lock)
    pins = _pins(lock)
    normalized = lock["normalized"]
    require(normalized.keys() == fmt.NORMALIZED.keys(), "Missing normalized products")
    report = fmt.parse_json(read_product(release, fmt.REPORT, lock["report"]))
    rows = report["sourceMembership"]
    require(
        _membership(rows["tracking"], lock["caYear"])
        == _membership(rows["display"], lock["caYear"]),
        "Tracking and display source members disagree",
    )
    return lock, _certificates(report["trackingAccuracy"], pins)
