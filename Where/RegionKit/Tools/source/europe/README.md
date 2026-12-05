# Where European boundaries · 2026-11-18.0

© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), via [Overture Maps Foundation Divisions](https://docs.overturemaps.org/blog/2026/11/18/release-notes/). The European boundary database, including these adaptations, is available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/). You may download, reuse and redistribute it subject to that license. The repository software license does not replace these terms.

Download [portable GeoJSON](countries.geojson.gz) or the individual Tiny Well-Known Binary files here. [The lock](sources.lock.json) maps stable IDs and English labels to files, SHA-256 digests, area IDs and tracking certificates. Both formats contain the same polygons in longitude, latitude order. TWKB precision is seven decimal places. No app or user history is required.

The same ODbL terms cover the European records in the [downloadable artwork archive](../../../Sources/Resources/region-artwork.bin). These smaller outlines come from the display polygons above. The [format and regeneration instructions](../../../README.md#precomputed-artwork) describe how to read or reproduce them and identify the separate North American sources and terms.

We selected 12 whole country divisions, including Spanish possessions, from the November release. Territorial areas count visits. Land areas draw outlines. A file marked `both` serves both purposes. We normalized ring order and winding, rounded coordinates for encoding and retained components, holes and overlapping claims. The territorial shapes match the publisher exactly. The measurements cover conversion error alone. Community boundaries can differ from legal boundaries.

[Input inventory and probes](../../europe.json) · [Conversion](../../europe.py) · [Reproduction](../../EUROPE.md)
