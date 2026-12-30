# 03 — New York street names

Status is **complete** in [#892](https://github.com/kyleve/Stuff/pull/892) at `2e41cfc9a`, which proposed and implemented revision `3320285e-18e2-4a0e-916c-6d9c84f3eab4`. Requires the single-sign editor delivered in [#786](https://github.com/kyleve/Stuff/pull/786). No earlier numbered dependency. [US-03, R-03 and shared scope](README.md#order-and-scope) · [STU-420](https://linear.app/kve/issue/STU-420)

## Summary

Street names in Station Type currently appear only on San Francisco plates.

1. **Type Cornelia St once and compare three generations of New York signs.** Keep separate drafts for the two cities.
2. **Share a design and print the same lettering.** Keep the lighting and wear for a rendered PNG or choose Flat or SVG for clean artwork.
3. **Know what the reference shows.** Trying an older design with new wording is an illustration. A claim about an installation requires a dated photograph.

## What changes when I switch eras?

Choose New York under Streets. The default is Cornelia St in the Greenwich Village Historic District. Enter the name including the street type. Cornelia St fits on one line. On a longer modern plate, Metropolitan Ave appears as Metropolitan above Avenue. The spelling stays in the field.

| Choice | Try it with Cornelia St | What the plate shows |
| --- | --- | --- |
| Modern | Edit the district heading or choose standard green | Brown with a dark header and a full-size St, or green with a smaller, raised St |
| 1960s | Change borough | Capitals and a raised ST. Manhattan and Staten Island share black on yellow. Brooklyn has white on black, the Bronx white on blue and Queens blue on white. |
| Humpback | Edit Bleecker St | The second name fits in the crest above the main name in white enamel lettering. Try 1st Ave for raised, underlined ordinal letters. |

Return to Modern and the district choice comes back. The editor keeps even unfinished entries while visiting another city. A missing cross street blocks sharing the humpback. It has no bearing on a green sign and stays out of its link. Reloading a link starts with just what the recipient can see. Reset returns to the current city's example and Undo restores the draft.

## Decisions and revisions

On 2026-12-30 the owner accepted the Cornelia comparison. [Q-03](README.md#q-03) supplies the photographic and dimensional evidence. Borough is a choice on the 1960s design only. The early crest follows Manhattan and the Bronx. Only Modern offers the district heading. Switching to green keeps the sign in the same era. Commemorative colors and a claim that every style appeared at Cornelia are excluded (X-03).

Today one editor slot represents all street work. Sharing it between cities would replace Scott while trying Cornelia. Give New York its own entry in the studio's existing design list. Keep the SF entry and its favorite IDs. Streets owns both cities' fields, examples, visible wording and version 4 link validation. A city and era identify the active fields. The catalog, reset and editor use the same city defaults.

## Delivery and verification

1. Extend the studio and street library together. Keep the wording and hidden choices in the draft. Validate and share only the visible design. Reject duplicated, inconsistent or unknown fields. Test old SF links, round trips, invalid input, draft switching and reset.
2. Draw custom letter paths, a crest and rectangular plates in inches. Use the same face and silhouette in SVG, Flat, preview and export. Add metal edges, clamps, wear, reflected light and an illustrative street. Fit long names and use a second line for long modern names with a street type. Limit texture size to the device and resolution. Retain the existing cancellation and WebGL error paths. Test visible output with rendering snapshots.
3. Inspect the examples in desktop Chromium and phone-sized WebKit. Compare the three designs at the same crop. Check color pairs, period lettering, the unobstructed crest and district header against the references. Verify an edited brown link, a transparent export and clean print artwork. Run the site checks and lint, review and publish. A failed render must allow retry or Flat without losing edits. If a check fails, keep this phase open, fix the owning step and repeat the affected checks.

Use the [family registry](../../Web/SubwayMosaic/src/signs/agencies.ts) and [studio](../../Web/SubwayMosaic/src/editor/studio.ts) to give each city its own draft. Check that reset uses the active family and returning to Transit never seeds a transit name from either city. Check the city's name in [gallery](../../Web/SubwayMosaic/src/editor/gallery.ts) filters, [catalog](../../Web/SubwayMosaic/src/editor/catalog.ts) captions and [export](../../Web/SubwayMosaic/src/editor/export.ts) filenames. Include New York in Flat library results. Identify illustrative references as such, including in accessible link labels. Bound the longest texture edge by the [device limit](../../Web/SubwayMosaic/src/rendering/context.ts). Keep the era rules and rendering in [Streets](../../Web/SubwayMosaic/src/streets/).

Follow [editor check commands](../../Web/SubwayMosaic/README.md#check-the-editor) and [snapshot review](../../Web/SubwayMosaic/README.md#rendering-snapshots). Cover field and link cases in [unit tests](../../Web/SubwayMosaic/tests/streets.test.ts), transitions and downloads in [browser tests](../../Web/SubwayMosaic/tests/browser/streets.spec.ts), and appearance in [renderings](../../Web/SubwayMosaic/tests/browser/renderings.spec.ts).

## Execution

The baseline SF editor retained 1400 across the blue era in both browsers. 2026-12-30, on the reviewed plan in `e9a5c3983`. The first step isolates lettering and blank sizes so the controls and the 3D surface can use identical paths. Inspected four Cornelia designs at 21 pixels per inch plus all five borough examples and two-line names. The printable alphabet test, focused ESLint and the editor type check passed. [The lettering and blank sizes](https://github.com/kyleve/Stuff/commit/c1bd31a85) now feed the [shared render path](../../Web/SubwayMosaic/src/streets/render.ts).

2026-12-30, STU-420. The [city draft decision](#decisions-and-revisions) held through choosing Bleecker, editing it and returning to Scott. The subway collection now uses the stop identifier so choosing it excludes the street sign with the same name. Independent architecture, simplicity, state, performance and correctness reviews prompted a shared city registry, bounded plate textures, a nonreflective district heading at night and extending the buildings for a 512 × 2,048 export with maximum margin. Reread the [DOT drawing](https://a856-cityrecord.nyc.gov/Search/GetFile?documentId=27932&requestId=20200707101&requestStatus=Archived&sectionId=6#page=59) and inspected the corrected PNGs.

At `c843774d5` plus 03, `npm run check` in the app, root `npm run lint`, 251 unit tests and 223 browser tests passed under mise. The affected rendering groups passed again after the corrections, including the four additional Flat borough examples. Production Chromium and phone-sized WebKit opened both city editors, showed the menu without overflow from 320 to 1,366 pixels and downloaded 1,024 and 4,096 pixel images. Chromium also saved Frederick Douglass Boulevard at 8,192 × 1,755. Phone checks used WebKit emulation. Inspect [the editor](../../Web/SubwayMosaic/docs/screenshots/cornelia.jpg) and [the library](../../Web/SubwayMosaic/docs/screenshots/new-york-streets.jpg). Published the examples and verification in #892. Carry the verified 24–42 inch New York widths into [04](04-intersections.md).
