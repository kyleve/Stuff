# Station Type

[Open Station Type](https://kyleve.github.io/Stuff/subway-tile/) · [Find a design](#choose-a-starting-point) · [Explore the subway map](#browse-the-nyc-map) · [Station index](STATIONS.md) · [Run locally](#run-locally)

Open the design menu with the down arrow beside the agency or design name in the header. Choose a station mosaic, platform sign or vehicle display under **Transit**, or choose **Streets** for a single sign, an [intersection](#two-streets-on-one-pole) or the [street map](#browse-the-street-map). Each design keeps its draft, including unfinished fields, until you reload the page. Use **Copy link** to open a design again.

Designs open in **3D**. Every [mosaic](#choose-a-mosaic-look) has an **Illustration** and a **Realistic** look. Some screenshots show earlier navigation, 2D previews and lighting controls. See [Preview and export](#preview-and-export-a-design) for **Flat** and WebGL requirements.

## New York street signs

Choose **Streets → New York** in the design menu. Start at [Cornelia and Bleecker](https://www.urbanhikerguide.com/destinations/cornelia-street). Enter the street type with the name. Change **Era** to see how the same words fit three kinds of plates. Returning to an era brings back its settings.

![Cornelia St with the Greenwich Village Historic District heading, control panel and metal bracket](docs/screenshots/cornelia.jpg)

- **Today** starts with the brown historic district plate. Edit the heading or switch **Sign type** to **Standard green**. Try Metropolitan Av for a second line. Compare the [city drawings for standard signs](https://a856-cityrecord.nyc.gov/Search/GetFile?documentId=27932&requestId=20200707101&requestStatus=Archived&sectionId=6#page=52) with the [district layouts](https://a856-cityrecord.nyc.gov/Search/GetFile?documentId=27932&requestId=20200707101&requestStatus=Archived&sectionId=6#page=59).
- **1960s** uses [four palettes across five boroughs](https://forgotten-ny.com/2000/06/color-coded-signs-of-the-60s-the-late-lamented-dot-street-signs-get-their-own-page/). Manhattan and Staten Island share black on yellow. Choose Brooklyn for white on black, the Bronx for white on blue and Queens for blue on white.
- **Early 1900s** puts the cross street in a raised crest. Compare the stops and underlined ordinals in [the enamel examples](https://forgotten-ny.com/2016/02/manhattan-bronx-classic-humpback-street-signs/) with **E. 3rd St** in the library.

![New York street library with district, enamel, borough and green street signs](docs/screenshots/new-york-streets.jpg)

The library links to style references. The eras describe the designs. Trying Cornelia in each style illustrates a change in lettering without dating an installation. The letter paths, finishes, hardware and streetscape are reconstructions. **Surface wear** changes the face and edges in 3D. Use **Flat** or export an SVG for clean outlines.

## San Francisco street signs

Choose **Streets → San Francisco** in the design menu to start with Scott at O’Farrell. Enter the name as it should appear on the plate. Change the number or arrow, or clear the number to hide the small plate. The **Library** includes both faces of [the corner in 1952](https://opensfhistory.org/Display/wnp28.2826.jpg). Choose **Back to transit** in the menu to return to your last transit design.

![Scott in fog with a separate 1400 block plate in the street editor](docs/screenshots/scott-enamel.jpg)

Change **Era** to compare the same name on five designs. The 1921 blue enamel plates include the street type, as in [Coso Ave](https://opensfhistory.org/Display/wnp27.1201.jpg). They omit the block number. Switching back restores it. The later choices show the 1946 raised design, 1950s Highway Gothic lettering, larger flat aluminum blanks from the 1970s and mixed-case signs from about 2012. You can enter a different name or choose a photographed example in **Street library**.

![Eight single signs and two intersections with links to their references](docs/screenshots/street-library.jpg)

The raised design follows [Fog City Type’s field guide](https://www.fogcitytype.com/stories/sf-street-sign-field-guide) and the engineering sample of Parker and Euclid pictured there. It uses a 33 × 7 inch steel blank with 4 inch capitals and a separate 12 × 4½ inch block plate. Original vector outlines fit Scott’s wide capitals and O’Farrell’s narrower ones to the same blank. Later designs approximate Highway Gothic with local type. Octavia uses the photographed wording to illustrate the lettering change. An era identifies the design family. Individual installations can be much later.

The 3D model uses the letter and border outlines to raise the steel face. Try **Golden hour** to light the lettering from the right. The stamp depth, wear, hardware and surrounding street are visual estimates. **Flat** removes these effects. SVG keeps the vector faces on transparent space. Choose PNG to save the street scene, or turn off **Include background and supports** for isolated plates.

<img src="docs/screenshots/scott-golden.jpg" width="410" alt="Scott in 3D with warm light on the raised letters"> <img src="docs/screenshots/scott-flat.jpg" width="410" alt="The same sign in Flat mode with no hardware or lighting">

## Two streets on one pole

Choose **Intersection** in either street editor. The **Designs** tab has four examples. Try **Scott & O’Farrell** to put a pair of stamped signs on a capped post, or **Haight & Ashbury** to see [the broad pole with metal bands](https://www.kqed.org/news/11748384/corner-of-haight-and-ashbury-in-san-francisco-declared-national-treasure). Clearing a number removes just that street’s block plate.

![Scott and O’Farrell with separate block numbers and two sets of controls](docs/screenshots/scott-corner.jpg)

The second sign starts on **Same as first**. Choose any other entry under its **Era** to edit its style independently. For example, choose **Today** on Bleecker and switch it to green while keeping Cornelia brown. In **E. 3rd St & 1st Ave** each crest takes the name of the other street. **Single sign** hides the second plate and keeps your draft. **Copy link** saves the visible design.

<img src="docs/screenshots/bleecker-corner.jpg" width="270" alt="Cornelia and Bleecker on a galvanized pole with support, camera and district controls on a phone">

In 3D, **Support** changes the hardware and **Camera** turns toward either street. Both signs, the pole and its fasteners share one Three.js scene. The street behind them is an illustration. Light and wear apply to the whole corner.

**Export → Save** starts on the full intersection. Choose either street for a front view. A 3D PNG of both keeps the viewing angle, even if you turn off the background and support. Flat and SVG arrange the two signs one above the other at the same scale for printing.

![Saving a PNG of the full Greenwich Village intersection with a choice of individual signs](docs/screenshots/corner-save.jpg)

## Browse the street map

In either street editor, choose **Street map** beside the style reference or open **Library → Street map**. Switch between New York and San Francisco. The archive has 23 photographs at 21 locations, 12 in New York and nine in San Francisco. Pins show where the signs belong on today’s streets. Amsterdam Avenue uses the approximate camera position. A pair of loose plates can establish two names without telling us how they were mounted.

<img src="docs/screenshots/street-map.jpg" width="676" alt="A map of all five boroughs with East 61st Street selected"> <img src="docs/screenshots/evans-detail.jpg" width="184" alt="The 1938 photograph zoomed in to read Second Avenue on the crest">

Choose a numbered group to see its corners. Drag to move, pinch or use **+** and **−** to zoom and choose **Fit** to see the matching locations. The arrow keys, **+**, **−** and **Home** work on the map. The panel icon hides the photograph when you need more room. **List** offers the same locations without a map gesture.

Try **Adler Place**, the [former name of Jack Kerouac Alley](https://www.sfgate.com/bayarea/article/san-francisco-kerouac-alley-has-face-lift-2605999.php). Choose either end of the block. At Haight and Ashbury, **Compare** shows the narrow post in [1969](https://commons.wikimedia.org/wiki/File:1969,_the_year_after..._-_panoramio.jpg) and the bands around the wider pole in [2003](https://commons.wikimedia.org/wiki/File:Junction_of_Haight_and_Ashbury.jpg). Pick a date to change the starting hardware. The date belongs to the photograph. A decade or **Undated** reflects the available evidence.

Open a photograph and tap the sign to see the detail at 3×. Scroll to inspect another part and tap again to see the whole frame. In **Compare**, each photo zooms independently. Check **Reconstruction** for details we had to estimate, such as a bracket hidden by the plate.

![Haight and Ashbury on a capped post in 1969 and on a wider pole with steel bands in 2003](docs/screenshots/haight-comparison.jpg)

The comparison shows photographs by [Paul Dober](https://commons.wikimedia.org/wiki/File:1969,_the_year_after..._-_panoramio.jpg) ([CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)) and [Nancy](https://commons.wikimedia.org/wiki/File:Junction_of_Haight_and_Ashbury.jpg) ([CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)).

**Edit a copy** opens the selected sign or pair. The original stays in the archive. If you had work in that city, **Undo copy** brings it back before your next edit, even if you started in another city. Closing the map without copying leaves both drafts alone.

![The 2003 pair in the editor with Undo copy above the controls and Source photo below them](docs/screenshots/street-source.jpg)

Change Haight to your own street. **Source photo · 2003** returns to the same observation. **Copy link** includes the photo key alongside your design. If the record goes away, the words and settings still open. A reset or a different gallery design clears the source.

If a photo fails to load, **Source** opens the publisher’s page. A missing street file still leaves the pins and list available. Reopen the map to retry. If the browser cannot reload the map code, use **Copy link** to save your current design before refreshing. Other drafts live only in the current tab.

### Map data

The [city files](public/streets/) contain local drawing paths and label positions derived from the U.S. Census Bureau’s [2024 TIGER/Line](https://www2.census.gov/geo/tiger/TIGER2024/) data. They load one city at a time. No tile server or geocoding service is required.

- Start with ROADS for counties 36005, 36047, 36061, 36081 and 36085 in New York, and 06075 in California. Intersect named centerlines to locate each corner. Compare the actual caption or camera position before choosing between nearby streets.
- Use COUNTY and AREAWATER for land. Dissolve the district boundaries and subtract water. Keep the neighboring shore at lower detail. Clip park and recreation shapes from AREALM to city land.
- Apply [the city projection](src/streets/archive/geography.ts). One degree of latitude is 100,000 units. Round to whole units. Simplify streets at 3 units, city shore at 6, parks at 5 and the neighboring shore at 42. Combine connected lines by class. The trunk layer uses S1100. The main layer combines S1200 with selected boulevards and avenues. Other local streets use S1400.
- Each layer is an SVG path string consumed by Canvas. Labels store x, y, the road angle in degrees and the street name. Denser street labels are sampled near the collection. Verify positions at both neighborhood and city scales.

## Street photograph credits

The [New York](src/streets/archive/new-york.ts) and [San Francisco](src/streets/archive/san-francisco.ts) records give the photographer, date, source and applicable [license](src/streets/archive/places.ts) for each observation. Match the photograph ID to its [local JPEG](public/streets/photos/). The files retain their original licenses. They are unchanged display copies from Wikimedia Commons with one exception.

[East 61st Street in summer 1938](https://www.loc.gov/item/2017732867/) is a public-domain photograph by Walker Evans. Credit the Library of Congress, Prints & Photographs Division, Farm Security Administration/Office of War Information Black-and-White Negatives.

Five other images stay with their publishers. The [Fog City Type field guide](https://www.fogcitytype.com/stories/sf-street-sign-field-guide) includes OpenSFHistory wnp27.1201 and wnp28.2826. [Urban Hiker Guide](https://www.urbanhikerguide.com/destinations/cornelia-street) shows Cornelia Street. Forgotten New York documents the [two loose enamel plates](https://forgotten-ny.com/2016/02/manhattan-bronx-classic-humpback-street-signs/) and the [Queens sign on Jamaica Avenue](https://forgotten-ny.com/2017/04/last-queens-color-coded-street-signs/). The editor uses procedural lettering and hardware. No photo is part of a sign download.

## Transit

Choose a design directly from the menu, or use the arrow beside **MTA**, **Muni** or **BART** to return to the last design you used there. Wide screens also show shortcuts for the current agency in the header. To compare two signs at Powell, open **Muni → Metro wall** and **BART → Platform** before editing either.

<img src="docs/screenshots/muni.jpg" width="410" alt="Muni’s red Powell panel and boarding marker"> <img src="docs/screenshots/bart.jpg" width="410" alt="BART’s orange Powell stripe between black conduits">

When you switch transit agencies, a valid name can carry over to a fresh template if it fits. Try typing a name on Muni’s Metro wall and opening BART. Edit the name again and switch back to see your original wording. Choosing **MTA** can bring the name into a new platform sign. Choose **Mosaic** to go straight to your tiles.

## Edit a sign

On a wide screen the mosaic stays beside the editing tools. On a phone the tabs sit below the preview and stay in reach as you scroll. Use the toolbar under the artwork to switch mosaic looks, adjust sign lighting, copy a link or zoom in. The curved arrow beside **Copy link** resets the design. **Undo reset** brings the draft back until you edit it or open another design.

![Prince Street in Illustration with lettering and palette controls beside the preview](docs/screenshots/editor-wide.jpg)

<img src="docs/screenshots/editor-phone.jpg" width="255" alt="Prince Street on a phone with the lettering, frame, palette and weathering in view"> <img src="docs/screenshots/design-menu.jpg" width="255" alt="The MTA · Mosaic menu open with transit designs and both street sign cities"> <img src="docs/screenshots/materials-phone.jpg" width="255" alt="Materials on a phone with eight tile colors, lighting and painting controls">

Above a mosaic, select the station name or **Map** to see its platform on the [NYC map](#browse-the-nyc-map). Turn on **Full platform** to see more of the setting where a wider view is available. Changing the wall can change both the station and the available framing.

## Edit in full screen

Choose **Full screen** beside Zoom to fill the current tab. Your browser stays in its current window mode. The floating panel fits the sign’s controls and scrolls when it needs more space. **Hide controls** gives the preview more room while keeping the viewing tools handy. Use **Show controls** to edit again. Short landscape screens start with the panel folded.

<img src="docs/screenshots/fullscreen.jpg" width="614" alt="Prince Street in Realistic above a floating panel of design tools"> <img src="docs/screenshots/fullscreen-phone.jpg" width="178" alt="Prince Street in portrait with a scrollable editing panel at the bottom">

The design menu, **Library** and **Export** stay in the header. Open **Wall** in the floating panel to reach **NYC map** and **Full platform**. Choose **Exit full screen** or press Escape to return. If the design menu is open, Escape closes it first. Entering or leaving this view keeps your draft and the framing of your download.

![Map and Full platform controls for Prince St in the floating Wall panel](docs/screenshots/fullscreen-wall.jpg)

![A BART arrivals board in 3D above its platform and destination fields](docs/screenshots/fullscreen-arrivals.jpg)

## Choose a mosaic look

Under the preview, switch between **Illustration** and **Realistic**. Illustration keeps the light even so you can read the colors and joints. Realistic adds light reflected from the platform, glints across glazed tiles and, on some walls, softer focus behind the name. Both use the same 3D tiles. Switching keeps your lettering, paint, zoom and framing.

![Prince St and Steinway St, each shown in Illustration on the left and Realistic on the right at the same scale](docs/screenshots/mosaic-looks.jpg)

Each example starts with a suggested look. Prince St opens in Illustration and Steinway St opens in Realistic. Choose either look, including the one already highlighted, to keep it as you change walls and browse the station library or NYC map. **Reset** returns to the starting example and its suggested look.

At Prince St, compare the [reflection between the pendants](https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG) with the [view along the platform](https://commons.wikimedia.org/wiki/File:NYC_Subway_-_Prince_Street_Station_-_Sign.jpg). The streak breaks on the white tiles above the name. At Steinway St it crosses the glass letters themselves.

Under **Materials**, **Overhead light** controls the strength of the reflected strip where the station has one. Try **0%** or the usual **10%**. **Gloss** changes the surface and **Brightness** adjusts the whole design. Switching looks keeps those settings. **Restore palette and finish** resets them and keeps the chosen look.

To compare two crops, open **Steinway St · 34 Av left** and set **Overhead light** to **0%**. The dark band above the name still shows the glaze on each square. In **Export**, set **Wall margin** to zero and choose **Custom → Exact dimensions**. Start at 1,024 × 478, then change the height to 678. The extra space goes above and below the sign. The grain and reflections stay on the same tiles.

<img src="docs/screenshots/steinway-light.jpg" width="410" alt="Steinway Street with the overhead strip turned off in Materials"> <img src="docs/screenshots/steinway-light-678.jpg" width="410" alt="A taller 1,024 by 678 PNG preview of the same glazed tiles above the name">

## Change the lighting

For signs and vehicles, use the sun menu below the preview. Try **Station** (**Fog** in San Francisco Streets and **Overcast** in New York Streets), **Daylight**, **Golden hour**, **Night** or **Studio**. Each draft keeps its choice. The menu disappears in **Flat** mode.

![The same K Ingleside destination and crop in Station light, Daylight, Golden hour and Night. Daylight reflects the platform across the glass and Night leaves the illuminated letters bright.](docs/screenshots/lighting.jpg)

Choose PNG to keep the lighting, reflections and glow. The SVG preview on signs shows the editable vector artwork. Both formats use the same letter positions, including the segmented Breda display.

At Castro, the platform edge and rails reflect in the steel around the orange letters. On San Francisco street signs the older enamel catches narrow reflections, while the newer white backgrounds return more light toward the viewer. The [street sign field guide](https://www.fogcitytype.com/stories/sf-street-sign-field-guide) describes the transition to reflective sheeting. The strength of the reflections is illustrative.

## Choose a starting point

Choose **Library** in a transit editor to open the **Station library**. The **Designs** gallery starts with the type you’re editing. Choose **All designs** to search across agencies, or open **Collection** to browse a station or theme. Try **Powell Street** for Muni and BART, or **Original 28** for New York’s first subway stops. **Photo** opens the source for a design.

Turn on **Try my text** to preview your own name. The previews keep the original arrows and hardware. The count tells you when your lettering won’t fit some of the designs. Turn the control off to restore the originals. Stars save the original examples in **Favorites** on this browser.

![Powell Street collection with a Muni boarding wall and BART platform, lightbox and suspended signs](docs/screenshots/library.jpg)

For a more specific search, choose **Mosaic**, enter **Queens**, select **Arrows and exits** and pick the orange **M**. The train circles show weekday daytime service at the platform where the design is cataloged. An arrow can point to a different train. The other feature filters find two-line lettering, editable plaques, wall artwork and wider platform views.

<img src="docs/screenshots/designs.jpg" width="614" alt="Mosaic directions on Queens platforms served by the M, including three Steinway St exits"> <img src="docs/screenshots/gallery-phone.jpg" width="178" alt="The same search and train selection above the results on a phone">

**Clear filters** starts a fresh search. Enter **High St** to see the Brooklyn station first, ahead of matches like **42 St · High inlay**. To keep your own lettering while trying the different settings, search in **Wall** and move between results with the arrow keys.

<img src="docs/screenshots/search-library.jpg" width="416" alt="A High St search brings the Brooklyn designs to the top of the gallery"> <img src="docs/screenshots/search-walls.jpg" width="416" alt="The 2021 close-up selected among the High St walls">

Choose a card to edit it. Reopen the library to return to your place, or use **Back to editor** to leave without choosing. If you replace an edited mosaic, **Undo switch** above the fields restores the previous fields and tool, including unfinished text. Use it before the next edit. To keep a design across reloads, use **Copy link**.

![Undo switch above the station name after choosing Columbus Circle](docs/screenshots/undo.jpg)

## Browse the NYC map

Open **Station library → NYC map**. The map starts at 72 St on Broadway. Drag to pan and pinch or scroll to zoom. Select a station dot, its name or a list row to see the designs. The yellow outline marks the selected platform. On a phone, tap **List** for the matching stops. With a keyboard, press Down in the search field and use the arrow keys to explore the list.

Switch between **Diagram** and **Geographic** below the map. The lines, parks and shoreline move together while the selection and filters stay in place. Switch back during the transition to reverse it. With reduced motion enabled the layout changes immediately.

<img src="docs/screenshots/archive.jpg" width="410" alt="72 St on the 1, 2 and 3 in the diagram, beside the historic panel and its lettering adaptation"> <img src="docs/screenshots/archive-geographic.jpg" width="410" alt="The same 72 St designs with the lines following Broadway and the west side of Central Park">

On a wide screen, **List** and **Details** hide or show either side of the map. Close **List** to compare designs with more of the neighborhood in view. A yellow number shows how many filters are still active in the hidden list. Close **Details** to browse the stations. Select the bar below the map to reopen the current station’s designs.

<img src="docs/screenshots/archive-details.jpg" width="410" alt="A wider view of Midtown with just the 72 St designs open"> <img src="docs/screenshots/archive-list.jpg" width="410" alt="The same map with the station list open and the selected station below the map">

Use the expand button in the upper right to hide both panels. Press it again to restore your layout. On a phone, expanding the map also hides the search and filters. **Fit** shows all matching stations. The target below it centers the selected platform. **Key** explains train symbols, transfers and accessibility marks.

<img src="docs/screenshots/map-overview.jpg" width="410" alt="The expanded diagram with all routes in view"> <img src="docs/screenshots/map-overview-geo.jpg" width="410" alt="The same network following the actual coastline and routes">

Search for **Columbus Circle**. Each set of route circles beside the station name represents a platform group. The number alongside tells you how many designs it has. Switch between the blue and orange lines and the **1** to compare the IND tile captions with the earlier IRT work.

The white bar joins trains you can transfer between. A black circle shows where a train stops. Follow a colored line past a station without a circle to see which trains skip it. Open **Key** to check a symbol without leaving the station.

<img src="docs/screenshots/archive-phone.jpg" width="255" alt="Columbus Circle on a phone with three designs on the A C B D platform and five on the 1"> <img src="docs/screenshots/archive-phone-large.jpg" width="255" alt="The expanded phone map with the selected platform and design count in the bottom bar"> <img src="docs/screenshots/key-phone.jpg" width="255" alt="The map key over Columbus Circle with symbols for limited service, former stations and accessible service">

Search for **Wall Street** to compare two separate stations with that name. The map selects the Lexington Avenue stop with its two mosaics. Choose the **2 3** row for the other station or pick a train above the map to narrow the results. **Explore nearby** clears the search text and keeps the other filters and your view of the area. Gray stations fall outside your filters.

<img src="docs/screenshots/search-wall-st.jpg" width="620" alt="The two Wall St stations with the 4 and 5 stop selected and two mosaics beside the map">

Try **Filters → Opened in… → 1904** and choose **Heins & LaFarge**. The year belongs to the platform, even when a photo shows later work. The designers describe [tilework traditions](https://www.nytransitmuseum.org/wp-content/uploads/2019/12/Miles-of-TilesPreandPost_COMBINED.pdf) and the [origins of standardized signage](https://www.nytransitmuseum.org/vignelli/). Individual replacement tablets and modern signs can have different makers.

Use **All stations** to choose a collection, find stations **With designs** or see which ones are **Still to model**. **Closed** includes Old City Hall, Worth St, 18 St, 91 St and South Ferry. The [station index](STATIONS.md) lists the installations and gaps by borough.

**Compare photo** requests a photograph from the original host. **Source** opens the source page even if the host blocks the embedded image. **Edit** opens the design with the library’s rendering choice. Mosaics always open in 3D. Switching between **Designs** and **NYC map** keeps their searches separate.

The **Map** shortcut above a mosaic goes straight to its original platform, even after you rename it. It clears map filters to show the surrounding stations. If the wall has no known platform, the shortcut opens the map where you left it.

### Ride the subway through time

Select **History** below the map to start with the [28 stops of October 27, 1904](https://www.nytransitmuseum.org/subway-day/). Press **Play**, drag the car in either direction or tap a date on the track. Use the arrows beside Play or the keyboard arrow keys to move one step. The next step after opening day is December 1904. Each following year shows the network at year end. **Today** restores the service map. With the slider focused, Home and End jump to either end of the trip.

![Opening day on the diagram with 72 St selected, the original line through Midtown and a Gibbs Hi-V on the slider](docs/screenshots/history-opening.jpg)

Try **Grand Central** in 1917. Choose **Explore nearby**, zoom out once and step forward to 1918. The original route across Midtown gives way to [two north–south lines and the 42 St shuttle](https://www.nycsubway.org/wiki/IRT_H_System_Opens_(1918)). Switch between **Diagram** and **Geographic** at any point. **Fit** follows the changing network again after you pan or zoom.

<img src="docs/screenshots/history-1917.jpg" width="410" alt="1917 in Midtown with the original line turning across 42 St and the Penn Station shuttle"> <img src="docs/screenshots/history-1918.jpg" width="410" alt="The same view in 1918 with the two trunks joined by the gray crosstown shuttle">

Search for **World’s Fair** on today’s map. When no station matches on the selected date, the search offers the closest year with a match. Choose **View 1939 map** to find the [IND branch to the fairgrounds](https://www.nycsubway.org/wiki/IND_1939_Worlds_Fair_Line). Step to 1940 to watch it disappear, then back to 1939 to restore the selection. **Closed today** finds former stops that were open in the year you’re viewing.

<img src="docs/screenshots/history-search.jpg" width="255" alt="A World’s Fair search on today’s map offers the 1939 map"> <img src="docs/screenshots/history-fair.jpg" width="255" alt="The World’s Fair station and blue branch in 1939"> <img src="docs/screenshots/history-last.jpg" width="255" alt="The same area in December 1940 after the branch closed">

Turn a phone sideways to run the track beneath the map and station details. Expand the map to hide the panels. On short screens, open **Filters** to see the train choices.

<img src="docs/screenshots/history-slant.jpg" width="410" alt="1969 diagram on a landscape phone with the station panel open and an R40 Slant on the track"> <img src="docs/screenshots/history-steel.jpg" width="410" alt="1995 in the expanded geographic layout with an unstriped R46">

### Map sources and limits

The diagram draws on the [MTA system map](https://www.mta.info/map/5256). The geographic view combines [subway route shapes](https://www.mta.info/developers), a simplified [Census shoreline](src/archive/shore.ts) and [NYC park boundaries](https://data.cityofnewyork.us/City-Government/Parks-Properties/enfh-gkve). Parallel services run side by side so you can follow each train. Some platforms are offset to keep them individually selectable. Station Type uses a local copy of the data for browsing artwork. Check the MTA for [current service](https://www.mta.info/) and [elevator status](https://www.mta.info/elevator-escalator-status).

The [inventory](src/archive/inventory.ts) combines the [MTA station list](https://data.ny.gov/Transportation/MTA-Subway-Stations/39hk-dx4f) with opening dates from the four borough lists cited there. The December 2026 data covers 472 active stations with 475 platform groups in 424 complexes. West 4 St, 145 St on the IND and Queensboro Plaza each have two stop codes under one station ID. Coverage counts each active station once. Closed stops are separate. Route filters count weekday daytime stops, so an express passing through a local station does not count.

The [Transit Museum](https://www.nytransitmuseum.org/old-city-hall/) documents the first terminal. The former platform locations and years follow the station histories for [City Hall](https://en.wikipedia.org/wiki/City_Hall_station_(IRT_Lexington_Avenue_Line)), [Worth St](https://en.wikipedia.org/wiki/Worth_Street_station), [18 St](https://en.wikipedia.org/wiki/18th_Street_station_(IRT_Lexington_Avenue_Line)), [91 St](https://en.wikipedia.org/wiki/91st_Street_station_(IRT_Broadway–Seventh_Avenue_Line)) and [South Ferry](https://en.wikipedia.org/wiki/South_Ferry_loops). The outer loop reopened after Sandy. Its closing year is the end of that second period of passenger service.

**History** traces passenger lines using the [IRT](https://www.nycsubway.org/wiki/IRT_Division_Timeline), [BMT](https://nycsubway.org/wiki/BMT_Division_Timeline) and [IND](https://www.nycsubway.org/wiki/IND_Division_Timeline) chronologies and [period maps](https://www.nycsubway.org/wiki/Historical_Maps). Aboveground sections appear when they join the subway. Earlier independent elevated service is outside the timeline. The [dated sections](src/archive/history/sections.ts) include selected closures and reroutes, such as [the rebuilding of Stillwell Avenue](https://erausa.org/pdf/bulletin/2000s/2005/2005-06-bulletin.pdf#page=1). Former station locations and connecting curves are approximate. A year can miss a change that began and ended between December maps.

Open the [map key](docs/screenshots/history-key.jpg) for help reading a historical map. A dot means the platform was open. Names, colors and route filters follow today’s map for orientation. The designs can show later work. Station totals count distinct IDs in that reconstruction, so opening dates, transfers and service patterns can differ from contemporary timetables.

The car on the slider represents one design of the era. Several fleets ran together. References include the [Gibbs side elevation](https://commons.wikimedia.org/wiki/File:NYCS_IRT_Gibbbs_side_drawing.jpg), [BMT Standard](https://commons.wikimedia.org/wiki/File:NYTM_AB_Standard_Car_2204.jpg), [Arnines](https://www.nytransitmuseum.org/meet-the-arnines/), [R10](https://nycsubway.org/wiki/R-10_%28ACF%2C_1948%29) and [World’s Fair and Redbird paint schemes](https://www.nytransitmuseum.org/meet-the-birds/). Compare [the original handholds](https://www.nycsubway.org/perl/show?5193) with [the taller ones](https://www.nycsubway.org/perl/show?87197) on the R40 Slant. Later drawings use [R46 car 6244](https://www.nycsubway.org/perl/show?133068), the [R142](https://images.cf.nycsubway.org/images/cars/sheet-r142.jpg) and [R160](https://images.cf.nycsubway.org/images/cars/sheet-r160.jpg) diagrams, and the [MTA’s R211 photos](https://www.flickr.com/photos/mtaphotos/52738384132).

## Explore Lost New York

In **Station library → Collection**, choose **Lost New York**. The gallery pairs each illustration with its history and photo link. **Try my text** keeps the setting and changes the inscription. The twenty designs include surviving signs that point to places under their earlier names.

![The Lost New York collection with former station names, inlaid arrows and historic captions](docs/screenshots/lost.jpg)

Choose the same collection under **NYC map → All stations** to see where the signs belong. For a smaller set, try one of the three groups below.

- **Vanished names** includes eight designs. On the map, choose **Vanished names** and search for **Mott Avenue** to compare the [old Bronx tablet](https://www.nycsubway.org/perl/show?7911) and the [New York Central arrow](https://forgotten-ny.com/2020/04/new-york-central-mott-haven/). Both belong to today’s 149 St–Hostos station. Without a collection filter, the search also finds Far Rockaway–Mott Av in Queens.
- **Before Helvetica** includes seven period signs. Look for the raised TH and period in the [1949 view at 50 St](https://forgotten-ny.com/2016/06/50th-street-el-platform-1949/), the apostrophe on the [Bergen pillar](https://forgotten-ny.com/2014/07/bergen-street-cobble-hill-prospect-heights/) and the twin lamps at [61 St](https://forgotten-ny.com/2001/05/reliquaries-of-the-rails-more-subway-odds-and-ends-featuring-ancient-platform-lighting/).
- **Closed platforms** brings together the four abandoned stops from the first line and the old South Ferry loop.

![A search for the old name Mott Avenue paired with today’s 149 St–Hostos station](docs/screenshots/lost-archive.jpg)

Open **Before Helvetica → 50 St · West End**. In **Realistic**, the steelwork casts shadows across the bench. Switch to **Illustration** to see the wood grain in even light.

The [1949 enamel plate](https://forgotten-ny.com/wp-content/uploads/2016/06/50st.jpg) has broad serif letters. Select **Frame → Platform · Narrow enamel** for the condensed lettering on later pillar signs. The **Raise street suffixes** checkbox changes the ordinal independently.

![The 50th Street enamel plate set into the wooden windscreen above a bench](docs/screenshots/period.jpg)

These are editable interpretations of photographs. The three inlaid arrows point left as photographed, including [To Hudson Tubes](https://tribecacitizen.com/2018/01/10/nosy-neighbor-what-are-the-hudson-tubes/). The **Directions** tab adds separate strips. [Continental Avenue](https://forgotten-ny.com/2024/07/continental-avenue/) wraps two editable fields into five rows on the center pillar. On the [Lexington Avenue pier](https://www.nytransitmuseum.org/vignelli/), a stencil cuts the digits. Change **Wall → Plaque lettering** to replace LEX. on the small avenue plate. That plate stays with the wall when you export. The small lettering on the trains and overhead boards is part of the background. Wider frames repeat some of the scenery.

Look for the brush curves on the two glazed blocks at [23 St](https://forgotten-ny.com/wp-content/gallery/subway-style-23rd-st-lexington/23b.jpg) and the worn edges around the [West 4 St number](https://forgotten-ny.com/2021/05/4th-street-sign/). The sign stays sharp against the more distant train. Choose **PNG** to keep the lighting and soft focus, or **SVG** for individual colored shapes.

![Six 3D platform views in Realistic showing the Woodside lamps, West 4 St number, Continental Avenue, painted 23, Bergen and the Lexington Avenue stairway](docs/screenshots/period-platforms.jpg)

## Follow the original 28 stops

In **Station library → Collection → Original 28**, follow the [1904 IRT](https://www.nytransitmuseum.org/subway-day/) from City Hall up the East Side, across 42nd Street and up Broadway to 145th Street. Each card keeps its stop number even when you filter the list. **Try my text** also works on this route.

![The opening route in order, beginning with Old City Hall, Brooklyn Bridge and Worth St](docs/screenshots/original-28.jpg)

Choose **33 St**. In **Wall**, put up to four letters or numbers on the eagle’s shield. Clear **Plaque lettering** to get the station number back. In **Design**, **Raise street suffixes** puts the RD above the baseline with an underline. Changing the plaque keeps your brush strokes. Changing the lettering cuts new pieces.

![Eagles flanking 33rd Street with the plaque lettering control below the wall](docs/screenshots/eagle.jpg)

The route is from opening day. The editable illustrations use photographs from several decades. The [station survey](https://www.nycsubway.org/wiki/Architectural_Designs_for_New_York%27s_First_Subway_%28Framberger%29) helps identify colors in monochrome views. The [landmarks report](https://s-media.nyc.gov/agencies/lpc/lp/1096.pdf) describes the eagles, ships and seals. Some layouts adapt these details to fit a name. The Columbus Circle collection has three settings for the green glass name on the 1 line and a separate [faience tablet](https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg). The [Grand Central shuttle](https://www.nycsubway.org/perl/show?88712) has an interpreted GC marker. At [125 St](https://commons.wikimedia.org/wiki/File:125TH_STREET_ELEVATED_TRAIN_PLATFORM_-_NARA_-_548254.jpg) the line goes outdoors, where the illustrated sign follows a later enamel board and railing.

## Follow the Canarsie Line

Open **Station library → Collection → Canarsie Line** or choose it on the NYC map. It covers the 17 stops from Eighth Avenue to Bushwick–Aberdeen. Look for the [teal 8](https://commons.wikimedia.org/wiki/File:8th_Avenue_Station_003.jpg), the [U between diamonds](https://commons.wikimedia.org/wiki/File:14th_Street_Union_Square_BMT_Canarsie_004.jpg) and the [Bedford B](https://commons.wikimedia.org/wiki/File:Bedford_Av_wall_vc.jpg). Edit a single character or enter a name to widen the center panel.

![The Canarsie collection showing trackside initials, station names and the 1 Av exit arrow](docs/screenshots/canarsie.jpg)

At Lorimer Street compare the [name tablet](https://commons.wikimedia.org/wiki/File:Lorimer_Street_BMT_IMG_9156.JPG) with the [Crosstown transfer](https://commons.wikimedia.org/wiki/File:Lorimer_Street_BMT_Canarsie_Mosaic_to_IND_Crosstown.jpg). **Directions** edits those black and white squares. At DeKalb Avenue the arrows are part of the mosaic itself. Choose **Design → Frame** to reverse one.

Compare the [Montrose lettering](https://commons.wikimedia.org/wiki/File:Montrose_Avenue_Mosaic_Tile_005.jpg) with the [initial in the upper band](https://commons.wikimedia.org/wiki/File:Montrose_Av_mosaic_vc.jpg). **Wall → Plaque lettering** changes the initial separately. In [close-up](https://commons.wikimedia.org/wiki/File:Montrose_Avenue_Mosaic_Tile_008.jpg), two turquoise triangles flank the lower point of the blue shield. Choose **Full platform** to see the next shield and the navy course above the floor. The [Bushwick pillar](https://commons.wikimedia.org/wiki/File:Bushwick-Aberdeen_Mosaic_Pillar-3.JPG) has a narrower alphabet than the two-line wall tablet. The platform around it is illustrative. [Leo Shirky’s walk along the line](https://secretsofthesubway.com/2020/08/19/l-bmt-canarsie-line/) shows how the frieze, name tablets and smaller exits vary within a stop.

## Follow Queens Boulevard

At Grand Av–Newtown, compare the [left arrow to 54th Avenue](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg) with the [right arrow](https://commons.wikimedia.org/wiki/File:Grand_Avenue_Newtown_Mosaic_Tile_002.jpg). Both tablets have a hundred columns of glass across the black field. The second line drops from twelve pieces to ten, but each stem is still two pieces wide. In **Grand Av · Name tablet** a [strip of residue](https://commons.wikimedia.org/wiki/File:Grand_Avenue_Newtown_Mosaic_Tile_001.jpg) crosses the glass. You can still paint each piece beneath it. Change the wall or uncheck **Include surrounding wall** to remove the strip. The [stepped band](https://commons.wikimedia.org/wiki/File:Grand_Av_Newtown_td_%282019-11-02%29_01.jpg) shows the same lettering catching the light halfway down the first line. Switch to **Illustration** to see the upper row out of shadow.

Both Broadway exits fit in twelve tiles. In **Full platform**, compare the [single word GRAND above the posters](https://commons.wikimedia.org/wiki/File:Grand_Avenue-Newtown_-_Manhattan_Bound_Platform.jpg) with the [right arrow above the wooden bench](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Grand_Avenue-Newton_Northbound_Platform.jpg).

Choose **Queens Boulevard** under **Collection** or **NYC map → All stations**. At **46 St**, the [left arrow to 48th Street](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_46th_Street_Mosaic.jpg) and the [right arrow to the same street](https://www.nycsubway.org/perl/show?130052) share the same nine squares. Try the [name alone](https://commons.wikimedia.org/wiki/File:46th_Street_Station_Mosaic_Tile_001.jpg) to see the raised TH, the small step at the foot of the 4 and the staggered brick above the violet stripe.

Search for **46 St** in the station library to see all eight examples together. Use the same search in **Wall** to move a design to another part of the platform. A wall change keeps the exit lettering, arrow and any missing tiles.

![46 St on the Queens Boulevard map with both directions to 48th Street](docs/screenshots/queens-archive.jpg)

<img src="docs/screenshots/queens-library.jpg" width="410" alt="Eight 46 St library examples with complete, missing and shifted captions"> <img src="docs/screenshots/queens-walls.jpg" width="410" alt="A search for 46 St in Wall with the 46th Street exit selected">

Open **46 St · Patched exit** and choose **Directions → Exit tiles → Centered** to fill the [two missing squares](https://commons.wikimedia.org/wiki/File:46th_Street_Station_Mosaic_Tile_003.jpg). Point the arrow left to try the position [over the bench](https://commons.wikimedia.org/wiki/File:46th_St_IND_td_(2022-10-03)_07.jpg) or [one tile farther left in 2003](https://www.nycsubway.org/perl/show?27769). These choices appear for a single 46TH ST destination in the **Queens Boulevard** frame. Changing the destination restores the complete strip.

<img src="docs/screenshots/queens-arrow.jpg" width="410" alt="46 St with bare mortar between the 6 and the T and the Exit tiles menu in Directions"> <img src="docs/screenshots/queens-bench.jpg" width="410" alt="Six seats and a black service pipe beside the left-facing 46th Street arrow">

Compare **46 St · 46 St left** with **46 St · Bench in 2007**. The [earlier view](https://commons.wikimedia.org/wiki/File:46th_Street_Station_by_David_Shankbone.jpg) shows the pale pipe and low strips across the seat. Edit the station name to change the smaller lettering behind the pipe. The posters are drawn studies of the pale cutouts in 2007 and the [blue map and pink strip in 2022](https://commons.wikimedia.org/wiki/File:46th_St_IND_td_(2022-10-03)_05.jpg). Turn off **Include surrounding wall** in **Export** to keep only the tablet, directions and any artwork.

Search for **Steinway St**. In [34 Av right](https://commons.wikimedia.org/wiki/File:Steinway_Street_Station_Mosaic_Tile_001.jpg) the conductor’s striped 8-Car R160 board sits just above the name. Compare the [left arrow](https://commons.wikimedia.org/wiki/File:Steinway_Street_Station_Mosaic_Tile_002.jpg) on the other wall. Choose **Design → Frame → Steinway Street** to try the fitted capitals on a different name.

<img src="docs/screenshots/steinway-board.jpg" width="410" alt="The striped 8-Car R160 board above STEINWAY ST with the right arrow below"> <img src="docs/screenshots/steinway-platform.jpg" width="410" alt="The left arrow in the 2009 view with One tile right selected in Directions">

Open **Steinway St · 2009 platform**. Use **Directions → Exit tiles** to move the left arrow one square between the [1998](https://www.nycsubway.org/perl/show?1057) and [2009](https://www.nycsubway.org/perl/show?107681) positions. In **Wall**, switch to **1998 vault** to see the wider gap before the smaller names. Edit the main name and those two change with it. **1999 repair** shows [eleven columns of lighter tile](https://www.nycsubway.org/perl/show?1058) cutting through both black edges of the band.

**Design → Frame** includes both the large name tablet and the small captions repeated along IND walls. At [Queens Plaza](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Queens_Plaza_Tile_Caption.jpg), each letter is separated by a blank square. At [Elmhurst Avenue](https://commons.wikimedia.org/wiki/File:Elmhurst_Avenue_-_City_Hospital_Mosaic-2.jpg) the [hospital stencil](https://forgotten-ny.com/2015/12/elmhurst-hospital-subway-sign/) belongs to the wall beside the Britton Avenue exit. Choose the other Elmhurst wall for plain tile there.

Compare the [small two-line 7 Av plaque](https://commons.wikimedia.org/wiki/File:7th_Avenue_53rd_Street_Station_001.jpg) with Fifth Avenue’s [pale lower wall](https://commons.wikimedia.org/wiki/File:5th_Avenue_-_53rd_Street_Station_002.jpg) and [red upper wall](https://commons.wikimedia.org/wiki/File:5th_Av–53rd_St_IND_td_%282018-08-16%29_15.jpg). **Mixed-case ribbon** turns the same uppercase input into title case. Each letter gets a glazed tile cut to its width.

At [Jamaica–179 St](https://forgotten-ny.com/2025/07/passionist-retreat-house-sign/) the concourse arrow and letters share one plum field. Zoom in to see the [smaller white glass](https://forgotten-ny.com/wp-content/uploads/2025/07/monastery1.jpg) inside the twenty rows of purple pieces. Use **Design → Frame** to reverse the arrow. The model extends the letter shapes visible in the photograph to the other capitals. Numerals and punctuation use the IND cuts. The [platform version](https://forgotten-ny.com/wp-content/gallery/179/P1310424.jpg) places a single editable number beneath the crossing ribbons.

Earlier shared designs keep their original letter spacing and tile numbering so the brush still colors the same piece. Select **Wide spacing** for that layout.

## Find the IND mezzanine arrows

Choose **IND mezzanines** in the station library or on the NYC map. At [65 St](https://commons.wikimedia.org/wiki/File:Manhattan_%26_Brooklyn_Mosaic_at_65th_Street_Queens_Blvd-2.jpg), four rows of glass spell AND beside the six-row BROOKLYN. On the [other panel](https://www.nycsubway.org/perl/show?1015), AND ends the first line. Searching the library for **Brooklyn** finds the arrow. The map lists the installation at 65 St in Queens.

<img src="docs/screenshots/mezzanine-library.jpg" width="410" alt="Three Steinway stair views above the 65 St and Woodhaven arrows"> <img src="docs/screenshots/court-archive.jpg" width="410" alt="Court Square on the map with two of the five IND mezzanine designs">

Compare [MANHATTAN AND BROOKLYN at Steinway](https://www.nycsubway.org/perl/show?130079) with the same words at 65 St. Both inscriptions fit twelve wall squares. At Steinway, the two Ts share a stroke across the top.

<img src="docs/screenshots/steinway-manhattan.jpg" width="410" alt="Steinway’s left arrow beside the grille, with both lines editable"> <img src="docs/screenshots/steinway-stairs.jpg" width="410" alt="JAMAICA above a staircase, with the Steinway choices under Wall">

Open [Steinway St · Jamaica](https://www.nycsubway.org/perl/show?130080) and try **Paint single tiles**. In **Wall**, search for **Steinway** and switch between **Jamaica close-up** and **Jamaica stairwell**. The wide view includes the diagonal course beside the stairs, the rail fixed to the wall and the painted post out on the landing. A [second staircase](https://www.nycsubway.org/perl/show?161452) helped establish their relative heights. The posters, unseen edge of the grille and lower steps are illustrative.

In **Export**, clear **Include surrounding wall** to keep just the glass and your paint.

<img src="docs/screenshots/steinway-export.jpg" width="560" alt="The export preview retains the yellow and turquoise pieces in the J with the stairs removed">

The [Woodhaven arrow](https://www.flickr.com/photos/paul_lowry/54163796303/) shares the top line with two streets. Edit the subtitle to fill the width below it. At [Greenpoint Avenue](https://commons.wikimedia.org/wiki/File:Greenpoint_Av_mezzanine_vc.jpg), move **Materials → Overhead light** to see the twin tubes and their reflections change together.

<img src="docs/screenshots/woodhaven-blvd.jpg" width="410" alt="Two editable lines and an inline arrow under the stairs at Woodhaven"> <img src="docs/screenshots/greenpoint-lights.jpg" width="410" alt="Greenpoint Avenue crossover with two fluorescent tubes above BROOKLYN">

Look down from the [escalator at Court Square](https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_23_-_IND_Crosstown_Mezzanine,_IRT_Transfer.jpg) to see two 45th Road tablets facing each other. In **Ramp to the 7**, the [black stripe](https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_22_-_IND_Crosstown_Mezzanine.jpg) rises three tiles, then one. **Across the ramp** combines the [right arrow](https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_20_-_IND_Crosstown_Mezzanine.jpg) with the [other handrail](https://commons.wikimedia.org/wiki/File:Court_Sq_Subway_td_(2019-04-16)_19_-_IND_Crosstown_Mezzanine.jpg). Both turns on that wall are two tiles high.

![Court Square ramp with a left arrow and the Wall choices filtered to Court Sq](docs/screenshots/court-walls.jpg)

Use **Wall** to change the setting while keeping your lettering. **Design → Frame** changes the arrow itself. Use **Realistic** to see warm and cool reflections on the white tile, or **Illustration** to compare the tile colors in even light.

## Compare Crosstown platforms

Choose **Crosstown Line** in the station library or on the NYC map. The collection follows the original line from Court Square to Fulton Street. At Greenpoint Avenue, compare the [name above the wooden bench](https://www.nycsubway.org/perl/show?97213) with the [exit to India Street](https://commons.wikimedia.org/wiki/File:IND_Crosstown_Greenpoint_Avenue_Mosaic.jpg). Open **Short caption** to edit GREENPT itself. At Bedford–Nostrand, each street gets its own nameplate [across the tracks](https://www.nycsubway.org/perl/show?881).

<img src="docs/screenshots/greenpoint-platforms.jpg" width="410" alt="Seven Greenpoint studies, from the short GREENPT to the Brooklyn arrow"> <img src="docs/screenshots/bedford-archive.jpg" width="410" alt="The two names paired with Bedford-Nostrand Avs on the map">

Try a two-line name at [Myrtle–Willoughby](https://commons.wikimedia.org/wiki/File:IND_Crosstown_Myrtle-Willoughby_Avenues_Mosaic.jpg). A final hyphen hangs to the right of the centered first line. At Clinton–Washington, use **Wall** to compare the [school directory in 1999](https://www.nycsubway.org/perl/show?899) with [the bench bay](https://commons.wikimedia.org/wiki/File:Clinton_Washington_Crosstown_2_vc.jpg). The directory, small names flanking a large tablet and empty poster boards belong to the wall. Hiding the wall leaves your lettering and directions.

<img src="docs/screenshots/myrtle-design.jpg" width="410" alt="Two rows of green glass above the Willoughby Avenue arrow"> <img src="docs/screenshots/clinton-walls.jpg" width="410" alt="School names and arrows above the bench at Clinton–Washington">

Search the library for **BRODAWAY** to find [two transposed letters](https://commons.wikimedia.org/wiki/File:Broadway_Brodaway_IND_Crosstown.jpg). Only one caption has them. At [Fulton Street](https://commons.wikimedia.org/wiki/File:Fulton_Street_Southbound_IND_Crosstown_Line_Platform,_December_2025.jpg), choose **Low exit**. Move **Materials → Overhead light** to watch the white and blue reflections cross the top of the lettering. **Gloss** controls how strongly they catch on the glass.

![Fulton Street under a white lamp and a blue reflection at 10 percent overhead light](docs/screenshots/fulton-lights.jpg)

## Follow the Concourse Line

Open **Collection → Concourse Line**. Start on the [lower level at 145 St](https://commons.wikimedia.org/wiki/File:145th_Street_Southbound_IND_Concourse_Line_Platform,_December_2026.jpg). Look across the tracks for the repeated three-tile number. At 161 St the [platform name](https://commons.wikimedia.org/wiki/File:161st_St_Yankee_Stadium_td_%282019-01-24%29_15_-_IND.jpg) includes River Avenue. The smaller brown mosaics direct passengers to the trains and the street. Their letters stand six pieces high, with a smaller TO above the arrow.

![Concourse Line library with the platform names, the short 155 caption and the three 161 St stairway mosaics](docs/screenshots/bronx.jpg)

At **167 St**, compare the [McClellan Street exit](https://commons.wikimedia.org/wiki/File:Reopening_of_167_St_on_the_B,_D_lines_(46701858951).jpg) with the [six-seat bench](https://commons.wikimedia.org/wiki/File:Reopening_of_167_St_on_the_B,_D_lines_(46701858381).jpg). The orange band steps down beside the small 167 on one wall and runs straight above the seats on the other. In **Wall**, search for **167 St** and choose [Stepped band in 1999](https://www.nycsubway.org/perl/show?835). Enter up to four characters in **Plaque lettering** to change both small numbers. **Design** and **Directions** still control the name and exit separately.

<img src="docs/screenshots/concourse-bench.jpg" width="410" alt="The six-seat bench below the 167 St tablet, with four choices of wall"> <img src="docs/screenshots/concourse-plaques.jpg" width="410" alt="Example edit with NYC1 on both sides of 167 St at different heights under the stepped band">

At **170 St**, the [171st Street exit](https://www.nycsubway.org/perl/show?841) points left. The [170th Street exit](https://commons.wikimedia.org/wiki/File:IND_170th_Street_Mosaic.jpg) points right. Count the upright white tiles between the two square corners above the name. Thirty fit across the dark field. On the [wall under the vault](https://www.nycsubway.org/perl/show?90168), look for a second, smaller 170 and the reflections on either side of the name.

![The 170 St tablet with the left arrow to 171st Street and its Directions controls](docs/screenshots/concourse-arrow.jpg)

At the same station, compare the white frame around the name with the [orange double arrow](https://commons.wikimedia.org/wiki/File:170th_Street_Station_02.jpg) on the stairs. Choose **Design → Frame** to point the stairway arrow left, right or both ways. The double arrow uses larger pieces and fills four courses of brick. **Materials → Gloss** controls how the individual pieces reflect light.

In **NYC map → All stations → Concourse Line**, select **174-175 Sts**. Both names stay on the platform tablet. The black squares below point to different streets. Scroll down to compare the [east side](https://commons.wikimedia.org/wiki/File:174th–175th_Streets_IND_Concourse;_East_Side_Mosaic.jpg) and [west side](https://commons.wikimedia.org/wiki/File:174th–175th_Streets_IND_Concourse;_West_Side_Mosaic.jpg) of the Grand Concourse. In these views the amber stripe touches the east side sign. Plain white tile surrounds the west side sign.

<img src="docs/screenshots/stairway.jpg" width="410" alt="170 St double arrow set into four courses of white brick with the glass finish controls open">
<img src="docs/screenshots/concourse.jpg" width="410" alt="174-175 Sts on the map with opposite arrows for the two exits">

## Follow Eighth Avenue

In **Station library → Collection → Eighth Avenue**, start with the [little 207](https://www.nycsubway.org/perl/show?115475) on white tile at Inwood. Follow the line downtown to the [recess at 190 St](https://commons.wikimedia.org/wiki/File:190th_Street_IND_Eighth_Avenue_1.JPG). Search for **190 St** under **Wall** to try the [Overlook Terrace setting](https://commons.wikimedia.org/wiki/File:190th_Street_IND_Eighth_Avenue_3.JPG). Change **Plaque lettering** to update just the numbers over the doors.

<img src="docs/screenshots/eighth-library.jpg" width="410" alt="The north end of the Eighth Avenue collection, starting with the two 207s"> <img src="docs/screenshots/overlook-wall.jpg" width="410" alt="190 between arched recesses and two matching wall choices">

Compare [163 Street and Amsterdam Avenue](https://commons.wikimedia.org/wiki/File:163rd_Street_Amsterdam_Avenue_Mosaic_Tile.jpg) with [110 Street and Cathedral Parkway](https://commons.wikimedia.org/wiki/File:110th_Street_Cathedral_Parkway_Mosaic_Tile.jpg). On these tablets the street stands twelve pieces high and the second line stands nine. **Try my text** measures both alphabets when it splits a name. In the editor, **Balance lines** switches to equal heights.

![Editable two-line 163rd Street tablet and the row of grilles above it](docs/screenshots/amsterdam.jpg)

Choose **NYC map → All stations → Eighth Avenue → 42 St**. The [original number](https://www.nycsubway.org/perl/show?784) fits on two black tiles. The later white figures [interrupt the band](https://www.nycsubway.org/perl/show?50296) at different heights. Compare the arrows [side by side](https://www.nycsubway.org/perl/show?772) and [stacked](https://www.nycsubway.org/perl/show?95451) on the closed lower platform. Both destinations are editable in **Directions**.

<img src="docs/screenshots/eighth-42.jpg" width="410" alt="42 St and the first two platform treatments beside the map"> <img src="docs/screenshots/lower-42.jpg" width="410" alt="Two exits on five upright tiles beneath 42nd Street">

At [23 St](https://commons.wikimedia.org/wiki/File:23rd_St_IND_Eighth_Av_td_%282019-11-15%29_05.jpg) and [14 St](https://commons.wikimedia.org/wiki/File:14th_St–8th_Av_td_%282018-08-16%29_04_-_Mezzanine.jpg), look just below the tablet for a miniature of the sign. Change the name and the little copy follows. It belongs to the wall, so turning off **Include surrounding wall** leaves it out of the export.

## Compare the two levels at West 4 St

In **Station library → Collection → West 4 St · Washington Square**, open **Lower step**. Follow the dark green edge in the [photograph](https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_025.jpg). The top rises four squares before the bottom. Edit WEST 4 to change the name across the wall. When two names would meet, only the center one remains.

![Lower level of West 4 Street with a rise in the green band above the name and Overhead light at 10%](docs/screenshots/west-fourth-step.jpg)

Search for **West 4** under **Wall**. The [upper recess](https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_007.jpg) has ten white squares across its back and two separate patches of missing tile. The [lower recess in 2018](https://commons.wikimedia.org/wiki/File:West_4th_St_td_%282018-03-22%29_03.jpg) has eight squares and a signal cabinet. The patches reflect the condition on the date of each photograph.

<img src="docs/screenshots/west-fourth-upper.jpg" width="410" alt="Upper recess with exposed mortar and the matching Wall choices"> <img src="docs/screenshots/west-fourth-phone.jpg" width="410" alt="Lower recess in a phone wallpaper with the signal post and rails visible">

In **Upper recess** or **Lower recess**, turn on **Full platform** to see both rails. Try **Export → Wallpaper → Phone** for a taller view of the recess. The track depth is an estimate from [views along the platform](https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_013.jpg). Choose **Plain tile** to keep the lettering on a simple wall. In **Export → Mosaic**, turn off **Include surrounding wall** for the lettering on its own.

![Exporting the West 4 lower recess with the near rail inside the picture at one tile of wall margin](docs/screenshots/tracks-export.jpg)

Open **Across the platform** to stand farther back on the lower level. In the [July 2018 photograph](https://commons.wikimedia.org/wiki/File:West_4_Street_NYC_Subway.jpg), the next WEST 4 begins 21 squares to the left and 20 to the right. The right one rises with the stripe. The yellow edge hides the rails. A [closer view of the paving](https://commons.wikimedia.org/wiki/File:W4_wall_corrosion.jpg) shows how the rows of raised dots alternate.

![West 4 St collection with close views of the lower wall and the wider platform between two columns](docs/screenshots/west-platform-library.jpg)

Change **Wall → Plaque lettering** to edit W4 on the left column. Clear **Full platform** to keep that plate and the stepped band in a tighter crop. The posts move apart for a wide tablet. When you choose a taller tablet the camera keeps its height above the paving.

<img src="docs/screenshots/west-platform.jpg" width="410" alt="Both columns, the tiled recess and the Wall controls with the W4 plaque field"> <img src="docs/screenshots/west-platform-export.jpg" width="410" alt="The export proof includes the yellow platform edge and paving under both columns">

## Compare the Spring Street tablets

Choose **Station library → Collection → Spring St · Sixth Avenue**. The **South end · Original** and **North end · Replacement** sit in the same C and E station. Compare the [fourteen pieces down the I](https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_002.jpg) with the [eleven in the lighter panel](https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_006.jpg) at the former Prince Street exit. **Downtown in 2018** shows [the leg of the R following the diagonal](https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_%282018-11-07%29_09.jpg). The [IRT mosaic at Lafayette Street](https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_007.jpg) belongs to a different station on the 6.

![Spring Street collection showing the original and replacement lettering side by side](docs/screenshots/spring-library.jpg)

Open **Vandam in 2007**. White squares fill [three gaps on the left and the tip of the exit arrow](https://www.nycsubway.org/perl/show?73011). Type SPRING in **Wall → Plaque lettering** to restore the three letters. Clear it to bring the repairs back. **Directions → Exit tiles → Complete arrow** restores the point independently.

At the underpass, the arrow and its destination share a sheet of blue glass. Edit the words in **Design**. Use **Frame** to switch between the [right arrow to uptown trains](https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_%282018-11-15%29_19_-_Uptown_Trains.jpg) and the [left arrow to downtown trains](https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_%282018-11-15%29_28_-_Downtown_Trains.jpg). The little SPRING above either arrow belongs to the wall.

<img src="docs/screenshots/spring-repair.jpg" width="410" alt="Vandam Street exit with a white tile instead of the arrow point"> <img src="docs/screenshots/spring-uptown.jpg" width="410" alt="Uptown trains arrow below six editable SPRING tiles">

Search for **underpass** in the library and choose **Platform underpass**. The [bench and railing](https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_%282018-11-15%29_17_-_Underpass.jpg) stand in front of the stairs to uptown trains. Nine white tiles separate the [original name and the destination](https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_%282018-11-05%29_04_-_Underpass.jpg). Try **Wall → Plaque lettering** to change the street name on the large tablet, the arrow beneath it and both small plaques. The opposite landing under **Downtown trains** is an estimate based on the [reverse view of the stairs](https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_%282018-11-15%29_22_-_Underpass.jpg).

![Underpass search results for the two arrows and the wider view](docs/screenshots/platform-library.jpg)

Clear **Full platform** to frame the destination again. This choice travels with a copied link and applies to exports that include the wall. Switching walls resets the framing. Your painted pieces stay on the lettering.

![The Spring Street underpass and its bench with Full platform view selected](docs/screenshots/spring-platform.jpg)

In **Twin lights**, lower **Materials → Overhead light** to zero to see the blue band without the [diagonal reflections](https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_%282018-11-05%29_03.jpg). To see more of the station, try **Gate in 2009 → Export → Wallpaper → Phone**. The threshold and the floor beyond it extend the [photographed entrance](https://www.nycsubway.org/perl/show?99850). The depth is an estimate.

![Spring Street tablet below two reflected fixtures with Overhead light at ten percent](docs/screenshots/spring-lights.jpg)

## Find the hidden letters at Canal Street

Choose **Station library → Collection → Canal St · Sixth Avenue** for the A, C and E. In [Blue frame](https://commons.wikimedia.org/wiki/File:Canal_Street_Mosaic_Tile_001.jpg), a row of white tiles separates the name from the blue stripe. In [Between the tracks](https://commons.wikimedia.org/wiki/File:IND_Eighth_Canal_Street_Mosaic_Name_Tablet.jpg), the black border meets the stripe and the opening in the C grows from three glass squares to four.

![Canal Street collection with the two name tablets, the UPTOWN sign and the stepped blue stripe](docs/screenshots/canal-library.jpg)

In **Between the tracks**, select **Full platform**. Look through the gaps on either side of the sign to see the [opposite platform](https://www.nycsubway.org/perl/show?744). Count the [three white rows above the name](https://www.nycsubway.org/perl/show?97398). Switch to [Striped board in 2007](https://www.nycsubway.org/perl/show?78009) for a fourth row and a striped board closer to the base of the wall. In **Export**, clear **Include surrounding wall** to download just the tablet on a transparent background.

<img src="docs/screenshots/canal-platform.jpg" width="410" alt="Tile partition between the tracks with the opposite platform visible on either side"> <img src="docs/screenshots/canal-striped-export.jpg" width="410" alt="Export preview of the 2007 wall with four rows above the name and a striped board across the piers">

Try **Full platform** on [Uptown](https://www.nycsubway.org/perl/show?122210). Seven white tiles separate the UPTOWN tablet from the granite below it. The floor depth is an estimate and the skyline on the display is an illustration.

On the local track wall, the bottom of the stripe [steps down four squares before the top](https://www.nycsubway.org/perl/show?742). Look for the older, heavier lettering under the white tile in [Open joint in 2011](https://www.nycsubway.org/perl/show?119031) and [Two layers in 2013](https://www.nycsubway.org/perl/show?140376). Type BOWERY on one line in **Design**. The last three letters appear one row lower in the opening. Keep the wall in the export to include both layers.

![Two BOWERY captions flank the exposed letters ERY in the older wall](docs/screenshots/canal-bowery.jpg)

## Follow the renovations at Chambers Street and World Trade Center

Choose **Station library → Collection → Chambers St · World Trade Center**. The three CHAMBERS captions belong to the A and C. The H AND M signs and the passage to St Pauls Church belong to the E side of the complex.

![The three Chambers Street captions and the 1971 World Trade Center wall](docs/screenshots/chambers-library.jpg)

On [Platform lights](https://commons.wikimedia.org/wiki/File:Chambers_Street_Station_003.jpg), select **Full platform** and compare the crossbars of the H in successive names. On [Red reflection](https://commons.wikimedia.org/wiki/File:R179_C_Train_011.jpg), count four squares between the two steps in the purple band, then look for a streak of red on the metal post. [Ten cars in 1998](https://www.nycsubway.org/perl/show?747) shows the pale joints soon after the tile was installed.

In [H and M in 1971](https://www.nycsubway.org/perl/show?5673), the Hudson and Manhattan Railroad takes just three squares. Type **PARK AND PLACE** to keep AND on one tile. SAND still takes four. Choose **Full platform** to reveal the yellow recess and [column plates](https://www.nycsubway.org/perl/show?2056). Change **Plaque lettering** to WTC without changing the name on the wall.

![The E platform with CHMBRS on the columns, H AND M on the wall and the Plaque lettering control](docs/screenshots/hudson-columns.jpg)

By [December 1997](https://www.nycsubway.org/perl/show?759), only one of the neighboring captions remains legible. In [Retiling in 1998](https://www.nycsubway.org/perl/show?761), compare the joints on either side of the repair. We moved the utility box just left of the inscription to leave the H visible.

The [September 1998](https://www.nycsubway.org/perl/show?760) and [April 1999](https://www.nycsubway.org/perl/show?813) passage photos show the same ST PAULS CHURCH arrow. Where a red patch was visible in September, an eye fills a space three tiles wide and two high. The two eyes are original interpretations of [*Oculus* by Kristin Jones and Andrew Ginzel](https://www.mta.info/agency/arts-design/collection/oculus). The thin wire in the earlier view stops at the edges of the lettering. Platform depth and areas outside the photos are estimates.

<img src="docs/screenshots/chambers-retile.jpg" width="300" alt="1998 utility box, old dark grout and new white tile on the E platform"> <img src="docs/screenshots/chambers-eyes-phone.jpg" width="300" alt="Left arrow beneath ST PAULS CHURCH with the two eyes in the 1999 passage">

## Compare Broadway–Nassau and Fulton Street

Choose **Station library → Collection → Fulton St · Broadway–Nassau** for the A and C in Manhattan. **Fulton St · Crosstown** opens the G stop in Brooklyn.

![The Broadway–Nassau and Fulton St captions grouped in one collection](docs/screenshots/broadway-library.jpg)

Look for BWAY and NASSAU in the [1990 train shadow](https://www.nycsubway.org/perl/show?108105). The names are fifteen white squares apart at the [1999 corner](https://www.nycsubway.org/perl/show?733) and sixteen apart on the [2009 long wall](https://www.nycsubway.org/perl/show?98431). Try BEDFORD and NOSTRAND in **Left caption** and **Right caption**. Remove the right caption to use a single name.

![An example edit spelling BEDFORD and NOSTRAND on the two sides of the 1999 gap](docs/screenshots/broadway-pair.jpg)

In [August 2010](https://www.nycsubway.org/perl/show?114078), two black squares spell ST after FULTON. Follow the red reflection from a C train into the band above the name. The [December photo](https://www.nycsubway.org/perl/show?116078) shows FULTON on its own. In the [2015 view](https://commons.wikimedia.org/wiki/File:Fulton_St_wall_vc.jpg), the vertical joints bend with the tunnel. On the flat [2019 partition](https://commons.wikimedia.org/wiki/File:Fulton_Street_(49038688513).jpg), the names start 21 squares apart. Type PARK PL to change all five. Names wider than 20 squares appear only once.

![Five FULTON captions above the red and white safety stripes, with the middle one beside the recess](docs/screenshots/fulton-stripes.jpg)

Zoom in on the [2024 close-up](https://commons.wikimedia.org/wiki/File:Fulton_Street_NYC_Subway_IND_8th_Avenue_Line_Tiles.jpg) to see the flared T and the slightly raised O. In [Wall bracket in 2025](https://commons.wikimedia.org/wiki/File:Fulton_Street_Station_January_2025_001.jpg), choose **Full platform** to see the second pipe below the iron one. The pipe positions beyond each photo, the tunnel depth and the track bed are estimates.

<img src="docs/screenshots/broadway-amber.jpg" width="270" alt="BWAY and NASSAU beneath a dark strip in the 1990 view on a phone"> <img src="docs/screenshots/fulton-close.jpg" width="270" alt="FULTON on six black tiles below a lilac band in the 2024 view on a phone">

## Read the wall at High Street

Choose **Station library → Collection → High St · Brooklyn Bridge** for the A and C in Brooklyn. Start with the [purple band in 1999](https://www.nycsubway.org/perl/show?748). A row of white squares separates HIGH from two purple courses edged with half-height black tiles. Look for the little red notice below the [2007 lamps](https://www.nycsubway.org/perl/show?74756) and the metal bracket under the last H in the [2009 view](https://www.nycsubway.org/perl/show?97202).

![High St library with the purple band, lamps, bracket and yellow 819+00 marker](docs/screenshots/high-library.jpg)

In [Close-up in 2021](https://commons.wikimedia.org/wiki/File:IND_High_Street_Tile_Caption.jpg), choose **Zoom** to see how the I flares at each end. The short bar on the G stops before the center of its tile. Choose **Full platform** to see how the name repeats. With HIGH, ten white squares separate the names. A second line or a name at least fourteen squares wide appears once.

<img src="docs/screenshots/high-zoom-phone.jpg" width="270" alt="The four HIGH tiles filling the zoomed phone preview">

Compare the yellow A3 marker at [819+00 in 2012](https://commons.wikimedia.org/wiki/File:High_St_wall_vc.jpg) with the dark blue plate at [818+50 in 2024](https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_004.jpg) and the brighter blue at [820+00 in 2026](https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_014.jpg). These are different stretches of wall. The dates identify the photos. The curve, track bed and fittings outside each photograph are estimates.

Try **DUMBO** in **Station name**. Each copy follows your text. Paint applies only to the central name, which you can export on its own by turning off the wall.

![DUMBO repeating along the 820+00 wall in the editor](docs/screenshots/high-edit.jpg)

### Follow the street exits

In the same collection, open **Street exits in 2009** or **Street exits in 2019**. Look for the dark patch below the gap in [both the earlier photograph](https://forgotten-ny.com/2012/03/high-street-station/) and the [later view](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-07-04%29_03.jpg). The [Fulton panel](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-07-04%29_05.jpg) spans ten wall tiles. [Adams](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-07-04%29_04.jpg) spans nine. Zoom in and drag along the arrows to see the joint down the middle of each shaft.

In the library, **Try my text** replaces only the first destination. In the editor, try **JAY ST.** in **Left caption** and **PEARL ST.** in **Right caption**. Each arrow fits its own name. Turn off **Include surrounding wall** to leave one tile of transparent space between the panels. To export a single arrow, remove the right caption or start from either close-up.

<img src="docs/screenshots/high-gap.jpg" width="210" alt="One tile between the two blue panels in a zoomed phone preview"> <img src="docs/screenshots/high-custom.jpg" width="586" alt="Illustrative edit with Jay St on the left and Pearl St on the right">

**Full platform** shows the passage down to the floor. The fourteen white courses come from a [wider photograph](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-07-04%29_07.jpg). The depth of the pipes, the floor and the lighting are estimates.

### Find three versions of Fulton Street

The same name appears on three different panels at High St. Compare the ten-tile sign beside Adams with **Fulton by Cranberry St** and **Hotel St. George** at the west end. In **NYC map → All stations → IND mezzanines → High St**, choose **Compare photo** on each card.

<img src="docs/screenshots/west-library-bottom.jpg" width="410" alt="Cranberry Street and Hotel St. George choices in the High St library"> <img src="docs/screenshots/west-archive.jpg" width="410" alt="High St selected on the Brooklyn map beside the two west-end Fulton panels">

The arrow [beside Cranberry Street](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-08-23%29_12.jpg) points left. Look at the first T. Moving the stem half a piece toward the L leaves room for the whole name on eight wall tiles. Choose **Full platform** to see the peeling poster and steel barrier in the [wider view](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-08-23%29_08.jpg).

![Cranberry Street wall with the overhead pipe turning down above the mosaic and the barrier standing in front of the posters](docs/screenshots/west-depth.jpg)

At the [escalator landing](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282023-04-17%29_05_-_Lower_Mezzanine.jpg) the arrow points right and the sign spans nine tiles. Try **CLINTON ST.** in **Caption**. The [old hotel directions](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282023-04-17%29_06_-_Lower_Mezzanine.jpg) stay on whole wall squares beside the new lettering. The wire and plaster stop at the edge of the editable glass so you can paint every letter.

![Illustrative edit showing CLINTON ST. under the red pipe beside the remains of the hotel directions](docs/screenshots/west-hotel-edit.jpg)

Both west-end walls have fifteen rows below the glass, visible in the [view from the stairs](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282023-04-17%29_04_-_Lower_Mezzanine.jpg) and the wider Cranberry Street photograph. The posters are simplified illustrations. Pipe depth and reflections are estimates.

### Spot the two Adams Street arrows

Choose **Adams St close-up**, then **Adams St bench**. Both signs occupy nine wall tiles. Zoom in on the first A. It spans four pieces of glass in the [lower passage](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-07-04%29_04.jpg) and five [above the bench](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-07-04%29_17.jpg). The lower arrow has a deep V at the tail. Upstairs the mason clipped each of the two end pieces separately.

<img src="docs/screenshots/adams-library-bottom.jpg" width="410" alt="The paired exit signs and both Adams St panels in the High St collection"> <img src="docs/screenshots/adams-archive.jpg" width="410" alt="The High St station panel offers a photo comparison for the Adams St bench">

In **Adams St bench**, select **Full platform** to see the six seats, floor drain and curved gate. The [view past the blue columns](https://commons.wikimedia.org/wiki/File:High_St_IND_td_%282019-07-04%29_13.jpg) shows the rest of the wall to the left. The editor leaves the columns out of the way. The posters are simplified illustrations, and the depth of the gate is an estimate.

![Adams St above the wooden bench, with the gate projecting out from the wall](docs/screenshots/adams-depth.jpg)

Try **CLINTON ST.** in **Caption**. Under **Export**, turn off the wall to keep just the glass panel and arrow.

![Illustrative edit of the upper Adams St panel reading CLINTON ST.](docs/screenshots/adams-edit.jpg)

## See Jay Street before and after the renovation

Choose **Jay St · MetroTech** in the station library for five mosaics. On the NYC map, [search for Jay Street](docs/screenshots/jay-search.jpg) to open the A, C and F platforms first. The R platform has a separate entry. Choose **Eighth Avenue** to see the mosaics without the modern elevator sign. Click **Compare photo** to see where each example came from.

![Jay Street mosaics showing the selector, shutter, stripes and utility bay](docs/screenshots/jay-library.jpg)

Compare **Route selector** with **Rebuilt caption**. The [2005 wall](https://www.nycsubway.org/perl/show?41032) has a deep hook on the J. On the [2025 wall](https://commons.wikimedia.org/wiki/File:Jay_Street_Metrotech_Station_002.jpg), the J turns higher and two half-height borders frame each side of the blue band. To keep your own name while trying both alphabets, switch between **Jay St · Low hook** and **Jay St · Short hook** in **Design → Frame**.

<img src="docs/screenshots/jay-selector.jpg" width="310" alt="JAY beneath two covered boxes, with an orange F below the longer cover"> <img src="docs/screenshots/jay-phone-close.jpg" width="310" alt="The shorter hook and double border on the rebuilt Jay Street wall">

Open **Money train door** and type **DOWNTOWN**. The name repeats every fourteen squares where there is room. The [shutter and missing tile](https://commons.wikimedia.org/wiki/File:Jay_money_train_door_jeh.JPG) move together to clear a longer inscription.

![Illustrative edit of the 2008 wall with DOWNTOWN below an exposed patch of mortar](docs/screenshots/jay-edit.jpg)

In **Wall**, search for **Jay St**. Compare the [red and white diagonal tiles](https://commons.wikimedia.org/wiki/File:NYC,_Jay_St.jpg) with the short [striped plates behind the pipes](https://commons.wikimedia.org/wiki/File:Jay_Street_MetroTech_td_12_-_IND.jpg). Switch to **Rebuilt caption** and enable **Full platform** to see the black base, blue columns and signal diagram above the next JAY. The rail distances, hidden stretches of wall and small print on the notices are illustrative.

![Jay Street platform viewed between two blue columns with the five wall choices below](docs/screenshots/jay-depth.jpg)

## Compare Penn Station across the years

Choose **Station library → Collection → 34 St · Penn Station**. The [1999 tablet](https://www.nycsubway.org/perl/show?692) has a single red border. On the [later tablet](https://commons.wikimedia.org/wiki/File:34th_Street_Penn_Station_Mosaic_Tile.jpg) a second black frame wraps around the red. Use **NYC map → All stations → Eighth Avenue → 34 St-Penn Station** to compare each design with its photo.

<img src="docs/screenshots/penn-library.jpg" width="410" alt="34 St collection with the Penn tablets and the 1999 caption"> <img src="docs/screenshots/penn-archive.jpg" width="410" alt="34 St-Penn Station selected on the Eighth Avenue map">

In **Across the tracks**, try **Materials → Overhead light**. At zero the tubes go dark. **Gloss** changes their reflections in the glass. In **Wall**, change **Plaque lettering** to replace both little numbers beside the [illuminated tablet](https://commons.wikimedia.org/wiki/File:34_Street_IND_wall_vc.jpg).

![Penn Station between two small 34s with the light at ten percent](docs/screenshots/penn-lights.jpg)

Compare the [1999](https://www.nycsubway.org/perl/show?693) and [2007](https://www.nycsubway.org/perl/show?67548) numbers. Edit the center caption and the others follow. Export with **Include surrounding wall** off for just the middle sign.

The arrow runs through the second line on the [Garden panels](https://commons.wikimedia.org/wiki/File:Madison_Square_Garden_Directional_Mosaic_Tile.jpg) and below the letters at the [33 Street exit](https://commons.wikimedia.org/wiki/File:33rd_Street_Directional_Mosaic.jpg). In **Design → Frame**, choose which way the arrow points. Changing the name resizes the shaft.

<img src="docs/screenshots/penn-numbers.jpg" width="410" alt="Three copies of 34 under a claret band, with six 34 St wall choices"> <img src="docs/screenshots/penn-garden.jpg" width="410" alt="The word GARDEN between the arrow tail and head, with both lines open for editing">

## Visit both levels of 81 St

Open **Station library → Collection → 81 St · Natural History**. On the [upper level](https://commons.wikimedia.org/wiki/File:81st_Street-Museum_of_Natural_History_station_mosaic,_New_York_City,_November_2024.jpg), look for a short underline beneath the raised ST and a separate 81 in the arrow. On the [lower level](https://commons.wikimedia.org/wiki/File:81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg), small pieces of glass spell MUSEUM between the black end tiles. Use **Directions** to edit either exit. On **81 St · Museum exit**, turn on **Full platform** to see the [tail below the arrow](https://www.nycsubway.org/perl/show?130233) and the [open jaws beyond the tablet](https://www.nycsubway.org/perl/show?40895).

<img src="docs/screenshots/museum-library.jpg" width="410" alt="The two museum exits, the composite wall and the lizard in the 81 St collection"> <img src="docs/screenshots/museum-arrow.jpg" width="410" alt="A left arrow with six mosaic letters under the museum name and the Directions controls">

The MTA Arts & Design Collaborative worked with the American Museum of Natural History on [For Want of a Nail](https://www.mta.info/agency/arts-design/collection/for-want-of-a-nail) in 2000. Compare the glass animals with the bronze [Coelophysis cast](https://www.amnh.org/explore/news-blogs/coelophysis-subway-display). These drawings interpret individual details of the installation. The first example in the collection brings the [glass monarch](https://commons.wikimedia.org/wiki/File:For_Want_of_a_Nail_104.jpg) and fossil reliefs together. The salamander wall places one editable number between the two animals.

Search for **81 St** in **Wall** to try seven settings with the same inscription. On the lizard wall, type a longer number and watch the tail follow it. To export just the number, uncheck **Include surrounding wall**.

<img src="docs/screenshots/museum-archive.jpg" width="410" alt="81 St on Central Park West with the street and museum exits"> <img src="docs/screenshots/museum-wall.jpg" width="410" alt="A lizard loops its tail around 81 above seven wall choices">

To find artwork at other stations, choose **Mosaic → Wall artwork** in **Designs**. This includes imagery built into the wall and designs with separate motifs you can replace in **Artwork**.

![Wall artwork results including the museum animals, the Prince St bench and the eyes at World Trade Center](docs/screenshots/artworks.jpg)

## Explore early New York tilework

Choose **Collection** → **72 St · Broadway** for the 1, 2 and 3. Look for the decorative wall, an editable name, the column lettering and the stairs to the local and express tracks.

![The four 72 Street designs with separate examples of the original ornament and the lettering adaptation](docs/screenshots/72-street.jpg)

The [Landmarks Preservation Commission report](https://s-media.nyc.gov/agencies/lpc/lp/1096.pdf#page=9) describes a five-by-eight-foot panel in blue, buff and cream. Look for the gold curls between the squares and the loose ends of the ropes. The station name appeared on platform signs. Compare the [five central squares and floral ropes](https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_Broadway_001.JPG) with the [smaller pendants along the wall](https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_9263.JPG).

Choose **Full platform** to see the bowed brickwork, the [brackets above the glass](https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_9259.JPG) and the [handholds between bays](https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_9262.JPG). In a phone wallpaper the view extends to the tracks. Their depth is estimated. A transparent export keeps the panel flat and leaves off the steelwork.

![The unlettered Broadway panel in the editor, with the Add lettering button and Early IRT frame menu](docs/screenshots/broadway.jpg)

**Add lettering** places your words between two copies of the historic panel. This arrangement is an illustration. For a different shape, choose **Early IRT** in **Design** and change **Frame**. The frame follows the width of one or two lines. Choosing a named frame loads its matching wall when available and keeps your custom colors. To get the station’s own palette, start from **Historic tilework** in the library.

![The Historic tilework collection includes both 72 St designs, the ceramic tablet at Columbus Circle, Wall Street and Astor Place](docs/screenshots/heritage.jpg)

Compare the cobalt oval and scrolls at [Bleecker Street](https://commons.wikimedia.org/wiki/File:Bleecker_Street_IRT_001.JPG) with the amber frame at [Old City Hall](https://commons.wikimedia.org/wiki/File:City_Hall_Station_(32092)b.jpg). Open **Artwork** to add the [Astor Place beaver](https://commons.wikimedia.org/wiki/File:Astor_Place_IRT_004_crop.jpg) or the [Wall Street stockade](https://commons.wikimedia.org/wiki/File:Wall_Street_IRT_008b.JPG) below a name. These arrangements are illustrations based on station details. The lettering, frames and ornaments share their outlines across the editor and exports. SVG keeps editable colored shapes. PNG includes the light and shadows on the raised surfaces.

## Make a Muni sign

**Metro wall** opens on Market Street. Pick Powell red or Montgomery blue and clear the boarding label to remove its oval. Choose **Central Subway** to edit both names on the Chinatown – Rose Pak panel. **Column** wraps vertical lettering around a Castro-style steel post. **Streetcar** pairs two PCC rollsigns and **Cable car** puts a gold or maroon board above the windows.

Zoom in on **Streetcar** to see the weave of the two blinds. The number 1051 is part of the illustrative car body and disappears when you export without a background. On **Cable car**, switch the board color to see the painted panel between its two brackets.

<img src="docs/screenshots/pcc.jpg" width="410" alt="F Market and Castro on separate cloth rolls behind rounded glass"> <img src="docs/screenshots/cable.jpg" width="410" alt="Maroon Powell and Hyde roof board above wooden window frames">

### Compare four light rail displays

Open **Muni → Light rail**, then choose **N Judah** in **Library**. Try the four previews below the sign. They keep the same destination and line. The line name and Siemens car number are separate, so you can switch back and keep both.

![The four 3D front previews with the same illustrative N Judah to Ocean Beach trip](docs/screenshots/generations.jpg)

Look for the two pairs of marker lights outside the Boeing blind. Both Breda displays sit just below the metal strip at the top of the windshield. On the Siemens, the red surround wraps around the car number and the LEDs together. To export just the display, clear **Include background and supports**.

| Display | What to try |
| --- | --- |
| Boeing | Change Ocean Beach to Embarcadero Station to split the destination across two lines on the cloth blind. |
| Breda LCD | Switch **Front** to **Inside** for a single line of segmented capitals below the hold-on notice. |
| Breda color | Switch to **Side** to move the line name beside the route disc. |
| Siemens LED | Edit the car number on the front, choose **Side** for the window display or **Test car** for the illuminated Muni emblem. Switch to **Night** to see the light spill from each dot. |

<details>
<summary>Compare the controls and the light rail examples</summary>

![Muni light rail editor with the four vehicle buttons and separate destination, route and line name fields](docs/screenshots/cars.jpg)

![Light rail library showing the front, interior, side and test car options](docs/screenshots/examples.jpg)

</details>

## Make a BART sign

**Platform** offers a stripe above the tracks or a stacked station name at eye level. Try Montgomery in both. **Lightbox** switches between a backlit name with exit symbols and the suspended signs of the 1970s. In **Wayfinding**, set a platform number and airport symbol or pair two directions. Under **Train**, edit the destination and line color on the train. Open **Arrivals** to set the platform number and three lines of red LED text. **Train** and **Arrivals** keep separate drafts.

Platform, Lightbox and Wayfinding use original vector alphabets. Type **Powell** into both Lightbox designs to compare the rounded lowercase letters with the wider spacing of the 1970s capitals. Try **San José**, **Peña** or a longer destination. Names that run out of room shrink to clear the symbols.

Edit the wording in the app or reopen a saved link. In an SVG, each outlined line keeps its wording in a title and its letters are editable paths. If a line contains characters outside the drawn alphabet, the browser sets that whole line in local type to preserve joined scripts. That line can look different on another device.

<img src="docs/screenshots/fleet.jpg" width="410" alt="Amber Daly City display with a blue route square behind the windshield"> <img src="docs/screenshots/arrivals.jpg" width="410" alt="Red three-line Millbrae display suspended under the platform lights">

<img src="docs/screenshots/mobile.jpg" width="285" alt="Muni’s destination editor on a phone"> <img src="docs/screenshots/direction.jpg" width="285" alt="BART’s Daly City and Millbrae sign with the SFO airplane and platform one on a phone">

## Preview and export a design

The editor and library open in **3D**. Under **MTA → Station**, **Wayfinding**, **LIRR**, **Metro-North** or **Streets**, choose **Flat** for print. Switch back to **3D** to restore lighting, wear and surroundings. The mosaic toolbar starts with **Illustration** and **Realistic**. The Muni and BART toolbars start with the lighting menu.

![The Siemens car number and destination above the lighting menu and preview tools](docs/screenshots/models-train.jpg)

**Copy link** keeps the editor, lettering and finish. Earlier 2D links open in 3D. Flat links still open in Flat. Choose **PNG** for the rendered scene or **SVG** for editable front artwork.

3D previews and 3D PNGs require WebGL 2. Without it, the editor shows a message in the preview. You can still edit the design, copy a link, or export the artwork as **SVG**. For MTA signs and street signs, switch to **Flat** to preview the artwork and download a PNG. If a render fails, the next edit retries the selected view.

<details>
<summary>What the editor, library and export options look like without WebGL 2</summary>

<img src="docs/screenshots/webgl.jpg" width="600" alt="WebGL 2 notice above the Copy link control, an unavailable library preview, and Export with SVG selected and PNG disabled">

</details>

<details>
<summary>See the mosaic and wayfinding controls, the Muni library and phone previews</summary>

<img src="docs/screenshots/models-mosaic.jpg" width="410" alt="Raised tiles with a monarch and direction strip on the 81 St mosaic"> <img src="docs/screenshots/models-subway.jpg" width="410" alt="A transfer and museum exit on one suspended MTA board with 3D and Flat controls">

<img src="docs/screenshots/models-library.jpg" width="410" alt="Market Street on several generations of Muni light rail displays"> <img src="docs/screenshots/models-phone.jpg" width="205" alt="Daly City in a BART train cab at night"> <img src="docs/screenshots/models-wallpaper.jpg" width="205" alt="LIRR name and direction boards framed for a phone wallpaper">

</details>

### Light the arrival board

Open **BART → Arrivals**. The board faces you straight on. Try **Night**, then clear the second and third lines. The illuminated dots change the red glow on the hardware and ceiling above the display.

<img src="docs/screenshots/scene-arrival.jpg" width="570" alt="A straight-on 3D arrival board with three editable lines for Millbrae and the platform number"> <img src="docs/screenshots/scene-phone.jpg" width="220" alt="The same LED scene on a phone at night">

<details>
<summary>See the BART library and phone wallpaper</summary>

![Editable platform displays in the Arrivals library](docs/screenshots/scene-library.jpg)

<img src="docs/screenshots/scene-phone-export.jpg" width="230" alt="The arrival board exported as a portrait phone wallpaper">

</details>

### View the lightbox straight on

Open **BART → Lightbox → Backlit station name**. The camera faces the sign straight on. Type another station name or move the elevator to the right, then try **Night** to see the platform dim around the lit sign. Older 3D links open in this view with the same lettering, lighting, wear and exit symbols.

![Powell station in the 3D editor with exit symbols, suspended lightbox and the station lighting menu](docs/screenshots/powell-scene.jpg)

The editor loads [Three.js](public/three-LICENSE.txt) on demand for the first 3D render.

**PNG** saves the rendered view. Uncheck **Include background and supports** to isolate the casing, or choose **Wallpaper** to show more of the platform. **SVG** opens the flat front view for editing.

<img src="docs/screenshots/powell-export.jpg" width="555" alt="Powell in a landscape iPad wallpaper proof with one row of background margin"> <img src="docs/screenshots/powell-phone-preview.jpg" width="180" alt="Portrait phone proof with ceiling space for a clock above the suspended sign">

## Make a New York subway sign

Under **MTA**, try 81 St – Museum of Natural History in the mosaic library, then switch to **Station** to see the entrance sign for the same stop.

**Station** offers three placements. Choose **Entrance** for a name, optional subheading and up to eight route circles. Check **Accessible** to add a wheelchair symbol and elevator directions. **Platform** hangs the name from brackets. **Column** mounts a near-square plate on a steel beam. Press Return to break the name across up to three lines.

<img src="docs/screenshots/station.jpg" width="280" alt="Columbus Circle entrance on a phone with route circles and elevator directions"> <img src="docs/screenshots/station-flat.jpg" width="280" alt="The same entrance in Flat with the railing and glass removed">

**Wayfinding** holds up to three rows. Choose one of eight arrow directions or no arrow. **Trains** puts the circles after the destination. **Transfer** puts them first. **Exit** adds a red block. **Text** omits the circles. Each destination can span two lines.

Enter route letters and digits in order, with or without spaces. Unassigned characters use gray. **Surface wear** adds scratches and chips to the enamel.

![Two editable wayfinding rows directing riders to the B and C and a museum exit](docs/screenshots/wayfinding.jpg)

The two-row museum transfer is an imagined design. Try the 42 St downtown example to see how the A, C and E circles sit beside a two-line destination.

### Print a sign

In **Station** or **Wayfinding**, choose **Flat** below the preview. The sign keeps its layout, route colors, arrows, exit blocks and accessibility symbols. The background becomes solid black and the lettering white. Choose **3D** to restore the surroundings, lighting and wear.

<img src="docs/screenshots/flat.jpg" width="410" alt="Museum wayfinding artwork in Flat with the two rows still editable"> <img src="docs/screenshots/flat-export.jpg" width="410" alt="Flat export showing the artwork cropped to the sign edges at 4,096 pixels">

Open **Export** and choose **PNG** to keep the lettering exactly as shown. Pick a long edge for a tight crop. If **Exact dimensions** specifies a different shape, the sign stays centered and the extra space is transparent. Choose **SVG** to edit the text and symbols in a drawing app. The SVG uses fonts installed on the computer that opens it.

## Make a commuter rail sign

**LIRR** starts with upright lettering under a narrow blue stripe. **Metro-North** starts with slanted lettering and a deeper stripe. Edit the name, pick a stripe color or choose your own, and toggle the slant. Fill in one or both directions to add a smaller board. Clear both to remove it.

Choose **Flat** to print the lettering and stripe on white boards. **PNG** and **SVG** crop to the outer edges and leave the gap between boards transparent. Clear both directions to export just the name. Switch back to **3D** to restore the station, lighting and wear.

| LIRR · 3D | LIRR · Flat | Metro-North · 3D | Metro-North · Flat |
| --- | --- | --- | --- |
| <img src="docs/screenshots/lirr.jpg" width="200" alt="Mastic – Shirley and directions to New York and Points East on platform supports"> | <img src="docs/screenshots/lirr-flat.jpg" width="200" alt="The same two blue-striped boards in Flat"> | <img src="docs/screenshots/north.jpg" width="200" alt="New Rochelle on the platform with slanted lettering and a red stripe"> | <img src="docs/screenshots/north-flat.jpg" width="200" alt="The same New Rochelle name board in Flat"> |

## Choose a station wall

Open **MTA → Mosaic → Wall**. The list scrolls to your current wall. You can scroll through the other walls while keeping the search field and mosaic in view. Search by station or plaque, then select a thumbnail to change the setting around your name. Try moving Prince St from its hanging diamonds to the green arch at Old City Hall, then select **Plain tile** to see the tablet on its own. **View photo** opens a reference for the selected station.

![Prince Street with a hanging diamond frieze and both Prince St settings under Wall](docs/screenshots/walls.jpg)

### Compare installations

These six examples use **Realistic**. The Prince St and Wall St pairs show the full platform.

![Two settings each for Prince St, Canal St and Wall St. Compare the white courses above the checked stripe, the position of the blue band and the stockade reliefs.](docs/screenshots/station-walls.jpg)

In **Collection → Prince Street**, compare the two-course gap below [Prince St](https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG) with the single course over the [four-seat bench](https://commons.wikimedia.org/wiki/File:NYC_Subway_-_Prince_Street_Station_-_Sign_2.jpg). The second name ends with [one ivory square after the T](https://commons.wikimedia.org/wiki/File:Prince_Street_Station_Mosaic_Tile_001.jpg). The two pedestrians are original studies inspired by [*Carrying On* by Janet Zweig and Edward del Rosario](https://www.janetzweig.com/public/CarryingOn.html).

Turn on **Full platform** to see both plaques. **Plaque lettering** changes both initials while leaving the name alone. Clear it to restore the [P with curved courses of glass](https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_001.JPG).

Search the library for **Canal St**. On the [Broadway local platforms](https://commons.wikimedia.org/wiki/File:Canal_Street_Mosaic_Tile.jpg), the blue band meets the characters 華埠 at the ends of the name. In [Canal St · Manhattan Bridge](https://www.nycsubway.org/perl/show?1662), the band runs above the name and the glass around the characters forms a braid.

At **Wall St**, follow the eight gold diamonds along the bottom of the [green tablet](https://commons.wikimedia.org/wiki/File:Wall_Street_Mosaic_Tile.jpg). In [Wall St · Stockade](https://commons.wikimedia.org/wiki/File:Wall_Street_IRT_003.JPG), look for blue glass and the W below each relief.

### Customize a wall

Each photo-based mosaic starts on its station wall. For **South Ferry (loop)** the [ship relief](https://commons.wikimedia.org/wiki/File:South_Ferry_ship_relief_2_vc.jpg) sits above the tablet. Change **Plaque lettering** to put your initials under both boats.

![South Ferry with russet panels, a pair of sailing vessels and editable initials](docs/screenshots/south-ferry.jpg)

In **Collection → Columbus Circle**, compare the green mosaic under a beam with the [same lettering below a carved cornice](https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg). The latter runs into a horizontal band between ship plaques. Look for the [rope, flowers and fruit garland](https://www.nycsubway.org/perl/show?7871) around each ship.

**Columbus Circle · Number pier** keeps the [white 59 over yellow brick](https://commons.wikimedia.org/wiki/File:Columbus_Circle_IRT_004.JPG) editable under **Wall → Plaque lettering**. The [straight view](https://commons.wikimedia.org/wiki/File:Columbus_Circle_IRT_003.JPG) shows half a course between the glass and the green molding and six courses above the marble.

The [two-line ceramic tablet](https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg) has semicircular fans and larger slabs. Its green glaze follows the [restoration photographs](https://bostonvalley.com/custom-glaze-59th-street-columbus-circle-station-nyc-looking-great/). Turn on **Full platform** for a reconstruction of the setting in the [early station drawing](https://images.cf.nycsubway.org/images/articles/subwaystations-2.jpg).

![Columbus Circle settings with the numbered pier, carved vine cornice, ceramic tablet and inlaid 59](docs/screenshots/columbus.jpg)

The two blue bands in the same collection belong to the Eighth Avenue platforms. **Original 59** places [small numbers below the band](https://www.nycsubway.org/perl/show?709). **Inlaid 59** cuts [cream numerals through the band](https://commons.wikimedia.org/wiki/File:59th_Street_NYC_subway_tilework.jpg).

**137 St · Broadway** pairs the earlier shield with the later [City College relief](https://commons.wikimedia.org/wiki/File:137th_Street_City_College_Mosaic_Tile.jpg).

On Eighth Avenue at 23 St, compare the [gold glass below the reflected light](https://commons.wikimedia.org/wiki/File:IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg) with a [darker view of the same exit](https://commons.wikimedia.org/wiki/File:23rd_Street_Mosaic_Tile_003.jpg). Look for one white course between the tablet and the six black squares below it. **23 St · Iron gate** opens in **Full platform**. Look for the [bent pipe above the glass](https://commons.wikimedia.org/wiki/File:23rd_St_IND_Eighth_Av_td_(2018-11-23)_06.jpg) and the [WOMEN mosaic next to the gate](https://commons.wikimedia.org/wiki/File:23rd_St_IND_Eighth_Av_td_(2018-11-23)_07_-_Women%27s_Bathroom.jpg).

The original 50 St example combines the [tablet](https://commons.wikimedia.org/wiki/File:50th_St_IND_8th_Av_04.jpg) with [details elsewhere on the platform](https://commons.wikimedia.org/wiki/File:50th_St_IND_8th_Av_15.jpg).

If an edited plaque falls outside the preview, choose **Full platform**. Try it with the S at **Spring St** or the 116 at **Columbia University · Seal**.

Your words, directions, artwork and painted pieces stay in place when you change walls. Under **Materials**, the **Wall** color overrides the base tile or brick color. **Restore palette and finish** brings back the station colors for the wall. An editable link remembers your choice. Older links keep their original tile or Broadway panel.

The [wall catalog](src/mosaic/walls/catalog.ts) links each design to a photograph. The friezes and piers repeat with the crop. The arch and panels expand to accommodate the lettering. Compare the [carved Astor Place beavers](https://commons.wikimedia.org/wiki/File:Astor_Place_IRT_009.JPG), [patterned Prince St border](https://commons.wikimedia.org/wiki/File:NYC_Subway_-_Prince_Street_Station_-_Sign.jpg) and [IND color bands](https://www.nycsubway.org/wiki/IND_Station_Tile_Colors). Compare the violet band at Steinway St with the step above the bench at 46 St. The trilobite and ammonite are original illustrations inspired by the [fossil reliefs at 81 St](https://commons.wikimedia.org/wiki/File:81_Street_wall_vc.jpg).

## Customize a mosaic

The mosaic library spans the three subway eras and includes an imagined Coney Island wall. Compare the warm lettering on Astor Place, the two lines at Eastern Pkwy and the square IND grid at Steinway St. The frames interpret the period designs, and each photo shows the particular platform that inspired it. In the 81 St example, replace both lines with your own words. The IND lettering, museum arrow and monarch stay in place.

Zoom in on the white tiles above the name. Choose **Realistic**, open **Materials** and move **Gloss** from zero to full. The fluorescent reflection bends across the glazed faces and breaks at the matte grout. In the [46 St photograph](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_46th_Street_Mosaic.jpg), follow the highlight from the white wall onto the smaller black pieces. Move **Overhead light** to zero to remove the fluorescent streak and back to 10% to restore the default. Switch to **Illustration** to see the raised edges in softer light. Both looks keep your colors and individually painted pieces.

![46 St in Realistic with Overhead light at 10% in Materials](docs/screenshots/materials.jpg)

![Two lines of cream IND lettering above a left-pointing Museum sign, with a monarch mosaic and the Artwork controls](docs/screenshots/editor.jpg)

- **Design** changes the lettering, frame, palette and weathering. Tap the station name field to see the character count and **Balance lines**, which measures the letters to choose a break. Long names wrap automatically. To choose the break yourself, select **Add line**, then **Equal lines** or **Subtitle**.
- **Wall** changes the background around the mosaic. The station photo link is available for every choice except **Plain tile**.
- **Directions** adds a separate sign for up to two destinations, each with its own arrows. Clear both names to remove the sign.
- **Artwork** adds a beaver, stockade, monarch, whale, flower, bridge or initials taken from the station name.
- **Materials** adjusts tile and grout colors, gloss and lighting. Turn on **Paint single tiles**, choose a brush color and tap a piece on the sign or artwork. **Undo** removes the last stroke. **Clear paint** removes all strokes.

Paint last. Changing the text, line layout, style, frame, directions or artwork cuts a new set of tiles and clears individual strokes. Changing the palette, weathering, colors, look or lighting preserves them. Each design supports up to 96 strokes so the edits fit in a link.

At **46 St**, zoom in on the raised TH and turn on **Paint single tiles**. Each piece of the H takes its own color. The example below uses yellow and turquoise for the last two pieces of its left stem. **Copy link** keeps both colors. To see the same cuts in a larger image, open **Export** and set **Long edge** to 4,096.

<img src="docs/screenshots/painted-glass.jpg" width="410" alt="Two pieces on the raised H in 46th Street painted yellow and turquoise"> <img src="docs/screenshots/glass-export.jpg" width="410" alt="The painted tablet with a 48th Street arrow in the transparent PNG preview">

For a different kind of lettering, try **21 St · Stepped band**. Replace 21 with **GO**, tap the O to zoom in, then turn on **Paint single tiles**. Give the top and bottom of the O different colors. Choose **Export** and turn off **Include surrounding wall** to keep just the two black squares. Both colors travel with the link and appear in the PNG and SVG.

<img src="docs/screenshots/painted-caption.jpg" width="410" alt="Example edit with a yellow top and turquoise bottom painted on the O in GO"> <img src="docs/screenshots/caption-export.jpg" width="410" alt="Export preview showing the two black squares and a 4,096 pixel transparent PNG setting">

Choose **Zoom** to look closely at the first editable name. In **Broadway–Nassau · At the corner in 1999**, that brings BWAY into view. To inspect NASSAU, tap it on the unzoomed wall with the brush off. Drag to follow the lettering. With the Zoom button focused, use the arrow keys to pan and Escape to zoom out.

<img src="docs/screenshots/tablet-zoom.jpg" width="824" alt="Zoom on BWAY above the two editable captions for Broadway–Nassau">

While an edit renders, the last finished mosaic stays in place. After 150 ms an **Updating mosaic…** indicator appears. It stays visible through consecutive edits until the newest design is ready. The indicator stays still when reduced motion is enabled.

## Share or export

**Copy link** puts an editable copy of the design in the URL fragment. Anyone with the link can read the text and open their own copy. Zoom and export settings stay local. If the browser blocks clipboard access, copy the selected address manually. Reloading opens the design in the address bar. **Reset** clears the fragment and restores the starting example for the active type. The other drafts stay in memory until you reload. Text from other placements stays in your local draft. For example, switching from Entrance to Column keeps the elevator directions out of the copied link. Flat links retain the lighting and wear settings.

Links with brush strokes on the two 72 St frames, the cast Columbus Circle tablet, the close-set Canarsie frame, the monarch or the stockade now record the new cuts. Earlier links for those layouts open with a notice and keep the name, colors and settings. They skip the old strokes because the tile numbers now refer to different pieces.

Mosaic links (version 1) save the visible look as `look=illustration` or `look=realistic`. A link without a look uses the wall’s suggestion. The earlier mosaic lighting parameter `env` has no effect. Modern New York transit signs use version 2. Muni and BART use version 3. Both street editors use version 4. A green street sign link omits the district heading and cross street kept in the draft. A link opens the corresponding section and sign style. An invalid link opens the original Prince St mosaic with a notice.

**Export** previews the entire composition even when the editor is zoomed in. Use **Wall margin** or **Background margin** to adjust the surrounding tile from zero to six rows in half-row steps. The default is one row. A row measures one background tile’s height on all four sides.

- **Mosaic** fits the frame around the artwork and the selected wall details. **Wall margin** adds extra courses beyond them. Uncheck **Include surrounding wall** for a transparent background with grout between the tiles. The upright white tiles within the 72 St panel and the inset white corners at Bleecker Street belong to the artwork, so they stay in the export.
- **Sign** fits the boards. Use **Background margin** to show more or less of the station or vehicle. Uncheck **Include background and supports** to isolate the sign on transparency.
- **Wallpaper** extends the setting to fill a fixed frame. Choose Phone (9:19.5), iPad (3:4), Laptop (16:10), Desktop (16:9) or Ultrawide (21:9). **Rotate** swaps the width and height. Portrait wallpapers leave the upper third clear for a clock. Landscape wallpapers center the design.

![BART’s Powell lightbox and ceiling beams extended to fill an iPad wallpaper](docs/screenshots/wallpaper.jpg)

![A landscape iPad wallpaper in the export sheet with two rows of background margin and Mastic – Shirley centered in a 4:3 frame](docs/screenshots/export.jpg)

For a specific screen, choose **Custom** and **Exact dimensions** in PNG. Picking a screen preset again returns to long-edge sizing. With a fixed frame, the margin is a minimum. The wall extends along the other axis to fill the screen without stretching the sign. Tap the preview to enlarge it and tap again to return to the controls.

Try **Bushwick Av · Pillar** at **8,192 × 1,680** with **Wall margin** set to zero. The train and the far wall stay soft all the way out to the edges. The letters on the pillar stay sharp, even where the browser joins sections of a large download.

<img src="docs/screenshots/pillar-size.jpg" width="660" alt="Bushwick Avenue pillar in a wide custom PNG with zero rows of extra wall">

<img src="docs/screenshots/preview.jpg" width="240" alt="Enlarged phone preview of the Museum wall, with tile above the sign for the clock">

### File formats

- **PNG** keeps the selected look, including glaze, weathering, grout and light. Removing the wall keeps the tablet on a transparent background. Choose a long edge of 1,024, 2,048 or 4,096 pixels, enter a custom length or specify both dimensions. **Share PNG** opens the system share sheet on browsers that support file sharing.
- **SVG** saves the same editable tile polygons in drawing order for either look. The preview simplifies shading and omits photographic effects. On tall wallpapers the broad panels above the grilles and arches share one coat of paint. You can still edit each panel separately. Signs use editable text and vector shapes. New York street names, blue and raised San Francisco enamel letters, Breda segments and emblems use paths. Other lettering uses local fonts, including Helvetica and Frutiger where available. SVG files omit font data. Save a PNG to preserve the exact lettering you see.

![Prince Street in the SVG export preview with its editable tiles and wall margin setting](docs/screenshots/mosaic-svg.jpg)

## Run locally

Use the repository's pinned tools and lockfile. From the repository root, run the following commands. Skip the first line if the workspace dependencies are already installed.

```sh
mise exec -- npm ci
mise exec -- npm run dev -w Web/SubwayMosaic
mise exec -- npm run dev:status -w Web/SubwayMosaic
```

Open [Station Type](http://localhost:4397/). The [preview manager](../../Tools/Web/astro_project.py) starts the editor in the background and reuses its server. Use the [Tailscale link](../../Tools/README.md#astro-development-previews) from `dev:status` for another device on your tailnet. For in-app browsers that require HTTPS, the manager prefers an existing private Tailscale Serve route to port 4397. To also allow LAN access, stop the existing server and run `mise exec -- npm run dev -w Web/SubwayMosaic -- --lan`.

```sh
mise exec -- npm run dev:logs -w Web/SubwayMosaic
mise exec -- npm run dev:stop -w Web/SubwayMosaic
```

### Check the editor

Run these independently of the managed preview. If Chromium and WebKit are missing, run `mise exec -- npx playwright install --only-shell chromium webkit`. A checkout with LFS pointers also needs [rendering reference setup](#rendering-snapshots).

```sh
mise exec -- npm run check -w Web/SubwayMosaic
mise exec -- npm run lint
mise exec -- npm run test:unit -w Web/SubwayMosaic
mise exec -- npm run test:browser -w Web/SubwayMosaic
```

The [browser setup](tests/browser/server.mjs) builds this checkout once with [the production builder](#github-pages). Playwright serves the editor at `/Stuff/subway-tile/` on a free loopback port and closes the server after the suite. A broken build fails even if a previous editor is still running. Listing tests with `-- --list` skips setup.

To test an existing local preview instead, supply its full URL with a trailing slash. Playwright skips the build and leaves that server running. If the URL is unreachable the test fails. CI always builds fresh.

```sh
MOSAIC_URL=http://localhost:4397/ mise exec -- npm run test:browser -w Web/SubwayMosaic -- --project=phone
```

Most interaction tests use a 522-pixel draft preview with the same layout, editing controls, paint worker and tile picking as the editor. They skip WebGL and use the vector proof to avoid lighting and surface effects. Use `@finish` with `prepareWebGL` for surface checks at the same size. Only tests of the unavailable state explicitly disable WebGL. The expanded editor needs a wider draft so landscape crops meet the minimum height. The wall suite uses a 900-pixel draft for `@paint` so it can tap the same tile in a reduced preview and at full resolution. For mosaic sizing tests, `openExport(page, { draft: true })` renders the same crop without 3D lighting in the proof. Tests that check the finished pixels or proof reuse keep the full proof. PNG downloads always use the finished render.

For tests that render 3D, call [prepareWebGL](tests/browser/webgl.ts) before loading the design and use `webGLTimeout()` when waiting for a render. On shared desktop CI workers this limits the editor canvas to 1,024 pixels and allows up to 60 seconds per render. The `@tiled` test keeps two worker columns and widens the window when it checks the join between WebGL captures. Use `@draft` to exercise 3D controls and links with a quick preview. Use `@png` in the editor, wall and sign suites for tests that need a real 3D export from a draft preview. Export sizes are independent of the preview.

### Rendering snapshots

The [renderings suite](tests/browser/renderings.spec.ts) opens real catalog links and captures the finished 928 × 320 canvas. Its 820 × 1,180 portrait viewport keeps the wide crop. Larger desktops and landscape phones put the controls beside a taller mosaic preview. This layout change leaves export dimensions alone. A separate 46 St bench view captures what the browser displays in a 393 × 852 viewport. It checks the raised TH and the small joints after the browser’s final scaling step. The Union Square reference captures a 1,024 px transparent PNG download to check the light on the ivory border without a wall. Each worker reuses one editor page so the WebGL context and lighting environment stay warm across groups. Chromium paints 2D textures on the CPU and uses SwiftShader for WebGL. Keep these settings when recording references because they affect the edges of lettering and fine surface details.

The snapshots cover mosaics, signs, vehicles and street plates in 3D, plus Flat examples. Prince St, Steinway St and Woodside each have references for both mosaic looks. Night references include vehicles, station panels and two generations of San Francisco street signs. These catch changes in glow, reflections and readability that are hard to see under station lighting. A separate BART specimen shows both alphabets at equal cap height, including the numbers, accents and punctuation. The full browser command runs these once alongside the desktop and phone tests. To run just one group, use either command below.

```sh
mise exec -- npm run test:browser --workspace stuff-subway-mosaic -- --project=desktop --project=phone
mise exec -- npm run test:browser --workspace stuff-subway-mosaic -- --project=renderings
```

Git LFS stores the PNGs in `tests/browser/__Snapshots__`. If your checkout contains pointers, run `mise exec -- npm run setup:browser -w Web/SubwayMosaic` from the repository root. This [setup command](../../Tools/SubwayMosaic/references.py) fetches just the editor references and checks the tracked files. CI runs it after installing dependencies. Browser tests themselves never fetch the references.

A missing reference fails the test. For a mismatch, compare the expected, actual and diff PNGs in `Web/SubwayMosaic/test-results/` or the CircleCI artifact `web/stuff-subway-mosaic-results/`. After an intentional visual change, update only the affected group on macOS with the repository’s Playwright Chromium. For example, to refresh the San Francisco street plates, run the following command, inspect the changed PNGs and rerun the comparisons without the update flag.

```sh
mise exec -- npm run test:browser --workspace stuff-subway-mosaic -- --project=renderings --grep "San Francisco street plates" --update-snapshots=all
```

### Where to make changes

The [Astro page](src/pages/index.astro) loads the [editor](src/editor/), where the controls, styles and export dialog live. The [rendering code](src/rendering/) coordinates the paint worker, lighting and 3D capture.

The [library](src/editor/library.ts) loads the [design gallery](src/editor/gallery.ts) and [station browser](src/archive/browser.ts) on demand. Both draw from the [catalog](src/editor/catalog.ts). Astro builds a small [index of walls and platforms](src/archive/walls.ts) so station shortcuts work before either view loads. An editable link needs a stop code only when several stops share a wall.

The [map network](src/archive/network.ts) joins each platform and train to a position on the [diagram](src/archive/diagram.ts) and a [geographic path](src/archive/traces.ts). Match stops by GTFS code. Two platforms with the same name can be in different boroughs. The [landscape](src/archive/landscape.ts) pairs shoreline and park vertices for the same transition. [Map drawing](src/archive/cartography.ts) and [type placement](src/archive/labels.ts) supply the touch targets for each frame. Check both layouts at city and street scale when moving a line or a label.

For [History](#ride-the-subway-through-time), keep a corridor’s service periods together in [sections.ts](src/archive/history/sections.ts). An end year is the first December without service. The [railway](src/archive/history/railway.ts) can keep the track open past a closed platform and reuses the same geometry when service resumes. Add locations without editable designs to [places.ts](src/archive/history/places.ts). The [slider cars](src/archive/history/fleet.ts) are drawn locally in SVG. Check them at both 24 and 32 pixels high.

For tile lettering and borders, start in [mosaic](src/mosaic/). For modern signs, start in [signs](src/signs/). The [MTA](src/signs/mta/), [Muni](src/signs/muni/) and [BART](src/signs/bart/) folders contain agency-specific artwork. Muni and BART share [station and vehicle models](src/signs/bay/).

### Shared studio light

The 3D renderer loads a [neutral reflection map](src/rendering/room.ts) with the camera. All scenes share the same room. Filtering it once saves the browser from rendering the room and calculating six levels of gloss before it can show the first design. The colored lights, surface detail and reflections from the opposite platform still come from the selected design.

After a Three.js update or a change to the studio, run `mise exec -- node Web/SubwayMosaic/scripts/bake-room.mjs` from the repository root. The [generator](scripts/bake-room.mjs) uses the workspace’s Chromium and Three.js with software rendering. Review the [rendering snapshots](#rendering-snapshots) before committing a changed `room.bin`. Normal builds use the checked-in data and need no browser.

## GitHub Pages

The [Pages workflow](../../.github/workflows/installer-pages.yml) publishes [Station Type](https://kyleve.github.io/Stuff/subway-tile/) alongside the [app library](https://kyleve.github.io/Stuff/apps/) and Flyover. The [editor builder](../../Tools/SubwayMosaic/site.py) takes the final public directory URL and checks the canonical link, sharing URLs and linked files. Astro uses the URL for its asset paths. Local previews default to `/`. Editable links keep the current host and path, so a link copied from a local preview only works where that server is reachable.

To reproduce the production build from the repository root after installing the web dependencies, give the editor a new output directory. It needs no installer catalog or credentials.

```sh
tmp=$(mktemp -d)
mkdir "$tmp/Stuff"
python3 -B -m Tools.SubwayMosaic.site \
  --site-url https://kyleve.github.io/Stuff/subway-tile/ \
  --output "$tmp/Stuff/subway-tile"
```

To inspect this particular output, serve `$tmp` over HTTP. To [run local tests against it](#check-the-editor), set `MOSAIC_URL` to the full editor URL, including `/Stuff/subway-tile/`.

The static HTML includes Open Graph and large-image card metadata. Every link uses the same [1,200 × 630 preview](public/station-type.jpg), rendered with STATION TYPE in Early IRT, Lapis and 40% weathering. The preview never includes text someone typed in the editor.

## Design references

The MTA editor’s black header, white rule, Helvetica and colored circles draw on the subway signs described in [Christopher Bonanos’s essay for Standards Manual](https://standardsmanual.com/products/nyctacompactedition). The circles spell NYC as a wordmark. The header stays outside the exported design.

### San Francisco and the Bay Area

The [Muni fleet archive](https://www.sfmta.com/blog/muni-light-rail-through-years) shows the tall route letter on the Boeing cars, two rows on a Breda K and the number above the Siemens display. [Photographs of car 1400](https://www.streetcarmike.com/muni_breda_1400-1449.html) show different displays on the same vehicle in 2007 and 2010. The controls distinguish them by appearance because the photos alone do not establish a fleetwide changeover date.

For the Siemens front, compare [car 2006A on the N](https://www.sfmta.com/files/images/2025-04/171117_LRV4_Launch_191.jpg). The route badge sits apart from the amber destination. The 36-row grid approximates the photographed lettering. The model uses a letter mask to decide which lamps turn on. Amber light spreads across the glass from those lamps. The 3D model groups their light into six regions so the surrounding panel picks up the glow where the letters are.

- Compare the ivory cab and recessed lights on [Boeing 1320](https://commons.wikimedia.org/wiki/File:MUNI_1320.JPG) with the silver pillars and flat roofline on [Breda 1479A](https://www.sfmta.com/files/images/2025-11/220624_Trans_March_12.jpg). The SVG artwork and the curved 3D shells share the same front drawing. The body stretches with longer destinations.
- The side displays hang behind a passenger window. See the rounded gasket on [Breda 1400](https://www.streetcarmike.com/sf_may152010/full/sf_117_may152010.jpg) and the slimmer trim on [Siemens 2005](https://www.streetcarmike.com/2018feb/full/2018_feb12_sf_064.jpg).
- The [Trans-Lite drawings and interior photos in Emily Sneddon’s essay](https://emilysneddon.com/fran-sans-essay) informed the segmented alphabet. The exterior approximates twelve small cells per row and adds cells for long names. Letters outside the drawn alphabet use system type. The interior and front LCDs share their segment paths with the SVG. Only the lit segments, color lettering, route disc and marker lamps feed the light map. The bezel, glazing and surrounding metal respond to light separately.
- [SFMTA’s Siemens specification, page 11](https://www.sfmta.com/sites/default/files/agendaitems/2016/8-16-16%20Item%2012%20Contract%20Modification%20-%20LRV4%20procurement.pdf#page=11) calls for a color route field and amber destination LEDs. Compare the [special test car](https://www.sfmta.com/blog/100-and-counting-more-new-trains-join-sfmta-fleet). The Caltrain example combines a documented destination with the side display layout.
- The [Powell](https://metrorouteatlas.net/blog/postcontent/img/20210521a-1.png) and [Montgomery](https://urbanrail.net/am/snfr/pix/sf-muni-montgomery.htm) boarding markers sit closer to the name here so both fit on a phone. Compare [Castro’s pylon](https://commons.wikimedia.org/wiki/File:Castro_Station_pylon.JPG) with [SFMTA’s station view](https://www.sfmta.com/projects/muni-metro-station-enhancements). The polished finish draws the reflection of the opposite platform in the steel. Brushed is an alternative finish.
- Chinatown uses the [exposed conduit layout](https://lahueandassociates.com/wp-content/uploads/2023/03/IMG_9287_Chinatown-Int.jpg). The bilingual panel sits above a bundle of conduits in a gap in the perforated wall.
- The [SFO–Millbrae shuttle photograph](https://commons.wikimedia.org/wiki/File:SFO%E2%80%93Millbrae_Shuttle_at_SFIA,_2025.jpg) shows the three red text rows, platform number and light reflected above a cabinet. The 3D canopy is illustrative.
- The [Powell platform photograph](https://i.abcnewsfe.com/a/ac750661-432e-4b5a-9727-a0b21bf1ed28/powell-gty-er-240703_1720025545159_hpMain_16x9.jpg?w=1600) informed the hanging hardware, illuminated face and orange band in the 3D scene. The square wheelchair symbol gives an approximate scale for the diffuser. The name spans about 26% of its lit width. The camera, lighting and platform geometry are illustrative.
- [BART’s 2013 signage standards, pages 41–45](https://www.bart.gov/sites/default/files/docs/Criteria%20-%20Architecture%20-%20Wayfinding%20and%20Signage.pdf#page=41) show the modern letterforms and spacing. Compare the platform number and the position of the SFO marker on [the left](https://www.bart.gov/news/articles/2024/news20240312) and [the right](https://s.hdnux.com/photos/01/21/22/54/21310260/4/rawImage.jpg). The drawn alphabets interpret the photographs, including estimates for characters that are hard to see.
- [BART’s design account](https://www.bart.gov/news/articles/2010/news20101117) shows how the color band and stacked lettering work together. See the [Lake Merritt archive](https://www.bart.gov/50years/photos/10) for the early hanging signs and [BART’s train illustrations](https://www.bart.gov/about/projects/cars) for the destination matrix. The in-app reference links include galleries, technical documents and illustrations.

- Compare the [Blue Line at Civic Center](https://commons.wikimedia.org/wiki/File:BART_Blue_Line_train_at_Civic_Center_UN_Plaza_January_2026.jpg) with the [Dublin–Pleasanton open house](https://commons.wikimedia.org/wiki/File:BART_D_car_on_display_at_Dublin-Pleasanton,_October_2016.jpg). The destination and route square sit behind the same pane on the right of the train. The [Richmond side display](https://commons.wikimedia.org/wiki/File:Destination_sign_on_new_BART_car,_March_2018.JPG) shows the pale LED centers and amber fringes up close.

### Modern New York signs

Try **72 St · Broadway** under **Station** for the column on the 1, 2 and 3. Under **Wayfinding**, **72 St · Local & Express** combines the upper and lower signs from the [same staircase](https://commons.wikimedia.org/wiki/File:72_Street_IRT_staircase_vc.jpg) into one editable board.

The [sign library](src/signs/mta/sign-library.ts) links to the reference photographs. The editor draws the signs and hardware locally. The tiled backdrop is an illustration. The proportions are estimates from photographs and can vary between platforms and eras.

- At [Columbus Circle](https://commons.wikimedia.org/wiki/File:59th_Street_Columbus_Circle_Station_Sign.jpg), the wheelchair symbol leads the elevator directions below the routes. At [62 Street](https://commons.wikimedia.org/wiki/File:62nd_Street_Station_Sign.jpg) it follows the name. The [42 St column](https://commons.wikimedia.org/wiki/File:42_Street_Eighth_column_and_ramp_vc.jpg) leaves space below the smaller two-line destination.
- Compare the [downtown A C E](https://commons.wikimedia.org/wiki/File:Stairs_to_downtown_A_C_E_platform_at_42nd_Street_Port_Authority_Bus_Terminal.jpg) with the [Jay St elevator](https://commons.wikimedia.org/wiki/File:Jay_Street_MetroTech_td_22_-_IND.jpg). Route colors, the accessibility blue and Metro-North line colors come from [MTA Colors](https://data.ny.gov/Transportation/MTA-Colors/3uhz-sej2).
- The [Mastic – Shirley](https://commons.wikimedia.org/wiki/File:Mastic-Shirley_LIRR_Station%3B_Station_sign.JPG) stripe takes about 11% of the name board’s height. The [New Rochelle](https://commons.wikimedia.org/wiki/File:New_Rochelle_Metro-North_Station_Sign.jpg) stripe takes about 17%. The [Katonah](https://commons.wikimedia.org/wiki/File:Katonah_Metro-North%3B_Station_signs_and_Platform_Staircase.jpg) example brings the separately mounted track directions below the station name.

### Mosaics

These are original interpretations. Individual stations varied even within the same era. The [Transit Museum’s history of station tilework](https://www.nytransitmuseum.org/wp-content/uploads/2019/12/Miles-of-TilesPreandPost_COMBINED.pdf#page=29) and its [history of the IND](https://www.nytransitmuseum.org/wp-content/uploads/2026/03/DEEP-DIVE-REVISED-IND-100-years-3-22-26.pdf#page=2) give context for the three periods.

The [station library](src/mosaic/stations.ts) pairs each example with its reference. Compare the two lines and separate arrow at [81st Street](https://commons.wikimedia.org/wiki/File:81_Street_wall_vc.jpg) with the smaller second line at [Grand Av – Newtown](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg). The monarch is an original nod to the museum station’s [For Want of a Nail](https://www.mta.info/agency/arts-design/collection/for-want-of-a-nail). The editor draws every example from tile shapes so the lettering and artwork stay editable.

- **Early IRT** combines the rounded, nearly even strokes of [Columbus Circle](https://commons.wikimedia.org/wiki/File:Columbus_Circle_Mosaic_Tile.jpg) and [Columbia University](https://commons.wikimedia.org/wiki/File:116th_Street_Columbia_University_Mosaic_Tile.jpg) with a vine, bell flowers and rosettes inspired by [33rd Street](https://commons.wikimedia.org/wiki/File:33rd_Street_IRT_003.JPG).
- **Dual Contracts** takes the flared serifs, curved R, wedge separators and layered framing from [Prince Street](https://commons.wikimedia.org/wiki/File:Prince_Street_BMT_002.JPG). The background course follows each stroke before straight rows resume. [Paul Shaw’s account of Louise Fili’s reconstruction](https://www.printmag.com/featured/take-the-sva-train-louise-fili-s-homage-to-new-york-s-subway-signage/) illustrates why that extra course matters.
- **IND** uses an aligned grid, broad sans-serif capitals and a single band of larger squares. Compare [23rd Street](https://commons.wikimedia.org/wiki/File:IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg) with [46th Street](https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_46th_Street_Mosaic.jpg). The [IND color table](https://www.nycsubway.org/wiki/IND_Station_Tile_Colors) informed the palette choices. Try `23rd St.` for the raised, underlined suffix.

## Rendering and limits

You can keep editing while the preview updates. When a rendering step finishes, the editor can skip the remaining work for an older design. Closing Export before the render returns skips PNG encoding. If a browser worker stops unexpectedly, the next edit starts a new one.

Astro draws the three **Station style** examples [at build time](src/pages/styles/%5Bstyle%5D.avif.ts) using the same tile layout and proof renderer as the editor. Their fixed “NY” lettering never needs the editing workers. The editor reveals them after the first mosaic finishes or the name is cleared. Lazy loading lets the browser skip those images when you open a sign link.

For large mosaic previews and PNGs, up to three workers paint columns side by side. Each one lays out the entire wall before selecting its columns of pixels. Overlap gives a bevel or a shadow room to cross the join. The camera and brush both use the same column boundaries. Small previews, export proofs and SVGs use one worker each to avoid repeating the layout.

Signs start with measured lettering and local vector shapes. The Breda front uses those same segment paths to draw the LCD cells, illuminated strokes and their reflection under glass. The 3D models keep material detail anchored to the artwork as you change the frame. Emissive panels keep their highlights when the ambient light falls.

The front-facing models use the existing sign layouts. Three.js adds physical panels, glazing, mounting hardware and lighting. The Boeing and PCC blinds curve around their rollers. Light passes through the fabric behind each window, with a warmer lamp on the PCC. The chrome trim and reflected street stay separate from the backlight. BART and Siemens train displays share a glow layer drawn from the active LEDs. Six groups of lights illuminate the housing around the lettering. BART’s line color has a separate light so changing the destination leaves the square lit. The vehicles and station surroundings are illustrative. For example, the Richmond and Fremont examples use the suspended frame for lettering photographed on posts. The two California Street cable car examples show separate sections of [car 57’s roof board](https://commons.wikimedia.org/wiki/File:San_Francisco_Cable_Cars_55,_56,_and_57_-_San_Francisco,_CA.jpg). The photos in the library are references and the app draws the artwork locally.

For a mosaic, the worker calculates a relief map from the visible tile edges and grout. A straight-on camera keeps each joint in the same place at any depth, so the shader uses the full-resolution map directly for bevels, shadows and reflections. In both looks the curved glass pieces catch short reflections from the overhead strip, while the broader border tiles catch a softer band. The gloss control adjusts both. Warm ambient light fills the shadows without adding a reflection that moves with the crop. The worker samples fine grain in wall coordinates so a larger frame preserves the flecks in the mortar. An orthographic camera keeps the image aligned with the original tile indices for the paintbrush.

[Wall lighting](src/mosaic/walls/platform-depth.ts) uses the same wall coordinates for reflections and pools of light in every section of a large export. **Realistic** uses the station’s measurements when available. Other walls use platform lighting scaled to the tablet, with a higher reflection above short captions and diffuse light for platforms without a strip. Transparent exports use the bounds of the lettering and frame. **Illustration** skips those light pools, reflected fixtures and background blur. The editor keeps an explicit choice separate from a suggested look so each station can open with its own treatment. It sends the visible look with the artwork for rendering, export and sharing.

The Powell lightbox and Chinatown panels use a translucent diffuser in WebGL 2. The modern BART enclosure shows faint variations along its fluorescent tubes. The earlier dark Powell sign catches the platform lights above it. At Chinatown the panel casts light on the recess and nearby pipes. The camera faces the plate directly so its edges stay parallel while the platform behind it retains depth.

The 180 × 50 arrival board uses the same letter layout as its SVG. Three.js draws each lens and approximates the reflected red light with six point lights. Each follows the brightness and position of the lit cells in its part of the display. SVG downloads keep the editable front artwork.

Large downloads use adjacent sections of the same projection in a buffer of at most 2,048 × 2,048 pixels. The final PNG keeps the full requested dimensions. The plate texture is 2,624 × 432 pixels, so fine lettering has a limit at high magnification.

The browser worker lays out tile polygons in world coordinates. Standard IND capitals fit 15 courses of glass into 16 units. Smaller inscriptions use their own stroke widths and course counts. The [IND frame](src/mosaic/ind/frames.ts) selects the lettering, finish and exits independently of the [installed wall](src/mosaic/walls/catalog.ts). Changing that wall must preserve painted tile numbers. The renderer paints visible tile IDs and measures the distance to their boundaries to shade bevels and grout. Seeded color variation and shared corner offsets keep neighboring cuts aligned when the material changes. The SVG uses the same polygons. Some background pieces extend underneath the lettering.

The worker lays out the name first, then fits the wall to the actual pixel grid of the editor, export preview or download. Even a slab just outside a small panorama can shade the last row. The [rasterizer](src/mosaic/raster.ts) scans those tiles for shadows and wear. The [camera](src/mosaic/camera.ts) keeps a smaller margin of color and relief for bevels, reflections and the blur behind a pillar. A frame that fills the GPU’s largest texture uses overlapping sections so both sides of every seam have the same lighting. The editor and the PNG show only the requested area. The brush reads that same area of the tile map.

The [mosaic display](src/editor/mosaic-display.ts) keeps the finished canvas at its native size. The camera draws directly into that canvas. A PNG download uses its own canvas through encoding, so a 4,096 × 4,096 image needs no extra 64 MiB copy in JavaScript.

The editor fits the finished frame to the screen. When both dimensions exceed twice the physical display size, the editor filters a copy to two samples per display pixel in each direction. This keeps thin strokes from disappearing between the browser’s samples. The [zoom controls](src/editor/zoom.ts) restore the original pixels and keep the selected point in wall coordinates when the window changes shape. A replacement layout opens at full view. The brush always reads the original tile map. While a new layout renders, the old image stays zoomable but its tile map no longer accepts paint.

At library size, a pixel can cover more than one piece of glass. The [glass renderer](src/mosaic/glass-coverage.ts) samples the visible cuts on a finer grid in strips. It measures the area occupied by each color, bevel and joint. The brush still uses the center of the pixel. When the finer grid misses a narrow cut under the brush, the center contributes to the color too. The SVG uses the joint width for each size of glass.

On the small black captions, each letter is ink fired onto a glazed square. The [rasterizer](src/mosaic/raster.ts) measures the visible length of each color along nine horizontal lines per pixel. This preserves strokes narrower than a pixel in a preview. The brush picks the stroke at the center. The glaze beneath the ink supplies the relief and reflections. The [school directory](src/mosaic/walls/directory.ts) uses the same process to print its red arrows and black lettering on one enamel plate.

Mosaic names fit two lines of up to 24 characters each. Each destination also fits 24 characters. The app renders Latin A–Z, numerals, spaces and the marks `. , ' - & ! / ·`. Lowercase becomes uppercase, repeated spaces collapse and pasted curly apostrophes and long dashes become straight apostrophes and hyphens.

Custom PNG lengths accept whole numbers from 128 to 8,192 pixels. Exact dimensions also require an aspect ratio between 1:4 and 12:1. The renderer limits each PNG to 16,777,216 pixels to bound memory use. All rendering and downloads run locally.
