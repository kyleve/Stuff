# 04 — Two signs at one corner

Status is **complete**. Depends on [03](03-new-york.md#execution), published in [#892](https://github.com/kyleve/Stuff/pull/892). [US-04, R-04 and shared scope](README.md#order-and-scope) · [STU-421](https://linear.app/kve/issue/STU-421)

## Summary

A single street sign leaves out half the corner.

1. **Choose Intersection in either street editor.** Change O’Farrell’s block number from 2000 to 1900 and reverse its arrow without disturbing Scott’s 1400. At Cornelia and Bleecker, put one name on a brown sign and the other on green.
2. **Choose a support and turn toward either street.** The signs share a pole. Keep both names in view.
3. **Save the corner or just one street.** Only a 3D PNG of the pair keeps the angle. A single sign faces forward. Flat and SVG show the chosen artwork face on for printing.

## How do the two names work?

Start with Scott in San Francisco. Select **Intersection**. The second name starts as O’Farrell. Both signs use the raised enamel design. The second sign’s era starts on **Same as first**. Choose any era, even the current one, to edit its style independently. The two block numbers and arrows always belong to their respective streets. Clearing one number removes only that block plate.

In New York, start with Cornelia St. Bleecker St also starts brown. Set Bleecker’s era to **Today · Mixed case**, the modern style. Choose **Standard green** on Bleecker and Cornelia stays brown. Choose **Same as first** again to restore matching brown signs. Choose Humpback on both and the cross street in each crest is the other street’s name. Editing one name changes the matching crest. Light and surface wear belong to the intersection.

Return to **Single sign** for just the first street. Keep the cross street, second style and mount in the local draft. A missing second name blocks exporting the pair. It only affects a single sign if that name appears in its crest. Reloading a link restores the choices it shows. Reset returns to the city’s original single sign. Undo restores the corner.

## What does the camera show?

| City | Default | Other support |
| --- | --- | --- |
| San Francisco | First sign above the second on a capped post | Signs on separate bands projecting from a wide pole |
| New York | First sign at right, second at left on a galvanized pole | Both signs on a black lamppost with turned collars |

Each pair meets at a right angle. The three presets are **Balanced**, **Favor first** and **Favor second**. Balanced looks halfway between the streets. Each other view turns ten degrees from center toward its street. Keep both signs in the frame when the camera turns. [The narrow-screen comparison](README.md#q-04) rules out a sharper turn. These are reconstructions of individual supports. A walkable block and other signs on the post remain outside scope (X-04).

## Which file do I get?

Choose the full intersection or either named street in **Export**. A PNG of one street uses its ordinary front view. Choosing one street keeps its crest or block and leaves the editor on the pair. A transparent 3D PNG of both streets keeps the viewing angle and removes the background and support. The target applies to every format. For the full intersection, Flat and SVG show both faces one above the other with their original proportions. The proof, file name and download follow the selected target. Reopening Export starts on the full corner.

## Decisions and revisions

On 2026-12-30 the owner approved two independently editable signs in a shared Three.js scene. [Q-04](README.md#q-04) resolves the mount and view choices left open in #786. A wall mount would not show how two streets meet on one pole. Fit the physical pieces, including SF block plates, instead of fitting two pre-rendered images.

Keep the [street model](../../Web/SubwayMosaic/src/streets/corner.ts) responsible for selecting one or two same-city faces. The editing draft remembers fields that the visible design omits. A corner stores each name once. Resolve matching styles and reciprocal crests before passing each sign through the existing lettering and plate functions. The [street link reader](../../Web/SubwayMosaic/src/streets/links.ts) keeps version 4 for existing signs and recognizes an explicit corner with its own fields. A later [archive record](05-archive.md) can provide both names, styles and the support without inferring any of them from a title.

## Delivery and verification

1. Define the corner, its draft, examples, editable projections and links together. Keep an explicit second era distinct from Same as first even when the signs look alike. Reopen a pair in each state and change the first era. Check the second follows only when linked. Test old links, reciprocal crests, hidden blocks and invalid or repeated fields. A malformed link follows the existing error path.
2. Lay out each sign and its optional number as one group. Use [one capture](../../Web/SubwayMosaic/src/rendering/capture.ts) and compute the [framing](../../Web/SubwayMosaic/src/streets/render.ts) from the projected corners with the same camera used to draw. Put the clamp on the pole side, leave every letter readable and rotate the relief lighting with the metal. When the lamp is grazing or behind a rotated face, skip the forward shadow trace to avoid dividing by zero. Check Overcast and Golden hour in both directions. Compare all mounts and angles at phone width with the references. Inspect tall, transparent, large and tiled exports, including a 42-inch blade and a 24-inch crest at zero margin. Retain the existing texture limits and release every temporary surface when the paint queue cancels work. Interrupt the second decode with Flat and check the latest frame wins.
3. Connect [controls](../../Web/SubwayMosaic/src/streets/StreetControls.astro), [studio](../../Web/SubwayMosaic/src/editor/studio.ts) and [export](../../Web/SubwayMosaic/src/editor/export.ts). Resolve the export target before starting a proof. Changing it invalidates the previous proof and prepared file through the existing version check. Exercise changing targets during a proof, reopening a link, changing cities, Reset and Undo. The quick interaction fixture skips 3D. Separately verify a real rendered proof after switching targets and then download a 1,024 pixel PNG that reuses it. Compare an SVG and its front-facing proof. Repeat rapid edits in Chromium and phone-sized WebKit. Confirm a missing WebGL context still allows Flat.
4. Run [the site checks](../../Web/SubwayMosaic/README.md#check-the-editor), review representative [renderings](../../Web/SubwayMosaic/README.md#rendering-snapshots) and check the real editors, printable outlines and downloaded files. Compare five single-character edits and large PNGs to the single-sign baseline. Keep 04 open through fixes and repeat affected checks before publication.

## Execution

2026-12-30, reviewed revision in `b4a237ed3`. The first change prepares the [two faces](../../Web/SubwayMosaic/src/streets/corner.ts) and [projected envelope](../../Web/SubwayMosaic/src/streets/projection.ts) before exposing links to a new kind of artwork. This lets both cameras use the [same bracket measurements](#decisions-and-revisions). The app check, focused ESLint and 10 street tests passed. Next verify the projection and bodies in Three.js, then connect the editor and links together.

The single-sign rendering groups still passed with the camera from `93cc8dd5c` connected to the renderer. The app check, focused ESLint and 11 street tests passed. Chromium and phone-sized WebKit drew Scott on the capped post, Cornelia on a shared pole and a 42-inch blade opposite a crest. Both browsers kept all four edges of the isolated faces transparent and drew an 8,192 × 2,048 file with the same angle across tiles. Interrupting the second decode with Flat left the new canvas intact and released all three temporary canvases. Next expose this model in the controls and handle saving a single street.

The [weathering loop](../../Web/SubwayMosaic/src/streets/enamel.ts) in `12b2b5400` keeps material inputs separate from decoding. Two runs of five Scott and O’Farrell lighting changes in WebKit at 390 × 844, DPR 2, went from 110 and 72 ms medians to 32 ms each. Editing one character took 34 ms in the new runs. The balanced view matched. A texture cache cost 6.7 MiB and made rapid input render intermediate frames, so the editor still discards textures after capture. The numbers are local browser measurements.

[Q-04](README.md#q-04) holds after the implementation review. The archive can start with [an ordinary corner](../../Web/SubwayMosaic/src/streets/examples.ts). The [editor draft](../../Web/SubwayMosaic/src/streets/draft.ts) copies the faces and keeps hidden values. Both direct links and the editor discard hidden blue block numbers, and a change to either name reaches the opposite crest. Switching between a single sign, a stack, a side-by-side pair and a sheet now clears a stale 3× zoom. A spelling change keeps the zoom. The front of the angled clamp hid the first I of Ingerson Avenue. A shorter lip cleared the first and last letters in both directions at 55°. The SF street also reaches the edges of a 2,048 × 171 background at maximum margin.

Verified on 2026-12-30 with [the site commands](../../Web/SubwayMosaic/README.md#check-the-editor). The app check, repository lint, 257 unit tests and all 228 browser tests passed with two workers, including the four new 3D examples and a printable pair. After the zoom fix and a local trace collision, the final full run used an isolated output directory. Inspected widths from 320 to 1,366. Chromium and phone-sized WebKit produced matching pixels for a 1,024 px proof, downloaded PNGs of both and each street, and the rasterized SVG of each pair. Switching targets during a decode, closing while encoding, changing cities, late links, hidden invalid fields and Undo retained the latest choices. The file-sharing destination was simulated. No physical phone run. Published at `043e00295` in [#893](https://github.com/kyleve/Stuff/pull/893). All applicable upper checks passed. Continue in [05](05-archive.md).
