# Reproducing the European database

[Download and license](source/europe/README.md). This release is independent of North American lock v4. Replay older locks from their original checkout, including the converter and encoder there. Ordinary app builds and offline regeneration need neither network nor GIS tools.

Use the Python 3.12 environment in the RegionKit README. For optional acquisition only, install PyArrow (tested with 26.0.1) in a disposable environment. From this directory, choose unused output directories and run

```sh
python europe.py --fetch --cache "$HOME/.cache/regionkit-boundaries/europe" --output /tmp/first
python europe.py --cache "$HOME/.cache/regionkit-boundaries/europe" --output /tmp/replay
diff -qr /tmp/first /tmp/replay
diff -qr -x README.md source/europe /tmp/replay
```

Archive the hash-addressed WKB cache. Publisher retention is finite. The checked-in normalized GeoJSON and encoded files remain usable independently. Use the same Python and zlib for byte-identical gzip.

For a new vintage, first inventory **all** rows in the public S3 bucket `overturemaps-us-west-2` under `release/<release>/theme=divisions`. Filter division and division_area on subtype country and the uppercase codes in [europe.json](europe.json). Join on division_id, verify one parent without perspective overrides and review geometry sources, terms, components, seams and exclusions against the [initial survey](../../../Plans/2026-12-04-europe/evidence/README.md). Pin IDs, objects, row groups, role flags and raw geometry hashes only after review. Fetch reads these exact rows. Never automatically accept new hashes. Check both sides of shared edges, all overlaps, islands and enclave probes again. Review any change to the Vatican or Spanish coverage.

Build into a new directory. Publish the complete verified directory with an updated notice in its own Git revision. Pin the lock hash in the generator, regenerate with the normal journaled command, update the app credit to that immutable Git revision and verify signed-out downloads. Keep previous revisions reachable. Preserve a public mirror and verify store terms, notices on produced works and unrestricted access before distribution. Never upload personal history.
