"""Build a new, immutable ODbL download from reviewed Overture country rows."""

import gzip
import hashlib
import itertools
import json
from pathlib import Path
import tempfile

import shapely

from .. import release_format as fmt
from .. import tiny_wkb
from .geometry import canonical, counts, write_json
from .source_cache import cached, digest, publish
from .tracking_accuracy import certify_tracking, decode_twkb

ROLES = {"tracking": "is_territorial", "display": "is_land"}
# Witnesses in the reviewed territorial overlaps. Exact source hashes and
# geometric equality below protect the entire seams, including gaps.
OVERLAPS = {
    ("de", "lu"): (6.436277, 49.647322),
    ("de", "nl"): (6.452503, 53.629480),
    ("es", "fr"): (3.393552, 42.472626),
    ("fr", "it"): (6.867341, 45.830125),
}


def roles(country):
    for area in country["areas"]:
        if not all(type(area[flag]) is bool for flag in ROLES.values()):
            raise ValueError("Expected Boolean area flags")
        if not any(area[flag] for flag in ROLES.values()):
            raise ValueError("Area must serve at least one role")
    result = {}
    for role, flag in ROLES.items():
        matches = [row for row in country["areas"] if row[flag]]
        if len(matches) != 1:
            raise ValueError(f"Expected exactly one {role} area")
        result[role] = matches[0]
    return result


def _fetch(countries, cache):
    # Optional acquisition only. Offline replay and ordinary builds need no Arrow.
    import pyarrow.fs as fs
    import pyarrow.parquet as pq

    storage = fs.S3FileSystem(anonymous=True, region="us-west-2")
    cache.mkdir(parents=True, exist_ok=True)
    for code, country in countries.items():
        for area in country["areas"]:
            table = pq.ParquetFile(
                "overturemaps-us-west-2/" + area["key"], filesystem=storage
            )
            rows = table.read_row_group(
                area["group"],
                columns=[
                    "id",
                    "country",
                    "subtype",
                    "division_id",
                    "is_land",
                    "is_territorial",
                    "geometry",
                ],
            )
            (index,) = [
                i
                for i, value in enumerate(rows["id"].to_pylist())
                if value == area["id"]
            ]
            row = rows.slice(index, 1).to_pylist()[0]
            data = row.pop("geometry")
            if any(row[k] is not area[k] for k in ROLES.values()) or row != dict(
                id=area["id"],
                country=code.upper(),
                subtype="country",
                division_id=country["division"],
                **{k: area[k] for k in ROLES.values()},
            ):
                raise ValueError(f"Unexpected Overture membership for {code}")
            if hashlib.sha256(data).hexdigest() != area["sha256"]:
                raise ValueError(f"Changed publisher geometry for {code}")
            with tempfile.NamedTemporaryFile(dir=cache) as temp:
                temp.write(data)
                temp.flush()
                publish(Path(temp.name), area["sha256"], code)


def validate_tracking(shapes):
    for a, b in itertools.combinations(sorted(shapes), 2):
        left, right = shapes[a], shapes[b]
        witness = OVERLAPS.get((a, b))
        if witness:
            point = shapely.Point(*witness)
            if not (left.contains(point) and right.contains(point)):
                raise ValueError(f"Missing reviewed overlap {a}/{b}")
        elif left.relate_pattern(right, "T********"):
            raise ValueError(f"Unexpected overlap {a}/{b}")


# Reviewed adjacency is independent of the input hashes. On refresh, two
# individually valid polygons can lose their common edge. Britain and France
# share a maritime edge only. The Belgian/Dutch display seam has a small
# overlap after rounding, confined to this exact pinned pair.
LAND_NEIGHBORS = set(
    "at-ch at-de at-it be-de be-fr be-lu be-nl ch-de ch-fr ch-it de-fr de-lu de-nl es-fr es-pt fr-it fr-lu gb-ie".split()
)


