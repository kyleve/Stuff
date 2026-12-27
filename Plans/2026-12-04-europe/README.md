# Track 12 European countries in Where

A traveler crosses from France into Belgium on Monday. With both countries selected, Monday counts once in each. Returning to France that evening adds no second French day. If Belgium was unselected, Elsewhere can still name the visit from GPS. Selecting Belgium later lets ordinary reports reconsider those coordinates.

Where offers the 12 countries as individual choices. [Overture Maps 2026-11-18.0](../../Where/RegionKit/Tools/source/europe/README.md) supplies territorial tracking and land artwork. The [execution log](02-country-support.md#execution-log) records verification and remaining distribution checks. Subdivisions remain separate work because they need a rule for country totals.

## Planning checkpoint

On December 4, 2026 the owner requested a plan and a comparison following [Canadian coverage](../2026-11-22-north-american-regions/README.md). The owner then selected Overture and clarified the App Store goal. The three review comments on PR #655 are incorporated below. See the [source evaluation](01-boundary-evidence.md) and [country rollout](02-country-support.md) for [STU-363](https://linear.app/kve/issue/STU-363). The owner authorized execution on PR #655 on December 4. Reviewed the checkout and feedback at `eb5a2acdf`. Plan 01 passed with the [November evidence](evidence/README.md). The country implementation is in [PR #655](https://github.com/kyleve/Stuff/pull/655). Plan 02 is blocked on physical device and release acceptance. Continue at its [verification handoff](02-country-support.md#verification-handoff).

The owner authorized [03 — Picker silhouettes](03-picker-outlines.md) as a separate stacked implementation on December 4. [PR #657](https://github.com/kyleve/Stuff/pull/657) delivers that step above #655. Plan 02 still owns device and distribution checks. See [STU-366](https://linear.app/kve/issue/STU-366).

On December 5 the owner approved [04 — Precompute artwork](04-precomputed-artwork.md) above #657. On December 8 the owner requested a single generator for per-region tracking and display files. [PR #664](https://github.com/kyleve/Stuff/pull/664) implements and verifies that layout for [STU-367](https://linear.app/kve/issue/STU-367). See plan 04 for the measurements and public download. Device and distribution acceptance remain in the [plan 02 handoff](02-country-support.md#verification-handoff).

## Coverage

These are the agreed choices. Codes below identify the rows in the research sample. App IDs should be stable even if a publisher changes its identifiers.

| Country | Code | First-level units in sample |
| --- | --- | ---: |
| Austria | AUT | 9 |
| Belgium | BEL | 3 |
| France | FRA | 13 |
| Germany | DEU | 16 |
| Ireland | IRL | 26 |
| Italy | ITA | 5 |
| Luxembourg | LUX | 12 |
| Netherlands | NLD | 12 |
| Portugal | PRT | 20 |
| Spain | ESP | 19 |
| Switzerland | CHE | 26 |
| United Kingdom | GBR | 4 |
| **12 countries** | | **165** |

The UK includes Northern Ireland. Include domestic European islands such as Corsica, Sicily and the Balearics, plus the Canaries, Madeira and Azores. Exclude the Caribbean Netherlands, overseas France, Crown Dependencies and Gibraltar. The owner approved the full Spanish source including Ceuta, Melilla and nearby possessions after the trial showed that Ceuta shares a territorial polygon with the mainland. Keep neighbors and enclaves such as Andorra, Monaco and San Marino outside coverage. Verify the actual components of each source feature. Filtering only by country code or a continental bounding box can give the wrong answer.

Vatican City has no picker entry. If Overture represents it separately, preserve the exclusion from Italy. If it has no separate region, follow Italy’s published geometry. A point inside that geometry may count toward Italy. Preserve any existing hole and avoid drawing a new border by hand.

## What subdivisions would cost

These counts come from the [geoBoundaries gb80 first-level metadata](https://www.geoboundaries.org/api/gb80/gbOpen/ALL/ADM1/), snapshot prefix `1c423398df24`. Filter `boundaryISO` to the table and sum `admUnitCount` across the 12 rows. This gives about **14 times as many units** to identify and check. The ratio describes catalog size. Polygon bytes and engineering time depend on coastline detail, shared edges, source quality and the experience chosen.

| Option | Same trip through Berlin and Bavaria on Monday | Incremental complexity and upkeep |
| --- | --- | --- |
| Countries first | Germany gets Monday in one primary slot. | Moderate. One new source pipeline if feasible, 12 names, border and island checks, country eligibility, picker integration and existing compatibility gates. National borders still need periodic refresh. |
| Optional detail within a country | Germany keeps Monday. A breakdown can show Berlin and Bavaria from coordinates. | Higher. Curate a useful level per country, maintain smaller boundaries and names, and handle visits known only to country. Lazy lookup could limit the memory cost. A single-country pilot could test demand. |
| Independently selectable subdivisions with country totals | A person can log Bavaria manually and still count Germany once, including a day also spent in Berlin. | Highest. Define overlapping choices, corrections, manual country-only days, Home, stays, confidence, welcomes and cross-surface totals. Count distinct days across children. Adding their totals double-counts Monday. Stable subdivision IDs also become a restore and sync commitment. |

Copying Canada literally would make Germany a grouping row and remove the desired German choice. Even a perfect geometry import would leave that problem. The sample calls the four UK constituent countries first-level units, lists 26 Swiss cantons, and has just five Italian units. A uniform import would need local review. Prefer a read-only pilot if a specific need emerges. [Subdivision exploration](https://linear.app/kve/issue/STU-364) stays outside this series.

## User stories

- **US-01**. As a traveler I can select, record, correct and revisit country days offline, including after a border crossing or a change of picks.
- **US-02**. As an existing user I keep unrelated history, preferences and North American choices when upgrading, syncing or restoring.
- **US-03**. As a maintainer I can reproduce and audit the boundaries and explain their limitations.

## Requirements

| ID | Outcome | Story | Plan |
| --- | --- | --- | --- |
| R-01 | Verify Overture coverage, App Store redistribution, replay, tracking accuracy and separate display behavior. Document source, vintage, rights, fidelity and exceptions for each role. | 01, 03 | [Evidence](01-boundary-evidence.md), [release](02-country-support.md) |
| R-02 | Offer all 12 as ordinary regions. Keep one automatic winner per fix, confidence against the same set, unique days, explicit overrides and read-only Elsewhere. | 01 | [Release](02-country-support.md) |
| R-03 | Support selection in onboarding and Settings, manual logging, correction, planning, intents, artwork, welcomes and reports. Keep five picks, search and existing US/Canada group behavior. | 01, 02 | [Release](02-country-support.md) |
| R-04 | Remove the EU ID, outline and default. Keep California and New York as the fallback, retain other saved picks and GPS, and protect new IDs across account, widget and backup readers. | 02 | [Release](02-country-support.md) |
| R-05 | Distinguish mapped choices by their silhouettes across region pickers. Preserve names, selection and saved appearance. | 01, 02 | [Pickers](03-picker-outlines.md) |
| R-06 | Avoid decoding full display geometry for decorative artwork. Preserve paths, visit positions and source credits. | 01, 03 | [Precompute artwork](04-precomputed-artwork.md) |

## Limits

- **X-01**. No subdivisions, continent totals, EU rollup, additional countries or changes to US/Canadian eligibility. No automatic enrollment or increase to the primary limit.
- **X-02**. No EU history migration, guessed replacement country or frozen GPS totals. The owner confirmed a single phone with no EU history. There is no special handling for a saved EU selection, history, shortcut or archive. The normal reader version checks still apply.
- **X-03**. Keep offline lookup. Avoid online reverse geocoding, new per-country Swift cases, handwritten outlines and weaker accuracy checks. Preserve raw samples and existing override precedence.

## What changes in the current design

The [catalog](../../Where/RegionKit/Sources/RegionCatalog.swift) now distinguishes grouping countries from trackable countries by eligibility and paired geometry. The US and Canada remain grouping parents. The [picker](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) lists every eligible entry and groups the 12 new choices under Europe. That heading has no persisted ID.

The first app revision removes the sketch and enables its replacements together. No intermediate build ships only the 65 North American choices. Unselected European GPS fixes still fall back to Other. Their saved coordinates remain available when someone selects a country.

[LocationHistoryReader](../../Where/WhereCore/Sources/Devices/LocationHistoryReader.swift) projects saved coordinates through current tracking, subject to removal and corrections. [ElsewhereResolver](../../Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) can lazily open the full catalog. Preserve the distinction. A manual Other stays Other. Reopening a report after changing picks can change automatic attribution. A historical lookup must never trigger an arrival.

## Why Overture

[Overture Divisions](https://docs.overturemaps.org/guides/divisions/) provides two views of a country in the same release. A ferry in territorial waters can count toward France while the card still draws the French coastline. Use the [division area flags](https://docs.overturemaps.org/schema/reference/divisions/division_area/) independently.

| Where use | Select | Check |
| --- | --- | --- |
| Artwork and map taps | `is_land = true` | Trace the coast and preserve included islands and excluded enclaves. |
| GPS attribution and boundary confidence | `is_territorial = true` | Check assigned waters, shared borders and the existing [25 m conversion limit](../../Where/RegionKit/README.md). This limit measures conversion error against the source. |

A single polygon can qualify for both roles. Keep one country ID and both role descriptors. Verify the actual extents for all 12 countries.

Overture publishes Divisions under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Plan 01 must establish a workable route for public distribution, including [source credits](https://docs.overturemaps.org/attribution/) and any obligation to offer the derived data separately. Plan 02 must verify the shipped notices and any required access to the matching release. Private use on the owner's phone leaves these questions open.

### If Overture fails

Revisit only the failing requirement. The first alternative to investigate is [EuroRegionalMap](https://www.mapsforeurope.org/datasets/euro-regional-map). National mapping agencies supply data for all 12 countries. Its [open license](https://www.mapsforeurope.org/licence) allows commercial reuse subject to conditions. Check those conditions, territorial waters and border detail at 1:250,000 before relying on it. No second import is planned.

[Eurostat GISCO](https://ec.europa.eu/eurostat/en/web/gisco/geodata/administrative-units) restricts commercial use under its standard download terms. National sources could address individual gaps but require separate license and border checks. The geoBoundaries figures above illustrate subdivision complexity only.

## Execution order and horizon

1. [Validate Overture for the App Store](01-boundary-evidence.md). Resolve the common feasibility risk without shipping IDs. The experiment is complete.
2. [Ship country support](02-country-support.md). Use the measured source and distribution path from 01. Keep the country list and experience fixed unless the owner changes them.
3. [Show picker silhouettes](03-picker-outlines.md) using the artwork from 02. Delivered in [PR #657](https://github.com/kyleve/Stuff/pull/657).
4. [Precompute artwork](04-precomputed-artwork.md) using the frames from 03. Delivered in [PR #664](https://github.com/kyleve/Stuff/pull/664).

## Questions and resolutions

The owner clarified the product scope on December 4, 2026. The recommendation on subdivisions follows from that scope and the comparison above.

- **Q-01 · closed**. Geography (R-01–03). Broad Europe including nonmembers and microstates was initially requested. The owner narrowed this to Western Europe and accepted the [12-country list](#coverage), whole UK and island rule. The [review clarification](https://github.com/kyleve/Stuff/pull/655#discussion_r4806605789) relaxed the original Vatican exclusion. Both plans apply the source-dependent rule above only there.
- **Q-02 · closed**. EU history (R-04). The initial request was to preserve old EU records. After clarifying there is no such history, the owner approved full removal without migration. In [review](https://github.com/kyleve/Stuff/pull/655#discussion_r4806591506) the owner asked about removing the sketch now. Plan 02 combines retirement and activation in the first app commit after data verification. Plan 01 only evaluates data.
- **Q-03 · closed**. Selection (R-02–04). The owner chose explicit picks, five slots and the two remaining defaults. This rules out silently filling the EU slot or tracking every country. See R-03 and R-04.
- **Q-05 · closed**. Depth (R-02). The request needs countries now and asks for a comparison. The [comparison](#what-subdivisions-would-cost) recommends keeping optional subdivision implementation outside this series. No subdivision work is authorized.
- **Q-06 · closed**. Source choice (R-01). On December 4 the owner selected Overture after comparing government sources and confirmed eventual App Store distribution. Both plans now target [Overture](#why-overture). Q-04 remains the separate feasibility decision.
- **Q-07 · closed**. Experiment bounds (plan 01, R-01). Following [review](https://github.com/kyleve/Stuff/pull/655#discussion_r4806626026), the sample, replay and evidence requirements define when to stop. They replace the original duration estimate.

### Q-04

#### Can Overture’s country boundaries meet Where’s tracking accuracy and App Store distribution requirements?

**Closed for feasibility, December 4**. [Plan 01](01-boundary-evidence.md) established a distribution path and exact tracking conversion with Overture 2026-11-18.0. [Plan 02](02-country-support.md) owns full verification before shipping.

- **Q-08 · closed**. The owner approved preserving the [measured overlaps](evidence/README.md) with existing caller priority. Keep a stable catalog order for production and reject unreviewed overlaps or gaps. A changed tracked set can change the winning country. This applies to R-01 and R-02.
- **Q-09 · closed**. The owner revised Q-01 during execution to include all Spanish components (R-01). Both decisions are reflected in the release checks. No other exclusions changed.
- **Q-10 · closed**. The owner chose preferred artwork frames for Portugal and Spain (R-03). Widen the watermark for outlying visits when showing recorded dots. Keep the same country, full map and tracking geometry. The [execution log](02-country-support.md#execution-log) records the component check.
- **Q-11 · closed**. After reviewing the picker snapshots, the owner chose silhouettes for every mapped picker row, including customized regions. Implement and show snapshots in a stacked PR (R-05, plan 03). Other and non-picker appearances stay unchanged.

## Plan review and delivery

Reviewed both plans against main at `2c50209b3` on December 4, 2026. Traced the stories, dependencies, contracts, acceptance cases and exclusions. The review identified the picker allowlist, stale Spotlight entries and the distinction between no saved choices and an EU-only row. The December 5 review dropped the two stale EU cases from scope. Checked the metadata arithmetic and relative links.

The December 4 follow-up review checked changes since `e43bc51e1` against the same source tree, Overture schema and license references. Both plans now allow one shape to serve both roles and require evidence for public distribution before adoption. The original comparison and country scope still apply.

Read the three inline comments on PR head `6bce035d4` on December 4 at 22:19 UTC. Rechecked both plans against the generator, defaults and release checks. EU retirement now precedes activation, San Marino supplies an unconditional enclave check, and the experiment ends on evidence or a documented blocker. These revisions leave the 12 choices and accuracy requirement intact.

On December 4 the execution review at `eb5a2acdf` advanced the horizon to plan 02. Checked dependencies, country and overlap decisions, existing release recovery, version gates, acceptance and recovery. Keep the North American lock independently replayable. The European source needs its own pins because it preserves overlapping polygons. Runtime and public distribution checks remain with 02.

[Planning review on GitHub](https://github.com/kyleve/Stuff/pull/655)
