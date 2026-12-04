# 01 — Can one release supply reliable European boundaries?

- Status: ready
- Depends on: None
- [Overview and decisions](README.md) · [Next plan](02-country-support.md)

Someone standing inside Vatican City should get a different result from someone across the street in Rome. A ferry can be in assigned water even though the card should draw the coast. Before changing any saved ID, establish whether one reproducible source can support those distinctions across the [coverage list](README.md#coverage).

This experiment addresses US-01 and R-01. It supplies evidence for R-02. All [exclusions](README.md#limits) apply. Keep production data, defaults, dependencies and compatibility versions unchanged.

## Method and bounds

Spend at most two engineering days on one pinned Overture divisions release. Inventory the whole list, then convert only the sample below. If access, redistribution, coverage or conversion fails, identify the smallest missing piece and the next candidate. A documented rejection or an inconclusive result at the time limit can complete this investigation. Only a supported candidate can advance to adoption. Record unresolved cases under [Q-04](README.md#q-04).

1. From the repository root read the [RegionKit contract](../../Where/RegionKit/AGENTS.md), [release instructions](../../Where/RegionKit/README.md) and [previous accuracy work](../2026-11-22-north-american-regions/07-tracking-accuracy.md). Use the pinned Python environment there. Put downloads, queries and temporary conversion code in a fresh scratch directory outside the checkout. Use the publisher’s [download guide](https://docs.overturemaps.org/getting-data/) to extract `division` and `division_area` records by ID, including disconnected components. Record release, schema, query, tool versions, source URLs and hashes. Never query a moving latest release for replay.
2. Inspect the [division area schema](https://docs.overturemaps.org/schema/reference/divisions/division_area/) and parent divisions. For each requested country tabulate publisher IDs, perspective, components, land and maritime availability, date and exceptions. Join by identity and check actual coverage. A maritime shape can already include land. Check for inland countries with only a land shape. Record how to reproduce exactly one owner for each disputed area. Reject unreviewed gaps or overlaps. Match islands explicitly, including excluded possessions.
3. Trace [source notices](https://docs.overturemaps.org/attribution/), modification credit, distribution of derived data, access to corresponding data and app distribution conditions. Document how to meet them for source control, downloads and the shipped bundle. Escalate uncertain obligations for review before adoption. If unsuitable, use the overview's alternatives to name a next test. No implicit permission follows from a download.
4. Sample Italy around the excluded Vatican, France around excluded Monaco, both sides of the France–Switzerland border, and Portugal including the Azores. Include offshore, island and excluded points. Record independent WGS84 probes, expected owners and provenance before comparing. For each role inspect original geometry, holes, shared edges, overlaps and winding. Check land for drawing and taps, assigned water for tracking. Test the relevant ownership exceptions against the inventory even outside the conversion sample.
5. Exercise [conversion](../../Where/RegionKit/Tools/convert_boundaries.py), [accuracy verification](../../Where/RegionKit/Tools/tracking_accuracy.py) and the [binary writer](../../Where/RegionKit/Tools/tiny_wkb.rb) on temporary inputs. In a scratch driver, pass the four countries together to `convert_subdivisions` once per role with stable IDs, source hashes, metric projections and probes. Its tracking path calls `certify_tracking`, which encodes and decodes the actual bytes. Also encode and decode the display sample for the tap probes. Document adaptations needed for projections, shared edges and distant island components. Compare probes on original and decoded geometry. Require the existing bidirectional 25 m certificate per sampled tracking shape against original coordinates, including rounding and repairs. Point samples alone cannot establish the bound. Distinguish bad input from conversion error.
6. Repeat the sample from cached inputs and compare hashes. Report compressed bytes, vertices, elapsed conversion time and peak memory by role, with machine and method. Separate sample measurements from estimates. Full app cost remains a [release check](02-country-support.md).

### Reproduction checks

Run from the repository root with `REGIONKIT_PYTHON` set per the release instructions. First establish that the existing converter tests pass. Keep extraction separate from conversion so the second run needs no network. Give the scratch driver the arguments below and retain its source or a fully reproducible equivalent with the results. Set `work` to the scratch directory. Keep timings outside the two output directories.

```sh
tool=Where/RegionKit/Tools
"$REGIONKIT_PYTHON" -B -m unittest discover -s "$tool" -p 'test_*.py'
PYTHONPATH="$tool" "$REGIONKIT_PYTHON" -B "$work/sample.py" "$work/inputs" "$work/first"
PYTHONPATH="$tool" "$REGIONKIT_PYTHON" -B "$work/sample.py" "$work/inputs" "$work/replay"
diff -qr "$work/first" "$work/replay"
```

The driver is an experiment deliverable. Write deterministic encoded geometries, probe results, certificates and hashes into each output. A successful replay has no differences. These commands exercise a sample only. Keep the production refresh and adoption commands untouched.

## Acceptance and recovery

- R-01. Attach a compact, reproducible inventory and a pass, fail or unknown verdict for coverage, rights, topology, displacement and replay. Include coordinates, source and decoded answers, measured bounds, hashes and costs, or the exact failure and unattempted checks. Name the recommended source and remaining work, or the blocker, owner and next test. No pass based solely on metadata.
- R-02. Record which probes must become regression fixtures. If results disagree, explain the water, perspective, source or conversion difference. Do not silently reduce coverage or accuracy.
- Verify the tracked diff with `git status --short` and `git diff --check`. Retain the method, decision and permitted evidence here. Keep large or restricted inputs outside Git. On interruption reuse only hash-verified inputs in a fresh output directory. Retain the permitted replay inputs in the external cache. Remove disposable scratch products after recording results. There is no production adoption to undo.

## Decisions, progress and resume point

The December 4 source comparison favors testing Overture first because it distinguishes land and maritime coverage. The owner approved the 12-country scope. The source is provisional pending measurement. No experiment has run.

- [ ] Inventory and check distribution terms.
- [ ] Convert, replay and evaluate the sample within the time limit.
- [ ] Record evidence and disposition, review and publish. Revisit Q-04 and refine plan 02 only if supported.

Resume after an execution request by checking the roster and selecting a pinned release. Record results, limitations and the review link here.
