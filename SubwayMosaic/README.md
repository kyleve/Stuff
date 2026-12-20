# Station Type

Type a name or open **Station library** to start from an existing wall. Try **81 St – Museum of Natural History** and replace both lines with your own words. The IND lettering, museum arrow and monarch stay in place.

![Two lines of cream IND lettering above a left-pointing Museum sign, with a monarch mosaic and the Artwork controls](editor.jpg)

## Choose a starting point

The library includes four stations from each of three periods. Follow **Photo** to compare a design with the platform that inspired it. The Coney Island concept imagines an Early IRT wall with directions to the beach and trains. Choosing a wall replaces your current design. Use **Copy link** first if you want to keep it.

![Station library with editable examples including Columbia University, Canal St and Grand Av – Newtown](library.jpg)

## Customize the wall

- **Design** changes the lettering, border, palette and weathering. Longer names wrap automatically. **Balance lines** measures the letters to choose a break. Use **Add a line** to place the break yourself, then choose **Equal lines** or **Subtitle**.
- **Directions** adds a separate sign for up to two destinations, each with its own arrows. Clear both names to remove the sign.
- **Artwork** adds a monarch, whale, flower, bridge or initials taken from the station name.
- **Materials** adjusts tile and grout colors, gloss and lighting. Turn on **Paint single tiles**, choose a brush color and tap a piece on the sign or artwork. **Undo** removes the last stroke. **Clear paint** removes all strokes.

Paint last. Changing the text, line layout, style, directions or artwork cuts a new set of tiles and clears individual strokes. Changing the palette, weathering, colors or lighting preserves them. Each design supports up to 96 strokes so the edits fit in a link.

Use the magnifier to zoom, then drag to inspect the joints. With the zoom button focused, use the arrow keys to pan and Escape to zoom out.

While an edit renders, the last finished mosaic stays in place. After 150 ms an **Updating mosaic…** indicator appears. It stays visible through consecutive edits until the newest design is ready. The indicator stays still when reduced motion is enabled.

## Share or export

**Copy link** puts an editable copy of the design in the URL fragment. Anyone with the link can read the text and open their own copy. Zoom and export settings stay local. If the browser blocks clipboard access, copy the selected address manually. Reloading opens the design in the address bar. **Reset** clears the fragment and restores Prince St.

**Export** previews the entire composition even when the editor is zoomed in. Use **Wall margin** to adjust the surrounding tile from zero to six rows in half-row steps. The default is one row. A row measures one background tile’s height on all four sides. The margin starts at the outermost edge of the name, arrows and artwork.

- **Mosaic** fits the frame to the composition and margin. Uncheck **Include surrounding wall** for a transparent background with grout between the tiles.
- **Wallpaper** fills a fixed frame with wall tiles. Choose Phone (9:19.5), iPad (3:4), Laptop (16:10), Desktop (16:9) or Ultrawide (21:9). **Rotate** swaps the width and height. Portrait wallpapers leave the upper third clear for a clock. Landscape wallpapers center the design.

![A landscape iPad wallpaper in the export sheet with three rows of wall margin and the Museum sign centered in a 4:3 frame](export.jpg)

For a specific screen, choose **Custom** and **Exact dimensions** in PNG. Picking a screen preset again returns to long-edge sizing. With a fixed frame, the margin is a minimum. The wall extends along the other axis to fill the screen without stretching the sign. Tap the preview to enlarge it and tap again to return to the controls.

<img src="preview.jpg" width="240" alt="Enlarged phone preview of the Museum wall, with tile above the sign for the clock">

### File formats

- **PNG** renders glaze, weathering, grout and light. Choose a long edge of 1,024, 2,048 or 4,096 pixels, enter a custom length or specify both dimensions. **Share PNG** opens the system share sheet on browsers that support file sharing.
- **SVG** preserves the individual tile polygons in drawing order and simplifies the lighting for editing.

## Run locally

Use the repository's pinned tools and lockfile. From the repository root, run the following commands. Skip the first line if the workspace dependencies are already installed.

```sh
mise exec -- npm ci
./prototype start SubwayMosaic --port 4397
./prototype status SubwayMosaic
```

