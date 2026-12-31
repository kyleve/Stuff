# North Gower

This standalone Astro workspace lets you drive a 1971 Opel GT, a New York subway car, an Amsterdam tram, three generations of San Francisco light rail or a Powell–Hyde cable car through the streets around Michelangelo Court in North Gower, Ontario. The [map notes](src/world/data/README.md) record the City of Ottawa data, coordinate conventions and approximations.

The [car](src/car/opel.ts) is a custom metallic blue Three.js model with an ivory band following the wheel arches. The body leans under load, polished wheels turn on staggered tyres and both headlamps roll through 180 degrees. A red roll bar, exposed air cleaner and wood-rimmed steering wheel complete the custom build. [Opel GT 1900 dimensions](https://www.auto-motor-und-sport.de/test/opel-gt-1900/technische-daten/) guided the scale and 2.43 m wheelbase. The [model-year guide](https://opelgtsource.com/system/notes/files/000/000/007/original/07OpelGTModelIdentification.pdf) informed the badges and rear lamps. [Side and rear views](https://bringatrailer.com/listing/1971-opel-gt-13/), [open and closed headlamp views](https://bringatrailer.com/listing/1971-opel-gt-4/) and the [GT mechanism in the Opel service manual](https://opelgtforum.nl/downloads/service_manual.pdf#page=503) guided the shapes and movement. The game gives the car sportier handling than the original. It reaches 100 km/h in about six seconds, loses speed when you lift off the accelerator and straightens out quickly when you release a turn.

The [R68](src/r68/r68.ts) is modelled on Westinghouse-Amrail car 2924, one of the [single units](https://www.nycsubway.org/wiki/R-68_%28Westinghouse-Amrail%29_--_R-68A_%28Kawasaki%29). The [NYCT drawing](https://images.cf.nycsubway.org/images/cars/sheet-r68.jpg) supplies the 75-foot length, 54-foot truck centres, 34-inch wheels and door spacing. The [end](https://images.cf.nycsubway.org/images/i57000/img_57616.jpg), [sides](https://images.cf.nycsubway.org/images/i86000/img_86190.jpg) and [interior](https://commons.wikimedia.org/wiki/File:R68_D_Train_Interior.jpg) guided the recessed end door, fluted steel and seating. The models and sign artwork are drawn from scratch.

The game puts a full-width operating cab at both ends. The [head-on](https://commons.wikimedia.org/wiki/File:Franklin_Av_Fulton_td_(2026-02-08)_37a_-_BMT.jpg) and [three-quarter views](https://commons.wikimedia.org/wiki/File:NYCS_R68_Franklin_Shuttle.jpg) show the bowed face, rolled roof, hooked springs and three safety chains. The [front profile](src/r68/dimensions.ts) estimates the curvature from those views and a platform photograph at Prospect Park. The sides lean in above the waist, leaving the centre door upright behind the curved anti-climber plates. The [side window of car 2923](https://commons.wikimedia.org/wiki/File:R68_Franklin_Shuttle_002.jpg) shows the route disc beside the two destinations, with the flag below the number plate.

For this fictional assignment, the B Division car carries the [1 line’s terminals](https://www.mta.info/maps/subway-line-maps/1-line) on its side rollsign and a red 1 in both end windows. It runs at 80% scale (18.29 m long and 2.44 m wide) to fit a lane. The two trucks steer in opposite directions so it can turn at road intersections. Choose **Cab** with **C**, then hold **B** to look out the other cab.

![The end of car 2924 with the red 1, recessed door, chains and markers](docs/screenshots/cab-end.jpg)

## Amsterdam tram 3048

The [GVB 15G](src/tram/tram.ts) carries the blue and white livery of [3048 on line 5 at the Concertgebouw](https://commons.wikimedia.org/wiki/File:Amsterdam_Concertgebouw_GVB_3048_lijn_5_Jordaan_%2851456943606%29.jpg). The end and side displays read **5 Westergasfabriek**. The green and yellow route marker appears above the destination and on the vehicle badge.

The [GVB and CAF fact sheet](https://over.gvb.nl/content/uploads/2018/08/FactsheetGVBCAF15Gtram_NL-DEF.pdf) and [Traminfo dimensions](https://www.traminfo.nl/tramserie140.html) give the full-size tram a length of 30 m, width of 2.40 m and body height of 3.405 m. The [model dimensions](src/tram/dimensions.ts) place the first single door 2.89 m from the nose and the next double door 8.3125 m farther back. Each side has four openings. The 48 seats are split across five sections, with the raised pantograph on the first suspended section.

The [profile of 3049](https://commons.wikimedia.org/wiki/File:Amsterdam_Centraal_Station_Trams_2028_and_3049_%2852549905954%29.jpg) and [front of 3065](https://commons.wikimedia.org/wiki/File:%28NLD-North_Holland%29_GVB_CAF_Urbos_100_No.3065_19_2025-06-02.jpg) guided both cabs. The windscreen leans back about 20° from vertical. The outer tips of the lamps span about 62% of the body width. Those proportions are estimates from photographs. The [other end of a line 5 tram](https://commons.wikimedia.org/wiki/File:GVB_15G_op_lijn_5_-_Kopeindpunt_Marnixstraat.jpg) shows the marker lights. The [cab photographs](https://vervoerregio.nl/artikel/20240715-trambestuurder-louis-henning-lijn-25-is-een-vroeg-ke) guided the desk and controls. The screens on the desk are static artwork. Use the speedometer in the corner for live readings.

As with the R68, the game scales the body to 80% and adapts steering and braking for roads. The tram is 24 m long in the village and can reach 70 km/h. With **Follow tracks** off, steer when the leading cab reaches the corner. The [four joints](src/drive/articulation.ts) follow the curve as the tram rolls through it. The rear truck reaches the same bend about 16 m later. Stopping holds the shape of the tram. In reverse, the other cab leads and the sections roll back through the bend. The lights, cameras and clearance checks follow each section.

![Blue and white GVB tram 3048 on Michelangelo Court with the line 5 destination above the windscreen](docs/screenshots/gvb15g.jpg)

## San Francisco Muni

The garage spans [three generations of Muni Metro](https://www.sfmta.com/blog/muni-light-rail-through-years). The Boeing carries the [original J Church terminus at 30th Street](https://www.sfmta.com/blog/hooray-j-100-years-j-church). The Breda heads west on the [N Judah](https://www.sfmta.com/routes/n-judah) and the Siemens heads north on the [T Third](https://www.sfmta.com/routes/t-third-street). The signs set the scene. You can drive any route through North Gower.

| Game car | Destination sign | Details from reference photos |
| --- | --- | --- |
| Boeing 1221 | J Church · 30th St | The [orange stripe](https://commons.wikimedia.org/wiki/File:J_Church_train_at_Powell_station%2C_February_2000.jpg) wraps around the tapered doorway. Round lamps sit below the white rollsign. |
| Breda 1494 | N Judah · Ocean Beach | A [near-vertical windshield](https://commons.wikimedia.org/wiki/File:Muni_1436_at_Judah_and_La_Playa_loop%2C_July_2015.jpg) sits above a broad skirt. The doors have split windows. |
| Siemens S200 SF 2001 | T Third · Chinatown | The [red frame](https://commons.wikimedia.org/wiki/File:Muni_2001_at_Muni_Metro_East%2C_July_2017.JPG) follows the swept windshield around the corners of the cab. |

![Studio view of the game models with the Boeing, Breda and Siemens facing the same way](docs/screenshots/muni-cabs.jpg)

The [Boeing layout drawing](https://commons.wikimedia.org/wiki/File:US_Standard_Light_Rail_Vehicle_plan.svg) and [Transbay design criteria, figure 12.1 and table 12-3](https://www.tjpa.org/media/36058/download#page=110) informed the lengths and truck spacing. The [body builder](src/muni/dimensions.ts) works at full size. The game scales each car to 80% for the road. The Boeing is 17.8 m long in the village and the other two are 18.3 m. The windshield angles of 4.4°, 3.5° and 14.1° from vertical are estimates fitted to photographs.

Each car bends up to 25° at one joint above the centre truck. The [steering model](src/drive/articulation.ts) follows the leading truck’s path through the turn, including in reverse. In free steering, try the overhead camera and straighten the wheel halfway through a turn. The rear keeps turning until it reaches the same spot. Acceleration and braking differ by generation. All three top out at 80 km/h in the game.

![The orange J Church Boeing on Michelangelo Court with the route badge at the upper left](docs/screenshots/muni.jpg)

## Powell–Hyde cable car 28

Choose **Cable car** for the [outbound PH to Fisherman’s Wharf](https://www.sfmta.com/routes/schedule/PH). The [model](src/cable/powell.ts) uses the [Powell car dimensions](https://cablecarmuseum.org/archive/cars/C1.htm) at full size, 8.38 m long and 2.44 m across the running boards. [No. 28’s roster](https://www.streetcar.org/cablecars/28-no-28-muni-maroonlight-blue/) gives the 1.07 m track gauge and the 9.5 mph cable speed. Hold the accelerator to settle at about 15 km/h. The game lets you steer on the village streets and reverse with the grip released.

![The open benches, maroon sides, raised roof and Hyde Street board of No. 28 on Michelangelo Court](docs/screenshots/powell.jpg)

The [front](https://commons.wikimedia.org/wiki/File:SF_Cable_car_%2728%27_1301.jpg) and [platform side](https://commons.wikimedia.org/wiki/File:Powell-Mason_cable_car_28_at_Union_Square_20250521.jpg) guided the arched windows, centred headlight, running boards and scissor gate. The route boards and illustrated travel placards are drawn in [the game](src/cable/finish.ts). Truck spacing and platform lengths are estimates from the photos.

Press **C** for the [gripman’s position](https://commons.wikimedia.org/wiki/File:SF_Cable_car_grip_control_1301.jpg). The [grip](https://www.cablecarmuseum.org/the-grip.html) pulls back as you take up the cable and the [track brake](https://cablecarmuseum.org/the-brakes.html) moves separately. Hold **B** to look out from the conductor’s platform. The curb side stays open. Tap **Ring bell** or press [**E**](docs/screenshots/powell-help.jpg) at rest or in motion. The first ring also turns on vehicle sound.

## Lighting

The game combines two kinds of light. [Two overlapping shadow maps](src/world/materials.md#moving-shadows) and a reflection camera follow the selected vehicle. The [ground](src/world/materials.md#ground-light-and-vegetation), [walls and roofs](src/world/materials.md#light-on-buildings) use ray-traced skylight and reflected light calculated ahead of time. Baked sunlight takes over as live shadows fade into the distance. The browser shades the result with WebGL 2. No dedicated ray tracing hardware is required.

## Play

From the repository root, run `./prototype start Web/NorthGower` and open the URL it prints in a WebGL 2 browser. Use `./prototype status Web/NorthGower` to find an existing server and `./prototype stop Web/NorthGower` to stop it. The static build contains the [surface textures](src/world/materials.md) and fonts. It needs no map keys or third-party services.

On large displays the game renders up to 2.6 million pixels. If driving stays below 40 frames per second, the [renderer](src/resolution.ts) can reduce the 3D view to 1.8 million pixels. The instruments keep their usual resolution. Stopping or opening the conditions preview restores full detail.

The [loading screen](src/hud/loading.ts) counts scenery files as they finish loading. It then shows the game building the terrain and village, lighting the streets and rendering the first view. Those steps can take different amounts of time on each device. If loading fails, check your connection and WebGL 2 support, then tap **Try again**.

![The Opel GT above a progress bar showing 58% while the scenery loads](docs/screenshots/loading.jpg)

Tap the vehicle name in the upper left, press **G** or choose **Change vehicle** on the map. Pick a different vehicle to stop and swap, keeping the trip distance and conditions. Rail vehicles start on a nearby stretch of track with room for both ends. When steering freely, if the longer body would touch a building or road closure, the game looks for space along the same heading, then on the nearest street. Selecting the current vehicle or closing the chooser resumes the drive. The selection lasts through map jumps and resets until you reload.

![The seven vehicles in the chooser with the Powell–Hyde cable car selected](docs/screenshots/vehicles.jpg)

At a full stop, tap **Open doors** below the badge or press **O**. The four trams slide their right doors out along the body. The R68 slides them into pockets in the wall. The left doors stay closed even when looking back. Tap again to reverse the movement. The vehicle stays parked until the doors have shut.

![Siemens on Michelangelo Court with its right doors open, steps down to the road and the orange Close doors control](docs/screenshots/doors.jpg)

![R68 car 2924 on Michelangelo Court](docs/screenshots/r68.jpg)

The game starts with a side view of the GT parked on Michelangelo Court. Drag to look around the car or press **H** to roll the lamps up or down. The camera swings behind the car as you accelerate. The high and low points of the drive around Michelangelo Court and Russvern Drive differ by about 3.6 m. The tyres and camera follow the terrain, and gravity affects acceleration on slopes. The number beside North Gower is the elevation in metres above sea level. Dashed green lines on the radar mark footpaths and sidewalks. The curb drops across driveways.

![Blue and ivory GT on Michelangelo Court with a radar and street name at lower left, and speed and gear at lower right](docs/screenshots/drive.jpg)

**Local time** follows the sun in North Gower, even when the driver is in another time zone. The clock uses Ottawa time and handles daylight saving. The [solar calculation](src/world/sun.ts) uses the map origin, the device clock and [NOAA’s solar equations](https://gml.noaa.gov/grad/solcalc/solareqns.PDF). It runs offline without location access.

Tap the sunset icon or press **T** to pause and preview conditions. Pick **Day**, **Dusk** or **Night** to hold the light steady. **Sunset drive** runs from late afternoon into night over three minutes of driving time. The sunset and signals pause together, while the local clock follows real time. Select Sunset drive again to replay it. Lights come on at twilight. **H** overrides the car’s lamps until the next change in visibility.

**Rain** puts moving drops, tyre spray and a reflective film on the road. **After rain** keeps the puddles with better grip. **Fog** brings low banks of mist across the fields. Rain and fog switch on the headlights automatically. Allow more room to brake on wet stretches.

Weather and season start at **Clear** and **Summer**. You can change either without changing the clock. **Spring** brings young crops, **Autumn** turns the maples and leaves cut stalks in the fields, and **Winter** freezes Stevens Creek. Plough banks follow the streets and the rear tyres leave tracks. The GT takes longer to stop on compacted snow.

Choose **Snow** to switch to winter and start a shower. Pick **Clear** to stop the flakes and keep the snow cover. Selecting a warmer season during snowfall clears the weather.

Try **Dusk**, **After rain** and **Autumn** at **Roger Stevens & Fourth Line**. Tap **Drive** and watch the reflections change with the traffic lights. Switch to [a snowy night](docs/screenshots/snow.jpg) at the same junction to see how the headlights pick out the edges of the ploughed road.

![Conditions preview at Fourth Line with Dusk, After rain and Autumn selected](docs/screenshots/conditions.jpg)

| Control | Action |
| --- | --- |
| W / S or up / down | Accelerate or brake. Hold the brake to reverse. |
| A / D or left / right | Tap to move the switch one exit left or right. Hold to steer when off the tracks. |
| X | Cycle through exits, including the straight route at a crossroads |
| Space | Handbrake |
| G | Choose a vehicle |
| E | Ring the cable car bell and enable sound |
| O | Open or close the right passenger doors at a stop |
| C | Switch between chase, hood or cab, and overhead views |
| Drag and scroll | Orbit and zoom in chase view |
| B | Hold to look back |
| H | Switch headlights on or off |
| T | Preview driving conditions |
| M or Escape | Pause or resume |
| R | Return to Michelangelo Court |
| F | Toggle full screen in supported browsers |
| V | Hide or restore the instruments |

On a touchscreen, hold a pedal and tap an arrow to change tracks. For free steering, hold the arrow. Hold the round camera button to look back or see out through the other cab. Drag the scene to orbit, then pinch to zoom. With a mouse, drag and scroll. To see the R68 at platform height, drag up until the camera drops below the roof.

![Holding the round camera button to look out the other cab on a phone](docs/screenshots/touch.jpg)

Tap the map for the street selector and the speaker to hear your vehicle. Sound starts muted. The cable car’s rolling sound follows wheel speed, and you control each bell strike. The [effects](public/sounds/) were generated with OpenAI Sound. The motors loop continuously. The door sounds follow the slide and latch, even when you reverse partway through. The game loads sounds for the selected vehicle when you enable audio. The Opel blends idle, running and tyre sounds across four gears. The R68 has a compressor hum, speed-dependent traction whine and an air brake hiss. The 15G has electric motor and brake sounds. Each Muni car has its own traction sound. Listen for the 15G’s gong or the Muni bell when you pull away forward from a stop.

## Switch tracks

The R68, all four trams and the cable car follow fictional rails laid along the village streets. Try **Siemens** and choose **Russvern Drive** on the map. Press **C** for the cab. The first fork is 27 metres ahead. Keep left for Russvern or tap the sign to swing right onto **Michelangelo Court**.

![The Siemens approaching a fork on Russvern Drive with six metres left to change the switch. Amber lights lead right to Michelangelo Court.](docs/screenshots/switch.jpg)

The sign counts down to the switch. Tap it or press **X** to cycle through the exits. The orange line on the map and the amber lights between the rails show the selected route. When the leading end enters the junction, the sign moves on to the next choice. The rear follows through the same turn even if you set the next switch immediately.

The vehicle slows for tight bends and stops at the end of the track. Hold the brake to reverse. You can set switches while backing up. Turn off **Follow tracks** in Pause to steer freely. Changing modes stops the vehicle and keeps your trip distance. The Opel always steers freely.

![The pause map highlights the route in orange and shows Follow tracks switched on.](docs/screenshots/track-map.jpg)

## Find a street

Press **M** or tap the radar to pause. The orange arrow shows the car’s heading. Click a road or choose a destination to move the car and start a new trip. The game keeps no driving history after a reload.

**Street View** opens [Google Maps](https://developers.google.com/maps/documentation/urls/get-started#street-view-action) with the car’s position and heading. **Look Around** opens [Apple Maps](https://developer.apple.com/documentation/mapkit/unified-map-urls) at the same position. The nearest available panorama may be on a different street. The game works offline and shares these coordinates only if you open a link.

![The pause menu shows village streets, parking pins, the destination picker and the O shortcut for the right doors](docs/screenshots/map.jpg)

- **Stevens Creek** is the teal wave on Roger Stevens Drive. Look along the creek, then accelerate to turn the camera back towards the road. Blue lines on the radar follow the water. The four Stevens Creek bridges and three Taylor Creek bridges carry the car above the banks.
- **North Gower/Marlborough Public School** is the blue **S** on Church Street. Drive toward the covered entrance and follow the bend around the triangular lawn to the second exit.
- **Alfred Taylor Recreation Centre** is the blue **R** on Community Way. Start facing the hall, turn left towards the rink or drive out to the street and follow it east to the ball diamonds.
- **Mulligan’s parking lot** is the blue **P** above the intersection of Andrew Street and Fourth Line Road. The lot opens onto both streets.
- **Roger Stevens & Fourth Line** puts the car on the north approach to the lights. Look for the red brick Thomas Craig House on the left and the white spire of North Gower United Church ahead on the right. The 42-second signal cycle pauses while the map is open.
- **Michelangelo Court** returns to the start. Continue through the bend to Russvern Drive and follow it west to Prince of Wales Drive.

## Private preview

Build the static game and start its loopback server in one terminal. The server loads the finished build once, so local edits and rebuilds leave an ongoing drive alone. Restart the server to pick up a new build.

```sh
./prototype build Web/NorthGower
NORTH_GOWER_PORT=4372 mise exec -- node Web/NorthGower/serve.mjs
```

To share the build on your tailnet, check `tailscale serve status` for an unused HTTPS port. For example, if 8443 is available, run `tailscale serve --bg --https=8443 http://127.0.0.1:4372` and open the printed URL with Tailscale connected. Stop just that route with `tailscale serve --https=8443 off`, then stop the loopback server with Control-C.

## Native assets

The Apple app reads a local copy of the surveyed streets, terrain, all seven vehicles and village geometry. It can build offline without installing Node or starting a server. After changing the models or their source data, start this workspace with `./prototype start Web/NorthGower` and use the port from `./prototype status Web/NorthGower` in the following command.

```sh
mise exec -- ruby Web/NorthGower/export-apple.rb <port>
```

The [exporter](export-apple.rb) runs the [game’s model builders](src/bake/native.ts) in Playwright Chromium. Catalog version 10 includes the [street tracks](src/rail/network.ts), ordered junction exits, rail meshes and switch lights. The [journey](src/rail/journey.ts) and the Apple game use the same measured curves to position the [trucks](src/rail/runningGear.ts) and draw the route. The Powell model has separate grip and brake pivots and a rear camera position. The catalog records how far each [door panel](src/car/doors.ts) moves across and along its section. The exporter applies the same scale and orientation to that travel as to the closed panel. This keeps each door and its shadow on the curb side when the rear sections turn. The exporter also copies the vehicle previews and sound effects. It stages every download and texture before replacing changed resources together. Commit the updated files under [NorthGower/Resources](../../Apple/Apps/NorthGower/Resources/) with the source change. The [survey test](tests/bake.test.ts) checks the saved curves, obstacles, starts, handling, pivots, windscreens and lamps against the running game’s inputs. It checks for a clear passage through all 19 right-side entrances in the vehicle and shadow meshes, measures the glass at both ends of each Muni car and checks that the bellows still cover the joint at full lock.

## Validation

From the repository root, use the pinned Node and root lockfile. Run `mise exec -- npm ci` after a lockfile change.

```sh
./prototype check Web/NorthGower
./prototype build Web/NorthGower
mise exec -- npm run test:unit --workspace stuff-north-gower
mise exec -- npm run test:browser --workspace stuff-north-gower
```

The Node tests use the same surveyed streets, obstacles and vehicle simulation as the browser. They can run without a GPU. They check the North Gower sun, changes in road grip, winter access, tyre tracks, both traffic lanes, clearance for every vehicle at map starts, the route to each garage, the parking lot exits, the creek crossings and the timing of the signals.

The browser suite uses the pinned Playwright Chromium shell and a fresh static build on loopback port 4373. It uses Metal on macOS and SwiftShader on other hosts. Install the shell once with `mise exec -- npx playwright install --only-shell chromium`. It covers the local clock from a different time zone, lighting and snow previews, wet driving without floating-point render targets, loading progress, a failed download, rotation during startup, keyboard input, two simultaneous touch contacts, interruption, graphics failure and recovery in the assembled game. The keyboard test selects each Muni car, checks its route and switches cameras. A phone test delays the tram gong download until the first departure, then checks a second departure and a sound toggle in motion.

In a browser, drive past the first bend, brake and reverse. Check the moving map, trip distance, speed, gear, headlights and camera changes. Pause while accelerating and release the key before resuming. Verify that the car coasts and that Reset returns it to the initial street. Check a narrow touch layout in portrait and landscape.

For a repeatable performance comparison, set **Dusk**, **After rain** and **Summer**. Choose **Roger Stevens & Fourth Line**, leave the dashboard visible and accelerate straight through the junction from rest for 4.6 seconds. Repeat at **Stevens Creek** to exercise both reflections at once. Keep the viewport, device scale and CPU settings the same between builds. Compare frame intervals and the actual drawing buffer size after the preview closes. A fast desktop can reach the display's refresh limit on both builds.
