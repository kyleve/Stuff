# 05 — Street archive

Status is **complete** in [#895](https://github.com/kyleve/Stuff/pull/895) at `a8643cadc`, which proposed and implemented revision `ab7508ee-396b-44f6-aab8-8a69d3c2b51a`. Depends on the two-city corner editor in [04](04-intersections.md#execution), published in [#893](https://github.com/kyleve/Stuff/pull/893). [US-05, R-05 and shared scope](README.md#order-and-scope) · [STU-422](https://linear.app/kve/issue/STU-422)

## Summary

A sign style alone cannot tell you what stood at a particular corner or when.

1. **Find a photographed corner in New York or San Francisco.** Search by street, former name or neighborhood, or choose a pin. Coverage is curated.
2. **See the photograph, date and source together.** Compare two dates at the same corner where available. Captions distinguish what the photographer caught from what we estimated.
3. **Edit a copy of the selected sign or pair.** Closing the map leaves the editor alone. If the city had an edited draft, you can restore it before your next edit. If you keep the copy, you can still reach the source after changing the text.

## What changes at Haight and Ashbury?

Open **Street map** in Streets, choose San Francisco and search for Ashbury. Both observations belong to one pin. Compare opens both photographs. Choose the date you want before **Edit a copy**.

| Photo | What is visible | What the copy approximates |
| --- | --- | --- |
| [1969, Paul Dober](https://commons.wikimedia.org/wiki/File:1969,_the_year_after..._-_panoramio.jpg) | Ashbury above Haight on a narrow post | Stacked signs on the capped post |
| [2003, Nancy](https://commons.wikimedia.org/wiki/File:Junction_of_Haight_and_Ashbury.jpg) | The two signs project from bands on a wide pole | Side brackets on the banded pole |

The editable reconstruction uses our closest lettering and hardware. A photograph that only establishes one sign can open as a single sign. Changing Ashbury to another name keeps the link back to the chosen photograph. Neither the edited lettering nor the camera angle changes the archive. The photo stays out of the artwork and downloads.

### Which draft does Undo bring back?

Say you’ve changed Cornelia to Jane in New York and Scott to Lyon in San Francisco. Start in New York and find Haight on the map.

| Action | Editor you see | New York draft | San Francisco draft |
| --- | --- | --- | --- |
| Close without copying | New York | Jane | Lyon |
| Edit a copy | San Francisco | Jane | Haight and Ashbury |
| Undo before another edit | San Francisco | Jane | Lyon |

If you’ve never edited a San Francisco sign, there is nothing to restore there. In that case you won’t see Undo after copying. Jane is still available in New York.

## Refinement

The owner selected documented corners, historical photographs and geographic browsing on 2026-12-30. The two-city editor now handles single plates and pairs. [Q-05](README.md#q-05) was deferred until we could test actual examples.

- Search for Adler Place to find [Jack Kerouac Alley](https://www.sfgate.com/bayarea/article/san-francisco-kerouac-alley-has-face-lift-2605999.php). Show the former name. A new name can belong to the same location. [Lombard at Leavenworth](https://commons.wikimedia.org/wiki/File:Lombard_Street_Sign.jpg) and [Lombard at Hyde](https://commons.wikimedia.org/wiki/File:Lombard_and_Hyde_Streets_signs_(San_Francisco)_July_2022.jpg) require separate pins even when they overlap at city scale.
- [Walker Evans at East 61st and Second Avenue](https://www.loc.gov/item/2017732867/) is dated to summer 1938. The [Cornelia and Bleecker photograph](https://www.urbanhikerguide.com/destinations/cornelia-street) has no reliable capture date. Show **Undated**. A publication date or an era in the editor would imply false precision.

## Decisions and revisions

The [library](../../Web/SubwayMosaic/src/editor/library.ts) opens a gallery or the NYC subway map. A street user looking for a corner needs streets and cross streets. Offer the street map there and directly from the street editor. Keep the subway map accessible from Transit. Start with the active city. Let people change city inside the map without switching the editor. Searching the small collection and picking dates at a corner avoids a citywide year filter that would hide undated photographs. The existing gallery and its favorites remain available.

Today a [gallery entry](../../Web/SubwayMosaic/src/streets/examples.ts) points to one design and one source. A new photo of the same intersection should add a date under its pin without duplicating the gallery. Keep a stable place with coordinates, area and other names. Each observation owns its date label, credit, source, caption, editable starting artwork and stable key. Shared links can carry a known key alongside the design. Ignore unknown or wrong-city keys without losing the design. A later change to the catalog must never overwrite shared text.

The station map uses a transit network. For streets, use simplified local [Census TIGER/Line 2024](https://www2.census.gov/geo/tiger/TIGER2024/) geography, with pins at street intersections in today's coordinates. A static city image loses street detail on zoom. A live map service adds a dependency for every visit. A trial with reusable canvas paths took about 17 ms per pan frame on this Mac. Measure again with real pins and labels on a phone-sized viewport. Serve only the requested city and selected photographs. Include attribution and source links. Keep external images at their sources when reuse is unclear.

## Implementation and checks

Work above `043e00295` in [Web/SubwayMosaic](../../Web/SubwayMosaic/). Keep each change independently verifiable.

1. **Catalog.** Inspect the photographs against the wording and location. Add records under `src/streets/archive`, sharing suitable starting designs with the gallery. Check unique keys, search, date order, city and the link and export behavior of each starting design in unit tests. Record corrections at the observation that needs them.
2. **Map and comparison.** Add a lazy street view to the library. Place pins and labels over local geography. Support pan, zoom, fit and a searchable list usable without dragging. Keep selected dates, sources, the list and copying usable if a photo or geography file fails. A failure to import the view itself uses the library’s retry message. Use the library's existing visit check on close or tab changes. Discard superseded city loads and replace the photo element on date change so a late response cannot replace the current view. Retry by reopening. No new coordination protocol.
3. **Copy and return.** Route the selected artwork through the [editor](../../Web/SubwayMosaic/src/editor/studio.ts) and the [city draft](../../Web/SubwayMosaic/src/streets/draft.ts). Pass the family and selected observation to the editor without fabricating a gallery entry. Only Edit a copy replaces a draft. Exclude the map shortcut from edit tracking. Save the previous edited destination draft for Undo even when exploring another city. The current Undo lives inside mosaic controls. Make it reachable in Streets and return focus to the name. Keep the source key with the draft through edits, Undo and links. A reset, unrelated gallery design or ordinary shared sign should clear that key. The general style reference can still change with the era. Test late loads, invalid links and cancellation with controlled browser fixtures.
4. **Verify and document.** Run the [app checks](../../Web/SubwayMosaic/README.md#check-the-editor) and `mise exec -- npm run lint` from the repository root. Inspect the production build in Chromium and phone-sized WebKit. Compare first load, gallery, pan and edit times to the parent where applicable. Check the network on an ordinary edit. Document geography, credits, limitations and verification. Publish above #893 and leave merging to the owner.

## Acceptance

For [R-05](README.md#order-and-scope), use a keyboard and a narrow touch layout to find a pin in each city, reach both nearby Lombard corners and find Adler by its former name. Inspect a historical photo, an uncertain date and a source. Compare the Haight views. Each date should give the corresponding editable mount. Edit text, follow the source back and reopen a shared copy. The original record must be unchanged.

Cancel after exploring another city. Both in-progress drafts must survive. Check a first visit and an untouched destination after opening and cancelling via the shortcut. Neither should offer Undo. Then replace an edited draft in that city, undo it by keyboard and check name focus. Block the photo or the map data and verify the list, date, source and copy still work. Reopen to retry. Switch tabs and cities during a map load, release the old response after reopening and close during a search. No stale response can change the editor. Ordinary editor and gallery use should load no street geography or archive photos. Under X-01, opening existing Transit and street links, visiting the station map and exporting signs must still work. Under X-02 the archive describes only sampled locations.

## Review focus

- [What changes at Haight and Ashbury?](#what-changes-at-haight-and-ashbury) Can someone tell which details are reconstructed before copying?
- [Decisions and revisions](#decisions-and-revisions) Can a second photo or a renamed street be added without moving the pin or changing an earlier copy?

## Execution

2026-12-30. Independent design review at `043e00295` confirmed the two Haight observations and both focus links. The [two collections](../../Web/SubwayMosaic/README.md#street-photograph-credits) start with 21 locations and 23 photographs. Census centerline intersections support the pins, except for Amsterdam’s approximate camera position. The 1969 Haight arrow points right and the 2003 one points left. The app check, focused ESLint and 260 unit tests passed, including a link and an SVG for every observation. The [map](../../Web/SubwayMosaic/README.md#browse-the-street-map) and date comparison passed the app check, focused lint and 58 production browser checks for both libraries and the street editor. A changed group label broke the first keyboard check. A consistent label now identifies the group before and after zooming. Inspected 320–1,920 px widths. The first wide view exposed a false land edge south of Brooklyn. Including the neighboring coastline fixed it. The publisher’s full-frame Cornelia preview is 495 kB instead of 8.94 MB. Phone-sized WebKit loaded all 23 photographs. The [editor](../../Web/SubwayMosaic/src/editor/studio.ts) now retains the chosen photo in a city draft and writes its key on a shared link. Verified the return through **Library** and the source shortcut after switching cities. A stale gallery filter hid a San Francisco copy after starting in New York. The new browser test reopens the Library and checks the destination. It also restores an unfinished field by keyboard. The 261 unit tests passed, including handling unknown and wrong-city keys.

Independent implementation review covered the diff from `043e00295` through the copy workflow, the map and both libraries. Tested keyboard focus as pins leave the view, a city change before the next animation frame, a late map error after reopening, corrupt labels, a shrinking map on phones and a renamed sign. A 72 px touch drag over a pin moved it only 12 px before the fix and the full 72 px afterward in mobile Chromium. On both engines typing “Chambers” and “Clay” at 83 ms per key now requests just the matching image. The selected text and pins still change immediately.

The 1938 crest is hard to read at phone size. At `6856e7586`, tap either open photo to inspect a detail at 3×. The image and credit stay together. A resize originally kept the old pixel size. Verified that both photos return to fit after alternating 320 × 568, 1,366 × 850, 390 × 844 and 844 × 390, with no extra photo requests. The phone-sized WebKit session also opened both historical examples, zoomed and edited from localhost and the private HTTPS preview. Axe reported no violations on the street map, list or comparison in either engine. No physical phone or screen reader was tested.

### Local performance

Eight fresh pages per build and browser alternated the Cornelia and Scott intersections at `043e00295` and `6856e7586`. The first drawn gallery preview and the next street edit include painting. These local medians in milliseconds are a small sample.

| Browser | First preview | First gallery drawing | Edit New York | Edit San Francisco |
| --- | ---: | ---: | ---: | ---: |
| WebKit 390 × 844 at 2× | 181 → 184 | 67 → 70.5 | 29 → 30.5 | 44.5 → 46 |
| Chromium 1,366 × 840 | 742 → 736.5 | 154 → 151.5 | 75.5 → 73.5 | 302 → 308 |

Summing gzip sizes of distinct initial resources gives 427,552 → 437,477 bytes, including the catalog needed to resolve shared sources. No street geography or photos loaded during ordinary edits, gallery browsing or filtering. In two visits to each city, the requested map and first photo appeared within 41–51 ms locally. Median frame intervals over 36 keyboard pans at city and block scales were 16.5–17 ms. The slowest 95th percentile was 21 ms. Remote photo and network times will differ.

### Verification

At `6856e7586`, the app check had no diagnostics in 463 files, repository lint passed and all 261 unit tests and 240 production browser and rendering checks passed. An earlier full run showed the Muni test waiting for the last canvas in the library, now a hidden map. Scoping it to the gallery preserved its sign, sharing and export coverage. A development run was interrupted by Astro reloads. Rechecked on the isolated production build and verified the live links after the build finished.

Independent architecture, simplicity, lifecycle, performance and correctness reviews covered the catalog, library, maps, drafts and callers. Rechecked the final photo viewer after the resize correction. The [illustrated guide](../../Web/SubwayMosaic/README.md#browse-the-street-map) records the interactions, limitations, credits and geography sources. Published as [#895](https://github.com/kyleve/Stuff/pull/895) above [#893](https://github.com/kyleve/Stuff/pull/893) on 2026-12-30. The owner handles merging.