Open [Station Type](http://localhost:4397/). Add `--lan` to the start command to test from another device on the same network. Stop the existing server before changing its binding.

```sh
./prototype check SubwayMosaic
./prototype build SubwayMosaic
mise exec -- npm run lint
mise exec -- npm run test:unit --workspace stuff-subway-mosaic
mise exec -- npm run test:browser --workspace stuff-subway-mosaic
./prototype stop SubwayMosaic
```

Browser tests use the running server on port 4397, Chromium and WebKit. If the browsers are missing, run `mise exec -- npx playwright install --only-shell chromium webkit`.

## GitHub Pages

The [Pages workflow](../.github/workflows/installer-pages.yml) publishes [Station Type](https://kyleve.github.io/Stuff/subway-tile/) alongside the [app library](https://kyleve.github.io/Stuff/apps/) and Flyover. The [site builder](../Tools/InstallerKit/Site/README.md#production-build) sets `SUBWAY_TILE_URL` from the feed directory. Astro uses that URL for the asset path, canonical link and social previews. Local builds default to `/`. Editable links keep the current host and path, so a link copied from a local preview only works where that server is reachable.

To reproduce the Pages build, run `SUBWAY_TILE_URL=https://kyleve.github.io/Stuff/subway-tile/ ./prototype build SubwayMosaic`. Serve the contents of `SubwayMosaic/dist/` at that path over HTTP. Set `MOSAIC_URL` to the full editor URL, including the trailing slash, when running the browser tests against that server.

The static HTML includes Open Graph and large-image card metadata. Every link uses the same [1,200 × 630 preview](public/station-type.jpg), rendered with STATION TYPE in Early IRT, Lapis and 40% weathering. The preview never includes text someone typed in the editor.

## Design references

The editor’s black header, white rule, Helvetica and colored circles draw on the subway signs described in [Christopher Bonanos’s essay for Standards Manual](https://standardsmanual.com/products/nyctacompactedition). The circles spell NYC as a wordmark. The header stays outside the exported design.

These are original interpretations. Individual stations varied even within the same era. The [Transit Museum’s history of station tilework](https://www.nytransitmuseum.org/wp-content/uploads/2019/12/Miles-of-TilesPreandPost_COMBINED.pdf#page=29) and its [history of the IND](https://www.nytransitmuseum.org/wp-content/uploads/2026/03/DEEP-DIVE-REVISED-IND-100-years-3-22-26.pdf#page=2) give context for the three periods.

The [station library](src/stations.ts) pairs each example with its reference. Compare the two lines and separate arrow at [81st Street](https://commons.wikimedia.org/wiki/File:81_Street_wall_vc.jpg) with the smaller second line at [Grand Av – Newtown](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg). The monarch is an original nod to the museum station’s [For Want of a Nail](https://www.mta.info/agency/arts-design/collection/for-want-of-a-nail). The editor draws every example from tile shapes so the lettering and artwork stay editable.

- **Early IRT** combines the rounded, nearly even strokes of [Columbus Circle](https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg) and [Columbia University](https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_Mosaic_Tile.jpg) with a vine, bell flowers and rosettes inspired by [33rd Street](https://commons.wikimedia.org/wiki/File:33rd_Street_IRT_003.JPG).
- **Dual Contracts** takes the flared serifs, curved R, wedge separators and layered framing from [Prince Street](https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG). The background course follows each stroke before straight rows resume. [Paul Shaw’s account of Louise Fili’s reconstruction](https://www.printmag.com/featured/take-the-sva-train-louise-fili-s-homage-to-new-york-s-subway-signage/) illustrates why that extra course matters.
- **IND** uses an aligned grid, broad sans-serif capitals and a single band of larger squares. Compare [23rd Street](https://commons.wikimedia.org/wiki/File:IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg) with [46th Street](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_46th_Street_Mosaic.jpg). The [IND color table](https://www.nycsubway.org/wiki/IND_Station_Tile_Colors) informed the palette choices. Try `23rd St.` for the raised, underlined suffix.

## Rendering and limits

The browser worker lays out tile polygons in world coordinates. Each capital is 16 units tall. IND capitals use 15 courses in that space. The renderer paints visible tile IDs and measures the distance to their boundaries to shade bevels and grout. Seeded color variation and shared corner offsets keep neighboring cuts aligned when the material changes. The SVG uses the same polygons. Some background pieces extend underneath the lettering.

Names fit two lines of up to 24 characters each. Each destination fits 16 characters. The app renders Latin A–Z, numerals, spaces and the marks `. , ' - & ! / ·`. Lowercase becomes uppercase, repeated spaces collapse and pasted curly apostrophes and long dashes become straight apostrophes and hyphens.

Custom PNG lengths accept whole numbers from 128 to 8,192 pixels. Exact dimensions also require an aspect ratio between 1:4 and 12:1. The renderer limits each PNG to 16,777,216 pixels to bound memory use. All rendering and downloads run locally.
