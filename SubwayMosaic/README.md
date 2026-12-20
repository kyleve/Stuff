# Station Type

Type a name and turn it into a New York City subway station mosaic. Switch eras to change the lettering, how the pieces fit and the surrounding ornament. Each era has five palettes. Click or tap the sign to zoom, then drag to inspect the joints. With the zoom button focused, use the arrow keys to pan and Escape to zoom out.

![Station Type with a black NYC sign above Prince St, a weathering slider, three station styles and five palettes](editor.jpg)

While an edit renders, the last finished mosaic stays in place. After 150 ms an **Updating mosaic…** indicator appears. It stays visible through consecutive edits until the newest design is ready. The indicator stays still when reduced motion is enabled.

Choose **Export** to save the entire design, with or without the surrounding wall. PNG renders glaze, weathering, grout and light at 4,096 pixels on the long edge. SVG preserves the individual tile polygons in drawing order and simplifies the lighting for editing. A zoomed view never crops a download.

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

The [Pages workflow](../.github/workflows/installer-pages.yml) publishes [Station Type](https://kyleve.github.io/Stuff/subway-tile/) alongside the [app library](https://kyleve.github.io/Stuff/apps/) and Flyover. The [site builder](../Tools/InstallerKit/Site/README.md#production-build) sets `SUBWAY_TILE_URL` from the feed directory. Astro uses that URL for the asset path, canonical link and social previews. Local builds default to `/` and use the public Station Type URL for shared links.

To reproduce the Pages build, run `SUBWAY_TILE_URL=https://kyleve.github.io/Stuff/subway-tile/ ./prototype build SubwayMosaic`. Serve the contents of `SubwayMosaic/dist/` at that path over HTTP. Set `MOSAIC_URL` to the full editor URL, including the trailing slash, when running the browser tests against that server.

The static HTML includes Open Graph and large-image card metadata. Every link uses the same [1,200 × 630 preview](public/station-type.jpg), rendered with STATION TYPE in Early IRT, Lapis and 40% weathering. The preview never includes text someone typed in the editor.

## Design references

The editor’s black header, white rule, Helvetica and colored circles draw on the subway signs described in [Christopher Bonanos’s essay for Standards Manual](https://standardsmanual.com/products/nyctacompactedition). The circles spell NYC as a wordmark. The header stays outside the exported design.

These are original interpretations. Individual stations varied even within the same era. The [Transit Museum’s history of station tilework](https://www.nytransitmuseum.org/wp-content/uploads/2019/12/Miles-of-TilesPreandPost_COMBINED.pdf#page=29) and its [history of the IND](https://www.nytransitmuseum.org/wp-content/uploads/2026/03/DEEP-DIVE-REVISED-IND-100-years-3-22-26.pdf#page=2) give context for the three periods.

- **Early IRT** combines the rounded, nearly even strokes of [Columbus Circle](https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg) and [Columbia University](https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_Mosaic_Tile.jpg) with a vine, bell flowers and rosettes inspired by [33rd Street](https://commons.wikimedia.org/wiki/File:33rd_Street_IRT_003.JPG).
- **Dual Contracts** takes the flared serifs, curved R, wedge separators and layered framing from [Prince Street](https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG). The background course follows each stroke before straight rows resume. [Paul Shaw’s account of Louise Fili’s reconstruction](https://www.printmag.com/featured/take-the-sva-train-louise-fili-s-homage-to-new-york-s-subway-signage/) illustrates why that extra course matters.
- **IND** uses an aligned grid, broad sans-serif capitals and a single band of larger squares. Compare [23rd Street](https://commons.wikimedia.org/wiki/File:IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg) with [46th Street](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_46th_Street_Mosaic.jpg). The [IND color table](https://www.nycsubway.org/wiki/IND_Station_Tile_Colors) informed the palette choices. Try `23rd St.` for the raised, underlined suffix.

## Rendering and limits

The browser worker lays out tile polygons in world coordinates. Each capital is 16 units tall. IND capitals use 15 courses in that space. The renderer paints visible tile IDs and measures the distance to their boundaries to shade bevels and grout. Seeded color variation and shared corner offsets keep neighboring cuts aligned when the material changes. The SVG uses the same polygons. Some background pieces extend underneath the lettering.

Names occupy one line of up to 24 characters. The app renders Latin A–Z, numerals, spaces, period, comma, apostrophe, hyphen, ampersand, slash and exclamation point. Lowercase becomes uppercase. Repeated spaces collapse. The editor keeps the current design in memory. Reloading or pressing **Reset** restores Prince St. All rendering and downloads run locally.
