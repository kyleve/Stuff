# Street signs after San Francisco

Choose a New York street, try the same name on signs from different years, then pair it with a cross street. Eventually a reader should be able to find the photographed corner and open either sign for editing.

## Planning checkpoint

On 2026-12-20 the owner requested the Transit and Streets switch and San Francisco signs in [STU-404](https://linear.app/kve/issue/STU-404). [STU-405](https://linear.app/kve/issue/STU-405) covers this short plan for steps 3–5. The requested planning work ends with three reviewed outlines. Implementation awaits a separate request. When work resumes, start by trying the SF editor and collecting dated New York examples for 03.

Initial outline revision `b48a56d6-bde4-408c-aa60-2c5a737b0f38` covers 03, 04 and 05.

## Order and scope

| Step | Story | Observable result |
| --- | --- | --- |
| [03 New York](03-new-york.md) | US-03 Compare a name across eras | R-03 Keep the wording when changing borough, era or district treatment. |
| [04 Intersections](04-intersections.md) | US-04 Recreate a corner | R-04 Edit two independently readable signs and choose their support. |
| [05 Archive](05-archive.md) | US-05 Find a documented example | R-05 Browse places and dates, inspect sources and open an editable copy. |

X-01 preserves existing transit and single-sign links. X-02 excludes a claim of complete city inventories. All three steps are outlines. The next planning horizon is 03 once the SF editor has been tried. Use the questions below to decide when each outline can be expanded.

## Evidence and decisions

The [existing catalog](../../Web/SubwayMosaic/src/editor/catalog.ts) associates sources with editable designs. The [NYC archive](../../Web/SubwayMosaic/src/archive/index.ts) indexes stations. A street can cross many districts, so a photographed corner needs its own location. The owner chose separate Transit and Streets sections on 2026-12-20. Keep the studio and its export tools shared.

## Questions

All three are deferred until the linked refinement step. Each blocks readiness of its own step only. None affects the SF plate.

- **Q-03** Which New York examples anchor the borough variants? [Compare dated photos](03-new-york.md#refinement) after the SF designs are reviewed.
- **Q-04** Which mounts allow the two names to stay legible? [Study corner photos](04-intersections.md#refinement) before choosing camera positions.
- **Q-05** How should uncertain dates and renamed streets appear? [Test a small catalog](05-archive.md#refinement) before committing to a map.

## Plan review

Drafted against Station Type at `b3a61b386` and the SF editor changes. An independent readability pass by the streets_read agent on 2026-12-20 led to a dated color example, an explicit first mount and a clearer distinction between a source photo and an editable design. Rereading the outlines confirmed those distinctions. An independent technical review by the streets_technical agent on the same day checked the editor’s catalog and station index against the source photos, the New York City DOT example and the borough color history. It found no blockers to the outlines. Both passes covered the overview and all three outlines. Future implementations remain unverified.
