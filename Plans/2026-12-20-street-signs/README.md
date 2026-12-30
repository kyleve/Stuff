# Street signs after San Francisco

Choose a New York street, try the same name on signs from different years, then pair it with a cross street. Eventually a reader should be able to find the photographed corner and open either sign for editing.

## Planning checkpoint

On 2026-12-20 the owner requested the Transit and Streets switch and San Francisco signs in [STU-404](https://linear.app/kve/issue/STU-404). [STU-405](https://linear.app/kve/issue/STU-405) covered the three outlines in [#786](https://github.com/kyleve/Stuff/pull/786). Its three review comments showed SF screenshots. No open design questions came from that review.

Initial outline revision `b48a56d6-bde4-408c-aa60-2c5a737b0f38` covers 03, 04 and 05.

On 2026-12-30 the owner approved the Cornelia St study and a stack of three PRs, one for each step. Start from `c843774d5`. [STU-420](https://linear.app/kve/issue/STU-420) covers the New York plates, [STU-421](https://linear.app/kve/issue/STU-421) the intersections and [STU-422](https://linear.app/kve/issue/STU-422) the street archive. The owner handles merging.

The current horizon is 03, revision `3320285e-18e2-4a0e-916c-6d9c84f3eab4`. Scott opens in Chromium and phone-sized WebKit. Visiting the blue plate and returning restores 1400. The photographic comparison is complete. The two plan reviews and the implementation checks for 03 are complete. [Publish 03](03-new-york.md#execution), then use its dimensions to refine 04.

## Order and scope

| Step | Story | Observable result |
| --- | --- | --- |
| [03 New York](03-new-york.md) | US-03 Compare a name across eras | R-03 Keep the wording when changing borough, era or district treatment. |
| [04 Intersections](04-intersections.md) | US-04 Recreate a corner | R-04 Edit two independently readable signs, their support and the camera angle in either city. |
| [05 Archive](05-archive.md) | US-05 Find a documented example | R-05 Browse a map of both cities, compare dated photographs, inspect sources and edit a copy. |

X-01 preserves existing transit and single-sign links. X-02 excludes a claim of complete city inventories. Refine 04 once the New York plates can be measured. Refine 05 when a corner can be edited.

## Evidence and decisions

The [existing catalog](../../Web/SubwayMosaic/src/editor/catalog.ts) associates sources with editable designs. The [NYC archive](../../Web/SubwayMosaic/src/archive/index.ts) indexes stations. A street can cross many districts, so a photographed corner needs its own location. The owner chose separate Transit and Streets sections on 2026-12-20. Keep the studio and its export tools shared.

## Questions

### Q-03

#### Which examples anchor the New York variants?

**Closed** for R-03 on 2026-12-30 after trying SF and reviewing the evidence. This question was deferred in #786. The following evidence informs [the comparison](03-new-york.md#what-changes-when-i-switch-eras).

- [Market Slip and South Street](https://www.georgeglazer.com/wpmain/product/sign-street-new-york-city-market-slip-and-south-street-antique-c-1910s-1930s/) is a surviving enamel plate dated approximately 1910–30s. Its framed size is 24 by 12¾ inches. [Beekman and East 3rd](https://forgotten-ny.com/2016/02/manhattan-bronx-classic-humpback-street-signs/) show the crest, stops and raised ordinals.
- [Amsterdam Avenue photographed in 2005](https://commons.wikimedia.org/wiki/File:Old_Amsterdam_Avenue_Signs.jpg) shows a yellow plate surviving alongside green. [Borough colors and surviving Queens signs](https://forgotten-ny.com/2017/04/last-queens-color-coded-street-signs/) establish four palettes across five boroughs. [Webb, Colden, Sheepshead Bay and Richmond](https://forgotten-ny.com/2000/06/color-coded-signs-of-the-60s-the-late-lamented-dot-street-signs-get-their-own-page/) show the lettering for each. [Broadway](https://www.collectorsweekly.com/stories/167365-1960s-new-york-street-sign--broadway) shows the edge strips and bracket. The 1960s label describes the family, not a photo date.
- [City specifications](https://a856-cityrecord.nyc.gov/Search/GetFile?documentId=27932&requestId=20200707101&requestStatus=Archived&sectionId=6#page=14) give green layouts on pages 14–18 and district layouts on pages 24–26 and 58–61. [Cornelia at Bleecker](https://www.urbanhikerguide.com/destinations/cornelia-street) shows the paired brown signs. [DOT's 2024 release](https://www.nyc.gov/html/dot/html/pr2024/cornelia-st-sign-limited-release.shtml) is a commemorative comparison. The illustrated dimensions, hand-drawn letters, weather and background are estimates.

### Q-04

#### Which mounts keep two names legible?

**Deferred** for R-04 until 03 provides plate sizes. [Compare camera positions](04-intersections.md#refinement) before deciding. Blocks 04.

### Q-05

#### How should uncertain dates and renamed streets appear?

**Deferred** for R-05 until the corner editor exists. [Test a small catalog](05-archive.md#refinement) to choose map filters. Blocks 05.

## Plan review

Drafted against Station Type at `b3a61b386` and the SF editor changes. An independent readability pass by the streets_read agent on 2026-12-20 led to a dated color example, an explicit first mount and a clearer distinction between a source photo and an editable design. Rereading the outlines confirmed those distinctions. An independent technical review by the streets_technical agent on the same day checked the editor’s catalog and station index against the source photos, the New York City DOT example and the borough color history. It found no blockers to the outlines. Both passes covered the overview and all three outlines. That review concerned outlines only.

On 2026-12-30 early architecture and rendering reviews of `c843774d5` identified the single SF draft, a rectangular steel blank and a texture scale that ignores the device limit (42 inches at 112 pixels per inch exceeds 4,096 pixels) as obstacles. Keep city fields with the street design and use one physical outline per plate. The paint queue already rejects stale work. Focused tests can check that behavior without a new coordination model.

For 03, plates_read identified two ambiguities. The revised text shows how Metropolitan Ave wraps and limits the district heading to Modern. Rereading the example and table confirms Cornelia stays on one line. The independent plates_technical pass checked the source, tests, drawings and whole series at `c843774d5`. It led to specific checks for Flat, file names, source labels and draft retention, and explicit angle and map outcomes in 04–05. Rechecking the revisions and relative links cleared the plan on 2026-12-30. These reviews cover design only.
