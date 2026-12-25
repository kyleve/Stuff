# Reproduce the November experiment

Use the converter at `eb5a2acdf`, Ruby 3.4.10 and Python 3.12.14 with [the pinned wheels](../../../Apple/Apps/Where/RegionKit/Tools/Boundaries/requirements-boundaries.txt). The trial used PyArrow 26.0.1 for extraction only. Keep raw rows outside Git. The [inventory](november.json) supplies all extraction keys, inputs, expectations and output digests. Overture rotates public releases, so retain the verified WKB by digest for offline replay.

## Extract once

Use anonymous S3 in us-west-2, bucket `overturemaps-us-west-2`. For each inventory area, read its Parquet `key` and zero-based `group`, select its `id` and check `country`, `division_id`, `is_land` and `is_territorial`. Save the raw `geometry` bytes. Require the recorded SHA-256 before use. To rebuild the inventory from scratch, scan both types under `release/2026-11-18.0/theme=divisions/`. The equivalent selection is below. Include AD, MC, SM and VA as controls. Gibraltar returned no country row. Check for missing and duplicate roles separately.

```sql
SELECT d.id, d.perspectives, a.id, a.country, a.is_land, a.is_territorial,
       a.geometry, a.sources, a.version
FROM division_area a JOIN division d ON a.division_id = d.id
WHERE a.subtype = 'country' AND d.subtype = 'country' AND a.country = d.country
  AND a.country IN ('AT','BE','CH','DE','ES','FR','GB','IE','IT','LU','NL','PT',
                    'AD','GI','MC','SM','VA')
```

## Replay without network

From the repository root set `PYTHONPATH=Where/RegionKit/Tools`. The following is the equivalent of the scratch driver. Run once per role and repeat into a fresh directory. Use sorted country codes CH, FR, IT and PT. Read the probes as longitude, latitude followed by the expected territorial and optional land owner. Treat owners outside the four as absent during conversion.

1. Decode WKB with `shapely.from_wkb`. For the failed joint trial build one `convert_boundaries.Member` per country with code and properties ID equal to the uppercase code, source overture, empty membership, original geometry, EPSG 3035 and a single input key mapped to its WKB hash. Call `convert_subdivisions(members, "sample", probesXY, role, hashes)` with default display tolerance. Repeat individually to diagnose independent simplification. Decode the resulting tracking bytes and test each Swiss pair using `shapely.coverage_is_valid`.
2. For the successful trial use the exact operations below for each original polygon. The Ruby writer takes the GeoJSON geometry object. Save its bytes. Check decoded validity, equality to normalized geometry, unchanged counts and all probe predicates with `covers`. For tracking also require equality to original geometry, the certificate hash and the reported bound. Compare output hashes and counts to `sample` in the inventory. Store the per-role reports as sorted JSON and compare the two directories using `diff -qr`.
3. For the overlap table transform the original country polygons to EPSG:3035 with `always_xy=True`, intersect every pair, and divide area by one million. Check witness containment in both originals. Separately run native-coordinate coverage validation on each pair. Keep the four measured territorial conflicts under review on refresh.

```python
import hashlib
import subprocess
from pathlib import Path

import shapely
import convert_boundaries as cb
from tracking_accuracy import certify_tracking, decode_twkb


def encode(code, raw, role):
    original = shapely.from_wkb(raw)
    normalized = cb.canonical(original)
    writer = Path(cb.__file__).with_name("tiny_wkb.rb")
    data = subprocess.check_output(
        [
            "ruby",
            "-rjson",
            "-r",
            str(writer),
            "-e",
            "STDOUT.binmode.write(TinyWKB.encode(JSON.parse(STDIN.read)))",
        ],
        input=shapely.to_geojson(normalized).encode(),
    )
    decoded = decode_twkb(data)
    assert decoded.is_valid and decoded.equals(normalized)
    assert cb.counts(decoded) == cb.counts(original)
    if role == "tracking":
        assert decoded.equals(original)
        hashes = {code: {"wkb": hashlib.sha256(raw).hexdigest()}}
        cert = certify_tracking({code: original}, {code: normalized}, hashes, {})[code]
        assert cert["sha256"] == hashlib.sha256(data).hexdigest()
        assert cert["upperBoundMetres"] == 0
    return data, decoded
```

The inventory contains measurements and source identifiers. Geometry is © OpenStreetMap contributors via Overture Maps Foundation, [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The experiment publishes no boundary database.
