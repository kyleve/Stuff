# 02 — Ship country tracking and retire the EU outline

- Status: blocked on device and distribution verification. The implementation is in [PR #655](https://github.com/kyleve/Stuff/pull/655).
- Depends on: [01 — Boundary evidence](01-boundary-evidence.md), with a viable Overture release and App Store distribution path
- [Overview](README.md) · [Coverage](README.md#coverage) · [Requirements](README.md#requirements) · [Limits](README.md#limits)

## Summary

A single EU outline cannot tell travelers which supported countries they visited.

1. **Track twelve European countries individually offline and preserve their days through backup and restore.**
2. **Retire the EU choice without migrating old entries.** The owner confirmed there was no EU history to recover.
3. **Check signed devices and public access to the boundary data before release.** Both checks remain open.

## What a traveler can do offline

A person can pick France and the UK, travel offline, correct a day and reopen the same history after restoring a backup. They can still find Ontario under Canada. A visit to an excluded neighbor stays outside the supported set. All three stories and X-01–03 apply.

## Execution decisions

[01 passed](evidence/README.md). On December 4 the owner approved keeping the four territorial overlaps and all Spanish possessions in the pinned source. Retain every tracking vertex, prove exact round trips and pin reviewed inputs so changed boundaries, including new gaps, fail closed. Check known overlaps and interior, border, water, island and exclusion probes on refresh. Production follows stable manifest order. Exercise both caller orders and single-country tracking. Preserve North American release validation and use a separate versioned European input set to avoid re-downloading unchanged North American data.

Use stable lowercase country codes, a Europe browse group and direct country rows. Keep the existing postal search priority. Keep the public European database separable, with its own notice and a recipient-accessible release copy. Hold App Store distribution until its actual links, credits and terms are verified.

## Original implementation order

See the [execution log](#execution-log) for the revised commit order and actual checks.

Keep each independently testable step in its own commit. Use fixtures until the activation step so intermediate builds cannot write an ID before every reader is ready. Details of extraction and release layout depend on 01.

### Retire the EU first (US-02, R-04)

Remove the EU identifier, sketch, generator inputs and defaults. Keep California and New York as the default pair. Leave saved choices and raw coordinates to the normal store and backup paths. The only installation has no EU history. There is no migration, special rejection or Spotlight cleanup for that ID.

The generator can drop the sketch without any Overture input. Keep retirement independently testable even if both changes ship in one build. Check account and archive compatibility at retirement as well as activation. If a gate must advance here, use the next available version and reassess it before enabling new writes.

### Reproduce the release (US-03, R-01)

Extend [RegionKit tooling](../../Where/RegionKit/Tools) at the existing refresh, replay, validation and journaled adoption boundaries. Map approved source components to explicit stable app IDs (for example `fr` and `gb`). Keep IDs independent of names and publisher keys. Use a resource group for European files independent of ancestry. The current group lookup assumes a North American parent. Preserve existing IDs, relative order and paired North American products.

Use the [Overture role filters](README.md#why-overture) from 01. Test coastal shapes separately and a dual-purpose inland shape in both roles. Fail refresh on a missing role. Pin exact releases, query, raw hashes, coordinate transforms, exceptions and normalized inputs. Update the lock version, membership checks, certificates and bundle report together. Document replay of the old lock with its original checkout. Require matching shared edges, holes and islands, both roles per ID, deterministic offline rebuild and the 25 m tracking certificate for **every** new ID. Reject missing coverage or unreviewed source drift before adoption. Interrupted adoption must resume from verified journal inputs. Keep the last good release on validation failure.

Implement the distribution path established in 01. Tie any required external data offer to the shipped release and verify access before public distribution. Recheck terms on refresh.

Extend [source credits](../../Where/RegionKit/Sources/RegionDataSource.swift) and Settings → About with accurate license, date, fidelity and required redistribution material. Avoid calling a compiled community source authoritative by default. Update module documentation, the country rule in [RegionKit instructions](../../Where/RegionKit/AGENTS.md) and relevant tooling guidance. Follow the attribution and instruction checks when applicable.

### Allow countries as ordinary choices (US-01, R-02–03)

Change generator, release validator and Swift decoder together. Validate eligibility and paired geometry independently of jurisdiction kind. Test both legal country shapes and reject mismatches. Preserve ancestry, canonical order, one winner and boundary confidence. Leave North American locale-specific subdivision lists intact. Audit consumers that use those lists as the entire catalog.

Replace the parent allowlist in [PrimaryRegionDraft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) with eligible catalog choices. In [RegionPickerModel](../../Where/WhereUI/Sources/Regions/RegionPickerModel.swift) and its rows, show countries directly with localized names, browse and search. Keep selected and used-this-year shortcuts, accessible labels and existing postal priority. Check UK search aliases and collisions such as DE (Delaware). Avoid inventing two-letter subdivision labels for countries.

Follow the same IDs through manual days, relabeling, planned stays, Home, region styling, card outlines, widgets and [intent queries](../../Where/WhereIntents/Sources/RegionEntity.swift). Update strings, examples, demo data and snapshots that assume only North America. Reuse current attribution, effective history and live arrival rules. Verify that saving or syncing a choice refreshes dependent displays through normal store changes.

### Protect readers and switch the catalog (US-02, R-04)

Before enabling writes, append the next [account version](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and localized reason (currently 5 → 6). Exercise older reader lockout, receipt validation and widget refresh with the existing publication rules. Check recording-off and parallel-install behavior explicitly. Never lower a published floor. Resolve any unsafe writer window before shipping.

Advance [archive format](../../Where/WhereCore/Sources/Backup/BackupArchive.swift) (currently 11 → 12) even for manual-only data. Older readers can lose unfamiliar values. Update the [external upgrader](../../Where/Tools/upgrade-backup.rb), fixtures and documentation. Preserve unrelated records and legacy upgrade paths. Test the real export, external upgrade and strict BackupService import paths, including corrections, authors, tombstones, Home and stays.

Enable the 12 new countries only after their readers and compatibility checks pass. If candidate checks fail, withhold activation. After incompatible data has shipped, fix forward and retain readers for every written country ID.

## Evidence required for release

| Area | What should demonstrate success |
| --- | --- |
| R-01 | Every country has an interior probe, correct component inventory, credits for both roles, replay hashes and displacement bounds. Check border pairs, San Marino (always excluded), coastal water, islands and the Irish land border. Test Vatican City against the [coverage rule](README.md#coverage) for the pinned release and revisit the expectation on refresh. Compare tracking against display taps and artwork. |
| R-01 distribution | Inspect notices in the release build and accompanying materials. Follow any required data offer as a recipient without repository access. Verify the license, release identity and hashes, including continued access for earlier releases where required. Hold distribution on failure. |
| R-02 | With France and Belgium selected, a same-day round trip gives one day each. One fix near the border cannot credit both. Check confidence on each side. Deselect Belgium, reopen, inspect Elsewhere and reselect. Preserve raw data, manual Other, correction resets and authoritative days. Only qualified live arrivals trigger welcomes. |
| R-03 | Onboard, browse, search, reach five picks, change a pick, relaunch and exercise manual, planning and correction flows. Compare report, widget and intent results. Review matched screenshots, small and large text, light and dark, island framing and VoiceOver. Exercise actual Shortcut and Spotlight behavior on device. |
| R-04 | Expect 77 eligible regions (52 US, 13 Canadian, 12 European), two grouping parents and separate Other. Test empty, mixed and merged selections. No EU choice, default or polygon. Verify old-reader rejection and lossless supported merge and replace round trips. |
| Cost | Compare the same device, build configuration and cold runs against main. Record shipped bytes by role, peak memory, default and five-country tracker loads, full Elsewhere and welcome load, map and first card. Check existing span budgets, investigate regressions and verify the single bundled copy in app packaging. |

Start from the [RegionKit checks](../../Where/RegionKit/README.md#testing) at repository root, including both Ruby suites, Python discovery and generator `--check`. Add drift and interrupted adoption cases. Use [running-tests](../../.agents/skills/running-tests/SKILL.md) for `./test` coverage of RegionKit, Core, UI, intents, packaging, backup upgrade and affected snapshots. Inspect actual selections and record device-only gaps. Recheck formatting, catalogs and updated instructions. Record measurements separately from estimates.

## Decisions and resume point

December 4. The user authorized execution in [PR #655](https://github.com/kyleve/Stuff/pull/655). The plan passed readiness review after incorporating Q-08 and Q-09. The execution log below supersedes the original sequence.

From the repository root run `ruby Tools/Tests/generate_regions_test.rb`, `ruby Tools/Tests/region_release_test.rb`, `ruby Where/RegionKit/Tools/generate-regions.rb --check`, GIS discovery from 01, `./test RegionKitTests WhereCoreTests WhereUITests WhereIntentsTests WhereTests` and affected image suites via `./test --snapshots` with suite selection. Check `./swiftformat --lint`, `./xcstrings --lint`, `./sync-agents --check` and whitespace. Repeat release generation offline after interruption, compare hashes, and restore the previous complete input set if validation fails before publication. Keep older published IDs readable. Report device-only gaps separately.

### Execution log

December 4. Land the separable European database first. Combine retirement and activation in one app revision so Paris fixtures and snapshots transition once, with both reader gates in place. Test retirement separately through stale IDs, explicit history rejection and unselected Paris. Keep the 65 existing choices in order. The European format has its own v1 lock and immutable Git revision. The installer journals all generated resources together. This avoids changing the North American v4 replay format.

All 21 files and normalized GeoJSON reproduced byte for byte from a second anonymous fetch. All 12 territorial certificates measured zero displacement. The 16 GIS tests passed. The baseline simulator run on the plan-only checkout took 3.33 ms for defaults, 35.08 ms for all 66, 1.89 ms for New York outlines and 573.24 ms for the display map. Next integrate the pinned release and verify readers.

The [public release](https://github.com/kyleve/Stuff/tree/73a4d1b4b2d0b9c1c8a562cbbe8fd27c5b58aa1b/Where/RegionKit/Tools/source/europe) is pinned to the groundwork commit. A signed-out HTTPS check opened the release page and compared all 24 files byte for byte, including the notice. A second independent review verified the tracking shapes, probes and overlaps. The final offline replay passed the additional [adjacency checks](../../Where/RegionKit/Tools/EUROPE.md#seam-checks-for-november-2026) and matched the published files. GIS discovery now passes 17 tests. Keep the verified public revision available and establish retention and mirroring before store distribution.

The catalog switch keeps the 65 existing IDs in order, retires the sketch, adds 12 explicit countries and keeps the two grouping parents. Both account v6 and backup v12 protect new writes. The existing publication gate requires an eligible recording installation for an older cloud floor. With recording off, a viewer waits for publication. A previously verified offline reader can use its last receipt until it observes a newer floor. Update every installation before writing country history. No installed version can retrospectively invalidate another device’s offline receipt.

The initial implementation added notices beside artwork and special handling for stale EU identifiers. The December 5 review below supersedes those choices.

The first Portugal snapshot showed why a single frame was awkward. Fitting the Azores left mainland Portugal tiny at the right edge, where the standard watermark could clip it. The standard width now leaves room at that edge. For Q-10, checked every land component against 11° W in the pinned source. No component crosses that meridian. Portugal keeps 14 nearby components and Spain keeps 63, including the Balearics, Ceuta and Melilla. The other 25 Portuguese and 11 Spanish components return when a card shows a fix west of the meridian. The card swaps the entire watermark and its projected fixes together. Stamps and other decoration stay close. Recheck this separation on refresh. Maps, tracking, IDs and day totals remain independent of framing.

### Simulator cost

One isolated Debug run per workload on iPhone 17, iOS 27.2, Apple M5 Pro. The baseline used the plan-only revision with main’s code. Each full run loads defaults first, so the subsequent all-region load reuses those two entries. Timings are observations, not thresholds.

| Workload | Before | With countries |
| --- | ---: | ---: |
| Default tracking | 3.33 ms | 2.50 ms |
| All tracking, including Elsewhere and welcome data | 35.08 ms | 146.62 ms |
| First New York display outlines | 1.89 ms | 1.84 ms |
| All display geometry | 573.24 ms | 646.36 ms |

The five-country run (France, UK, Germany, Spain, Italy) took 68.00 ms including catalog lookup. Peak process RSS was 243 MiB for that run and 354 MiB for the full run. These values include the test host. Baseline RSS, signed archive compression and physical-device first paint were not measured. The full tracker loads 2,913,328 more European tracking bytes before subtracting the sketch. Keeping every vertex increases full-load work but preserves all seams. The observed loads fit the 1 s tracking and 2 s display budgets.

| TWKB bytes | Tracking | Display | Unique |
| --- | ---: | ---: | ---: |
| Europe | 2,913,328 | 2,835,258 | 4,965,442 |
| All regions | 3,978,933 | 17,726,964 | 20,922,753 |

Three dual-purpose files explain the difference between role totals and installed bytes. No normalized GeoJSON or publisher cache ships with the app.

### Verification handoff

December 4. [Implementation at `64dc377ff8`](https://github.com/kyleve/Stuff/commit/64dc377ff8a958af2237dd43609d8a806bf0dce6) on [PR #655](https://github.com/kyleve/Stuff/pull/655) includes Q-10. Reviewed against `2c50209b3`. The independent pass covered the source, catalog switch and readers. The follow-up checked the fixes, cache consumers and final captures. [STU-363](https://linear.app/kve/issue/STU-363) stays open for review and acceptance.

- **R-01**. The two Ruby generator and release suites passed 17 tests, including interrupted adoption. The offline generator check matched the bundle. Python discovery passed 17 GIS tests. Replayed all eight sample hashes and checked the public offer above.
- **R-02–04**. On the simulator above, `./test --skip-architecture --skip-host-tests --no-generate RegionKitTests WhereCoreTests WhereUITests WhereIntentsTests WhereTests` passed 1,918 tests. These include attribution, selection, account compatibility, packaging, stale intents, restore and island framing. The Ruby archive suite passed 38 tests. The backup skill upgraded a synthetic v11 archive and verified it through the Swift v12 reader, retaining Ontario and an authored manual day while dropping the retired selection.
- **R-03**. Reviewed 141 changed image references including light, dark and large text. Recording runs reported the expected reference changes. The final `./test --skip-architecture --skip-host-tests --no-build WhereUISnapshotTests --record never` passed all 80 tests. The Portugal pair shows Lisbon alone and Lisbon with São Miguel. Elsewhere exercises a visit to the islands without selecting Portugal.
- **Repository checks**. Architecture, catalogs, guidance, attribution, tracked Swift formatting and whitespace passed. Unfiltered SwiftFormat also examined ignored Tuist output and flagged seven generated files. Those files stay outside the change.

**Integration with main.** Main moved appearance and widget rendering into separate modules after the initial review. Integrated `3e1a0f168` and kept the France fixture in the new widget module. Rechecked the moved appearance defaults, ranking, intent and preview consumers. After `./ide --no-open`, `./test --no-generate RegionKitTests WhereCoreTests WherePresentationTests WhereWidgetUITests WhereUITests WhereIntentsTests WhereTests` passed 1,919 simulator tests plus architecture and host checks. Rebuilt and repeated all 80 Where UI snapshot tests with recording disabled. All passed against the same references.

### December 5 review

The owner confirmed there is no EU history to recover. Removed the special cases in the store, backups, external upgrader, Spotlight and Shortcuts. Account v6 and archive v12 still protect new country IDs. Following [Apple’s query contract](https://developer.apple.com/documentation/appintents/entityquery), Shortcuts lookups omit unknown IDs and return available matches. If an unavailable entity reaches execution, the intent rejects it instead of substituting Other. Search aliases now come from [catalog data](../../Where/RegionKit/Tools/aliases.json) and work for subdivisions too.

Keep source, terms and downloads in About. The interactive boundary viewer links directly to the release because it can run standalone. Cards, backgrounds and picker icons have no inline notice. The [OSMF guidelines](https://osmfoundation.org/wiki/Licence/Attribution_Guidelines#Static_images) discuss small icons and thumbnails. Larger decorative outlines are less clear. Reassess their notice placement under [ODbL section 4.3](https://opendatacommons.org/licenses/odbl/1-0/) in the signed build before public distribution.

The revised parent passed 1,917 simulator tests, the host checks and offline regeneration. Reviewed all 51 updated images from the full recording run and replayed the seven affected suites with recording disabled. The large-text Locations capture is 661 pixels shorter. Independent review caught an overbroad failure on mixed Shortcut queries. The original mixed-query test passes again. Generator tests also cover invalid aliases and unknown IDs.

**Blocker and next action.** Release acceptance needs an authorized signed build on a physical device and a distribution decision. On the test installation, upgrade from existing selections, check the picker and reports after relaunch, exercise corrections, welcomes, VoiceOver, widgets, Spotlight and saved Shortcuts. Verify sync and old-reader behavior with a second installation before writing real country records. Compare cold first paint and peak memory against main on the same device. Check the signed archive contains one bundled copy and inspect the credits in that build. Before distribution, confirm terms and durable access to each published database, including a mirror. Record the results here and resolve any failures before marking 02 complete. No App Store build was submitted.
