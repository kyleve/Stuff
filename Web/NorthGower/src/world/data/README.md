# North Gower extract

Contains information licensed under the [Open Government Licence – City of Ottawa](https://ottawa.ca/en/city-hall/get-know-your-city/open-data). The city does not endorse this game.

These records are a local, simplified extract for a driving game, prepared 23 December 2026. The origin is 45.1375° N, 75.711° W. Convert longitude differences to eastings (`x`) at 78,666 metres per degree and latitude differences to southings (`z`) at −111,133 metres per degree. Coordinates round to 0.1 m. The city datasets have their own vintages and precision.

- [Road Centrelines, layer 3](https://maps.ottawa.ca/arcgis/rest/services/Road_Detail/MapServer/3) supplies polylines and names. The extract covers the connected streets around Michelangelo Court, clipped at x −1510…1520 and z −1610…1660. Widths are estimates by road class. Nodes that join streets retain the exact same coordinate on both streets.
- [3D Buildings LOD1](https://www.arcgis.com/home/item.html?id=3c737857fb174e748b51669cde5e5906) supplies the [North Gower–Kars file geodatabase](https://www.arcgis.com/home/item.html?id=47b5d708b5244b61a34cba9b3ea8bcbc). Ground-plane minimum bounding rectangles around nearby structures use the LiDAR height. Project EPSG:2951 to WGS84 first for the final placement. Local +z faces the closest street, rotated by `yaw` radians around +y. Five rectangles were set back to keep corners clear of the pavement. Small sheds and distant structures are omitted.
- [Tree Inventory](https://maps.ottawa.ca/arcgis/rest/services/Forestry/MapServer/0) provides public tree locations. Evergreen classification comes from species and approximate heights from trunk diameter. [Street Lights](https://maps.ottawa.ca/arcgis/rest/services/Road_Information/MapServer/7) provides pole locations and heights.
- [Municipal address points](https://maps.ottawa.ca/arcgis/rest/services/Address_Information/MapServer/0) and [geoOttawa aerial photography](https://ottawa.ca/en/planning-development-and-construction/maps-and-zoning/geoottawa) informed the start and the layout of yards, field edges and trees. The game ships neither imagery nor an address database.

## Terrain

Contains information licensed under the [Open Government Licence – Canada](https://open.canada.ca/en/open-government-licence-canada). The elevation source is Natural Resources Canada's [1 m High Resolution Digital Elevation Model Mosaic](https://datacube.services.geo.ca/en/viewer/elevation/index.html), [tile 9_2](https://datacube.services.geo.ca/api/collections/hrdem-mosaic-1m/items/9_2-mosaic-1m). The DTM measures bare earth. The DSM measures the surface above it.

Reproject the DTM from EPSG:3979 into the same local coordinates as the roads, sampling at one-metre intervals. Heights are metres above sea level in CGVD2013. Seven creek crossings in the DTM follow the water rather than the bridge decks. [Bridge spans](bridges.json) mark the approaches where we interpolated the deck elevations after checking the DSM. The model blends a lightly crowned pavement into the measured banks over the shoulders. This keeps the tyres on the pavement when road centrelines and LiDAR differ slightly. The landscape outside the court and road corridors is smoothed and rounded to 5 cm.

[The compressed grid](../../../public/elevation.bin) spans x and z from −1792 to 1792 inclusive. It holds 3585 rows from north to south, gzip-compressed together. Each row is 3585 signed little-endian 16-bit values in centimetres. The first is relative to 90 m. The others are differences from the previous sample. [The decoder](../elevation.ts) samples the same triangles as the near ground mesh.

The game adds rooflines, façades, signs, private vegetation, driveways, road markings, shoulders and road closures. Field colours, drainage strips, overhead wires and hydro poles are approximate scenery. The game rounds road bends and estimates bridge rails. Use it for play, never for directions.
