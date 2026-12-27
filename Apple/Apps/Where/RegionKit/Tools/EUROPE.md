# Reproducing the European database

[Download and license](source/europe/README.md). This release is independent of North American lock v4. Replay older locks from their original checkout, including the converter and encoder there. Ordinary app builds and offline regeneration need neither network nor GIS tools.

Use the [Python 3.12 environment](../README.md#updating-north-america).
Install PyArrow in that disposable environment only for `europe fetch` (tested
with 26.0.1). From RegionKit, use `python3` from the environment on `PATH`.
The cache defaults to `~/.cache/regionkit-boundaries/europe`. An override
`--cache DIR` names that directory directly. Neither command installs files.

```sh
work="$(mktemp -d)"
PATH="$venv/bin:$PATH" ./regions europe fetch --output "$work/first"
PATH="$venv/bin:$PATH" ./regions europe replay --output "$work/replay"
diff -qr "$work/first" "$work/replay"
diff -qr -x README.md Tools/source/europe "$work/replay"
```

Archive the hash-addressed WKB cache. Publisher retention is finite. The checked-in normalized GeoJSON and encoded files remain usable independently. Use the same Python and zlib for byte-identical gzip.

For a new vintage, first inventory **all** rows in the public S3 bucket `overturemaps-us-west-2` under `release/<release>/theme=divisions`. Filter division and division_area on subtype country and the uppercase codes in [europe.json](europe.json). Join on division_id, verify one parent without perspective overrides and review geometry sources, terms, components, seams and exclusions against the [initial survey](../../../../../Plans/2026-12-04-europe/evidence/README.md). Pin IDs, objects, row groups, role flags and raw geometry hashes only after review. Fetch reads these exact rows. Never automatically accept new hashes. Check both sides of shared edges, all overlaps, islands and enclave probes again. Review any change to the Vatican or Spanish coverage.

Build into a new directory. Adopt the verified inputs and updated notice, pin the reviewed lock hash in [europe.sha256](europe.sha256) and check the release date and country order in [the builder](bundle/_sources.py) and [release format](release_format.py). Run `./regions generate` to rebuild the boundaries and [artwork](../README.md#precomputed-artwork) together. Verify them with `./regions check`. Publish the complete set in one Git revision, update the app credit to that immutable revision and verify signed-out downloads of both the source release and the artwork. Keep previous revisions reachable. Preserve a public mirror and verify store terms, notices on produced works and unrestricted access before distribution. Never upload personal history.

### Seam checks for November 2026

After encoding, the territorial set has 19 touching or overlapping pairs. France and Britain meet only at sea. The four reviewed territorial overlaps are Germany–Luxembourg, Germany–Netherlands, Spain–France and France–Italy. Every other adjacent territorial pair shares an edge. Each decoded territorial shape equals its pinned source, including all holes.

The display set has 18 adjacent pairs. Seven-decimal rounding resolves tiny source mismatches along Belgium–France, Spain–France and Spain–Portugal. The Belgian–Dutch land seam retains a tiny intersection (about one square metre after rounding). This affects display taps only. The three other display overlaps are Germany–Luxembourg, Germany–Netherlands and France–Italy. The adapter checks pair membership, expected overlap or shared edge, and coverage validity for ordinary seams. Exact hashes pin the exceptions. Never generalize them into a distance tolerance.