def validate_seams(shapes, role):
    expected = LAND_NEIGHBORS.copy()
    overlaps = {"de-lu", "de-nl", "fr-it"}
    if role == "tracking":
        expected.add("fr-gb")
        overlaps.add("es-fr")
    else:
        overlaps.add("be-nl")
    for a, b in itertools.combinations(sorted(shapes), 2):
        pair = f"{a}-{b}"
        left, right = shapes[a], shapes[b]
        if pair not in expected:
            if left.intersects(right):
                raise ValueError(f"Unexpected {role} contact {pair}")
        elif pair in overlaps:
            if not left.overlaps(right):
                raise ValueError(f"Missing {role} overlap {pair}")
        elif not left.relate_pattern(
            right, "F***1****"
        ) or not shapely.coverage_is_valid([left, right]):
            raise ValueError(f"Broken {role} seam {pair}")


def prepare(source, cache, out, *, fetch):
    # A maintainer may change the input file while a download runs. Pin the
    # exact bytes that selected the rows, even if that file has changed since.
    inputs = fmt.regular(source).read_bytes()
    pin = fmt.parse_json(inputs)
    reviewed = fmt.european_countries(pin)
    areas = {code: roles(country) for code, country in reviewed.items()}
    if fetch:
        _fetch(reviewed, cache)

    countries = {}
    features = []
    shapes = {role: {} for role in ROLES}
    for code, country in reviewed.items():
        entry = countries[code] = {"name": country["name"], "geometry": {}}
        for role, area in areas[code].items():
            path = cached(cache, area["sha256"], f"{code} {role}")
            source = shapely.from_wkb(path.read_bytes())
            geometry = canonical(source)
            suffix = "both" if area["is_land"] and area["is_territorial"] else role
            name = f"{code}.{suffix}.twkb"
            target = out / name
            if not target.exists():
                geojson = json.loads(shapely.to_geojson(geometry))
                target.write_bytes(tiny_wkb.encode(geojson))
                features.append(
                    dict(
                        type="Feature",
                        properties=dict(id=code, purpose=suffix),
                        geometry=geojson,
                    )
                )
            decoded = decode_twkb(target.read_bytes())
            if (
                not decoded.is_valid
                or not decoded.equals(geometry)
                or counts(decoded) != counts(source)
            ):
                raise ValueError(f"Changed components or invalid {name}")
            for label, probe in pin["probes"].items():
                point = shapely.Point(*probe[:2])
                expected = probe[-1 if role == "display" else 2] == code.upper()
                if (
                    source.covers(point) != expected
                    or decoded.covers(point) != expected
                ):
                    raise ValueError(f"Unexpected {label} in {name}")
            shapes[role][code] = decoded
            entry["geometry"][role] = dict(
                file=name, area=area["id"], sha256=digest(target)
            )
            if role == "tracking":
                # A joint partition would erase genuine overlaps. Exact equality
                # to every pinned input preserves even sub-metre shared edges.
                if not decoded.equals(source):
                    raise ValueError(f"Changed territorial coverage for {code}")
                cert = certify_tracking(
                    {code: source},
                    {code: geometry},
                    {code: {area["id"]: digest(path)}},
                    {},
                )[code]
                if cert["sha256"] != digest(target) or cert["upperBoundMetres"] != 0:
                    raise ValueError(f"Inexact tracking certificate for {code}")
                entry["trackingAccuracy"] = cert
    validate_tracking(shapes["tracking"])
    for role, members in shapes.items():
        validate_seams(members, role)
    portable = out / "countries.geojson.gz"
    with (
        portable.open("wb") as stream,
        gzip.GzipFile(filename="", mode="wb", fileobj=stream, mtime=0) as gz,
    ):
        gz.write(
            json.dumps(
                dict(type="FeatureCollection", features=features), separators=(",", ":")
            ).encode()
        )
    write_json(
        out / "sources.lock.json",
        dict(
            format=1,
            release=pin["release"],
            countries=countries,
            inputs=hashlib.sha256(inputs).hexdigest(),
            geojson=digest(portable),
        ),
    )
