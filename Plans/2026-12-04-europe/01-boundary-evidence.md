# 01 — Validate Overture boundaries for App Store distribution

- Status: complete
- Depends on: None
- [Overview and decisions](README.md) · [Next plan](02-country-support.md)

## Summary

Where needs European boundaries that can count offshore visits, draw recognizable coasts and support App Store distribution.

1. **Confirm that the sampled Overture release warrants a full trial.** The team inventoried twelve countries and replayed conversions for four.
2. **Leave app data unchanged.** The full release and distribution checks belong to phase 02.

## Why the same country needs two boundaries

A ferry off the French coast can count toward France even though the card draws the shoreline. Before changing any saved ID, establish whether one Overture release can support both uses across the [coverage list](README.md#coverage).

This experiment addresses US-01, US-03 and R-01. It supplies evidence for R-02. All [exclusions](README.md#limits) apply. Keep production data, defaults, dependencies and compatibility versions unchanged.

## Method and bounds

Use one pinned Overture release. Inventory all 12 countries, convert the four sample countries for both roles, then replay that sample from cached inputs. Leave other releases, additional conversions and fallback providers outside this experiment.

Finish when the checks yield a verdict. If a blocker prevents a check, finish the independent checks and record the evidence, missing result and smallest next test. A documented rejection or inconclusive result can complete the experiment. Only a pass allows refinement of plan 02 for adoption. Full release checks still cover all 12 countries. Record unresolved cases under [Q-04](README.md#q-04).

1. From the repository root read the [RegionKit contract](../../Where/RegionKit/AGENTS.md), [release instructions](../../Where/RegionKit/README.md) and [previous accuracy work](../2026-11-22-north-american-regions/07-tracking-accuracy.md). Use the pinned Python environment there. Put downloads, queries and temporary conversion code in a fresh scratch directory outside the checkout. Use the publisher’s [download guide](https://docs.overturemaps.org/getting-data/) to extract `division` and `division_area` records by ID, including disconnected components. Record release, schema, query, tool versions, source URLs and hashes. Never query a moving latest release for replay.
2. Check the pinned [division area schema](https://docs.overturemaps.org/schema/reference/divisions/division_area/). Join country areas to their divisions by `division_id`. Apply the [two role filters](README.md#why-overture) independently. If both flags are true, use the same feature for both roles. For all 12 countries record IDs, perspective, components, vintage and exceptions. Verify actual land and water coverage. Flag a missing role, conflicting matches or unreviewed seams. Document how to resolve disputed areas and include or exclude each island group.
3. Evaluate the [App Store distribution path](#app-store-distribution) below. Record any uncertainty under Q-04.
4. Sample Italy around Rome and Vatican City, France around excluded Monaco, both sides of the France–Switzerland border, and Portugal including the Azores. Include offshore, island and excluded points. Record independent WGS84 probes, expected owners and provenance before comparing. For Vatican City, record whether the release represents it separately and apply the [coverage rule](README.md#coverage) before testing the decoded result. Missing a separate Vatican feature alone is acceptable. For each role inspect original geometry, holes, shared edges, overlaps and winding. Check land for drawing and taps, assigned water for tracking. Test the relevant ownership exceptions against the inventory even outside the conversion sample.
5. Exercise [conversion](../../Where/RegionKit/Tools/convert_boundaries.py), [accuracy verification](../../Where/RegionKit/Tools/tracking_accuracy.py) and the [binary writer](../../Where/RegionKit/Tools/tiny_wkb.rb) on temporary inputs. In a scratch driver, pass the four countries together to `convert_subdivisions` once per role with stable IDs, source hashes, metric projections and probes. Its tracking path calls `certify_tracking`, which encodes and decodes the actual bytes. Also encode and decode the display sample for the tap probes. Document adaptations needed for projections, shared edges and distant island components. Compare probes on original and decoded geometry. Require the existing bidirectional 25 m certificate per sampled tracking shape against original coordinates, including rounding and repairs. Point samples alone cannot establish the bound. Distinguish bad input from conversion error.
6. Repeat the sample from cached inputs and compare hashes. Report compressed bytes, vertices, elapsed conversion time and peak memory by role, with machine and method. Separate sample measurements from estimates. Full app cost remains a [release check](02-country-support.md).

### App Store distribution

Read the pinned release notices, [Overture attribution guidance](https://docs.overturemaps.org/attribution/) and [ODbL sections 4.2–4.7](https://opendatacommons.org/licenses/odbl/1-0/). Compare them with the applicable App Store distribution terms. Record dated sources and the reasoning for each decision.

- Distinguish the extracted European database, normalized and encoded files, other publishers’ data and rendered artwork. Identify which notices, modification credits, license terms and share-alike duties apply to each. Include repository distribution as well as the app, widgets and exported material.
- Assess access to derivative databases under §4.6 separately from restrictions on recipients under §4.7. If store terms or technical controls restrict reuse, evaluate parallel distribution. One candidate is a free unrestricted download of the corresponding European database, identified by release and hash. Specify its format, hosting, notice location and how users of older releases retain access.
- Record a concrete distribution proposal and any need for legal review. Leave rights unresolved if the evidence is insufficient. This experiment does not publish data or submit an app.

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

- R-01. Attach a compact, reproducible inventory and a pass, fail or unknown verdict for coverage, rights, topology, displacement and replay. Include coordinates, source and decoded answers, measured bounds, hashes and costs, or the exact failure and unattempted checks. A pass requires a documented App Store distribution path. On failure identify the blocker, owner and next test before considering a [fallback](README.md#if-overture-fails). No pass based solely on metadata.
- R-02. Record which probes must become regression fixtures. Use San Marino to test a required exclusion within Italy regardless of the Vatican result. If results disagree, explain the water, perspective, source or conversion difference. Do not silently reduce coverage or accuracy.
- Verify the tracked diff with `git status --short` and `git diff --check`. Retain the method, decision and permitted evidence here. Keep large or restricted inputs outside Git. On interruption reuse only hash-verified inputs in a fresh output directory. Retain the permitted replay inputs in the external cache. Remove disposable scratch products after recording results. There is no production adoption to undo.

## Execution record and outcome

**Pass for rollout refinement on December 4, 2026.** [Results and distribution assessment](evidence/README.md) · [reproduction](evidence/replay.md) · [inventory and hashes](evidence/november.json) · [PR #655](https://github.com/kyleve/Stuff/pull/655).

At `eb5a2acdf` the converter discovery command above passed 14 tests. The planned joint conversion failed on real publisher overlaps. Individual simplification broke other borders. The revised four-country trial retained all vertices, certified zero tracking displacement and replayed identically. Use the linked reproduction steps for the actual driver. The inventory retains the original Spanish expectations to expose the scope change.

The owner approved the full Spanish source and keeping reviewed overlaps with existing first-match priority. The public distribution proposal is feasible subject to release verification. Review checked source identities, both role filters, certificates, replay and the limits of the license assessment. No app resources changed in this experiment.

Complete. Continue authorized work in [02](02-country-support.md). Verify the full release and actual distribution materials there.
