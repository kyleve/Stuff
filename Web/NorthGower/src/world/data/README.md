# North Gower extract

Contains information licensed under the [Open Government Licence – City of Ottawa](https://ottawa.ca/en/city-hall/get-know-your-city/open-data). The city does not endorse this game.

These records are a local, simplified extract for a driving game, prepared 23 December 2026. The origin is 45.1375° N, 75.711° W. Convert longitude differences to eastings (`x`) at 78,666 metres per degree and latitude differences to southings (`z`) at −111,133 metres per degree. Coordinates round to 0.1 m. The city datasets have their own vintages and precision.

- [Road Centrelines, layer 3](https://maps.ottawa.ca/arcgis/rest/services/Road_Detail/MapServer/3) supplies polylines and names. The extract covers the connected streets around Michelangelo Court, clipped at x −1510…1520 and z −1610…1660. Widths are estimates by road class. Nodes that join streets retain the exact same coordinate on both streets.
- [3D Buildings LOD1](https://www.arcgis.com/home/item.html?id=3c737857fb174e748b51669cde5e5906) supplies the [North Gower–Kars file geodatabase](https://www.arcgis.com/home/item.html?id=47b5d708b5244b61a34cba9b3ea8bcbc). Ground-plane minimum bounding rectangles around nearby structures use the LiDAR height. Project EPSG:2951 to WGS84 first for the final placement. Local +z faces the closest street, rotated by `yaw` radians around +y. Five rectangles were set back to keep corners clear of the pavement. Small sheds and distant structures are omitted.
- [Tree Inventory](https://maps.ottawa.ca/arcgis/rest/services/Forestry/MapServer/0) provides public tree locations. Evergreen classification comes from species and approximate heights from trunk diameter. [Street Lights](https://maps.ottawa.ca/arcgis/rest/services/Road_Information/MapServer/7) provides pole locations and heights.
- [Municipal address points](https://maps.ottawa.ca/arcgis/rest/services/Address_Information/MapServer/0) and [geoOttawa aerial photography](https://ottawa.ca/en/planning-development-and-construction/maps-and-zoning/geoottawa) informed the start and the layout of yards, field edges and trees. The game ships neither imagery nor an address database.

The game adds rooflines, façades, signs, private vegetation, driveways, road markings, shoulders and road closures. It flattens terrain and rounds road bends. Use it for play, never for directions.
