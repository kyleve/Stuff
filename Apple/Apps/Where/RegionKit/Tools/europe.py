"""Build a new, immutable ODbL download from reviewed Overture country rows."""

import argparse
import gzip
import hashlib
import itertools
import json
from pathlib import Path
import subprocess
import tempfile

import shapely

from convert_boundaries import canonical, counts, write_json
from source_cache import cached, digest, publish
from tracking_accuracy import certify_tracking, decode_twkb

TOOLS = Path(__file__).resolve().parent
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
    result = {}
    for role, flag in ROLES.items():
        matches = [row for row in country["areas"] if row[flag]]
        if len(matches) != 1:
            raise ValueError(f"Expected exactly one {role} area")
        result[role] = matches[0]
    return result


def fetch(pin, cache):
    # Optional acquisition only. Offline replay and ordinary builds need no Arrow.
    import pyarrow.fs as fs
    import pyarrow.parquet as pq

    storage = fs.S3FileSystem(anonymous=True, region="us-west-2")
    cache.mkdir(parents=True, exist_ok=True)
    for code, country in pin["countries"].items():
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
            if row != dict(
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


def build(pin, cache, out):
    countries = {}
    features = []
    shapes = {role: {} for role in ROLES}
    for code, country in pin["countries"].items():
        entry = countries[code] = {"name": country["name"], "geometry": {}}
        for role, area in roles(country).items():
            path = cached(cache, area["sha256"], f"{code} {role}")
            source = shapely.from_wkb(path.read_bytes())
            geometry = canonical(source)
            suffix = "both" if area["is_land"] and area["is_territorial"] else role
            name = f"{code}.{suffix}.twkb"
            target = out / name
            if not target.exists():
                data = subprocess.check_output(
                    [
                        "ruby",
                        "-rjson",
                        "-r",
                        str(TOOLS / "tiny_wkb.rb"),
                        "-e",
                        "STDOUT.binmode.write(TinyWKB.encode(JSON.parse(STDIN.read)))",
                    ],
                    input=shapely.to_geojson(geometry).encode(),
                )
                target.write_bytes(data)
                features.append(
                    dict(
                        type="Feature",
                        properties=dict(id=code, purpose=suffix),
                        geometry=json.loads(shapely.to_geojson(geometry)),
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
            inputs=digest(TOOLS / "europe.json"),
            geojson=digest(portable),
        ),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--cache", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if args.output.exists() or args.output.is_symlink():
        parser.error("Use a new output directory")
    output, cache = args.output.resolve(), args.cache.resolve()
    if (
        args.cache.is_symlink()
        or output == cache
        or output in cache.parents
        or cache in output.parents
        or any(
            path == TOOLS.parent or TOOLS.parent in path.parents
            for path in (cache, output)
        )
    ):
        parser.error("Use separate cache and output directories outside RegionKit")
    pin = json.loads((TOOLS / "europe.json").read_text())
    if args.fetch:
        fetch(pin, args.cache)
    with tempfile.TemporaryDirectory(dir=args.output.parent) as tmp:
        stage = Path(tmp) / "europe"
        stage.mkdir()
        build(pin, args.cache, stage)
        if args.output.exists() or args.output.is_symlink():
            parser.error("Use a new output directory")
        stage.rename(args.output)


if __name__ == "__main__":
    main()
