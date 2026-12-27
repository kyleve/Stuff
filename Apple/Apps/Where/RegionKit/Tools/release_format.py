"""Shared definitions for producing and verifying a RegionKit release offline."""

import hashlib
import json
import math
from urllib.parse import urlencode

NORMALIZED = {
    "tracking": "north-america.geojson.gz",
    "display": "north-america-display.geojson.gz",
}
LOCK = "sources.lock.json"
REPORT = "report.json"
RELEASE_FILES = (*NORMALIZED.values(), REPORT, LOCK)
JOURNAL = ".region-adoption"
BUNDLE_FILES = ("Regions", "regions.json")
CAP_METRES = 25
PRODUCTS = {
    "united-states": {"tracking": "censusTIGER", "display": "censusCartographic"},
    "canada": {"tracking": "statcanDigital", "display": "statcanCartographic"},
}
YEAR_KEYS = {
    "censusTIGER": "usYear",
    "censusCartographic": "usDisplayYear",
    "statcanDigital": "caYear",
    "statcanCartographic": "caYear",
}
CANADA = {
    "10": "NL",
    "11": "PE",
    "12": "NS",
    "13": "NB",
    "24": "QC",
    "35": "ON",
    "46": "MB",
    "47": "SK",
    "48": "AB",
    "59": "BC",
    "60": "YT",
    "61": "NT",
    "62": "NU",
}
US_CODES = set(
    "AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY PR AS GU MP VI".split()
)
UNTRACKED_US_CODES = {"AS", "GU", "MP", "VI"}
STATCAN_SERVICES = {"statcanDigital": "Digital", "statcanCartographic": "Cartographic"}
FIELDS = ("PRUID", "DGUID", "PRENAME", "PRFNAME")
# Independent of the publisher's alphabetical order. Where displays the catalog in this order.
EUROPE_IDS = "at be fr de ie it lu nl pt es ch gb".split()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def european_countries(document):
    # The converter uses these keys as filenames and checks seams pairwise.
    # A missing country would silently remove every check involving it.
    countries = document["countries"]
    require(
        isinstance(countries, dict) and sorted(countries) == sorted(EUROPE_IDS),
        "Expected the complete set of reviewed European countries",
    )
    return countries


def _unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Repeated JSON field {key}")
        result[key] = value
    return result


def _finite_number(token):
    value = float(token)
    require(math.isfinite(value), f"Invalid JSON number {token}")
    return value


def parse_json(data):
    return json.loads(
        data,
        object_pairs_hook=_unique_object,
        parse_constant=_finite_number,
        parse_float=_finite_number,
    )


def read_json(path):
    try:
        return parse_json(regular(path).read_bytes())
    except ValueError as error:
        raise ValueError(f"Invalid JSON at {path}: {error}") from error


def present(path):
    """Only an absent entry is available. In particular, a dangling link is occupied."""
    try:
        path.lstat()
    except FileNotFoundError:
        return False
    return True


def regular(path):
    require(
        not path.is_symlink() and path.is_file(), f"Missing or invalid file: {path}"
    )
    return path


def directory(path):
    require(
        not path.is_symlink() and path.is_dir(), f"Missing or invalid directory: {path}"
    )
    return path


def digest(path):
    """Match the install journal, including journals prepared by the Ruby command."""
    if path.is_symlink():
        raise ValueError(f"Unexpected symbolic link: {path}")
    sha = hashlib.sha256()
    if path.is_dir():
        for child in sorted(path.iterdir()):
            sha.update(child.name.encode() + b"\0" + digest(child).encode())
    else:
        with regular(path).open("rb") as file:
            for block in iter(lambda: file.read(1024 * 1024), b""):
                sha.update(block)
    return sha.hexdigest()


def census_url(product, year):
    if product == "censusTIGER":
        archive = f"TIGER{year}/STATE/tl_{year}_us_state.zip"
    elif product == "censusCartographic":
        archive = f"GENZ{year}/shp/cb_{year}_us_state_500k.zip"
    else:
        raise ValueError(f"Unknown Census product: {product}")
    return f"https://www2.census.gov/geo/tiger/{archive}"


def statcan_service(product, year):
    return f"https://geo.statcan.gc.ca/geo_wa/rest/services/{year}/{STATCAN_SERVICES[product]}_boundary_files/MapServer"


def statcan_requests(product, year, layer):
    """Generate the pinned request set for both conversion and offline validation."""
    require(type(layer) is int and layer >= 0, "Invalid Canadian layer number")
    root = statcan_service(product, year)
    endpoint = f"{root}/{layer}"

    def query(**params):
        return f"{endpoint}/query?" + urlencode(params)

    fields = ",".join(FIELDS)
    urls = {
        f"{product}-service": f"{root}?f=pjson",
        f"{product}-layer": f"{endpoint}?f=pjson",
        f"{product}-inventory": query(
            where="1=1",
            outFields=fields,
            returnGeometry="false",
            orderByFields="PRUID",
            f="geojson",
        ),
    }
    for uid in CANADA:
        key = f"{product}-{uid}"
        where = f"PRUID='{uid}'"
        display = product == "statcanCartographic"
        urls[key] = query(
            where=where,
            outFields=fields,
            returnGeometry="true",
            outSR="4326",
            **({"geometryPrecision": "7"} if display else {}),
            f="geojson",
        )
        # Only the reviewed 2026 cartographic layer has precomputed component counts.
        if not display or year != 2026:
            urls[f"{key}-topology"] = query(
                where=where,
                outFields="PRUID",
                returnGeometry="true",
                outSR="3347",
                f="pbf",
            )
    return urls
