# North Gower

A Swift and Metal driving game for iPhone and Mac Catalyst. The 1971 Opel GT starts outside the double garage on Michelangelo Court. The vehicle badge also offers New York R68 subway car 2924, Amsterdam GVB tram 3048, three generations of Muni light rail and San Francisco cable car 28. All seven models, the map and the sounds travel with the app. It works without a server, map credentials or location permission.

The [web game](../../../Web/NorthGower/README.md#native-assets) owns the models and the [survey notes](../../../Web/NorthGower/src/world/data/README.md). Run its exporter when a source model changes. No browser code runs in the app.

## Run it

Use the [pinned Xcode version](../../../.xcode-version) on a Mac. Run `./ide --no-open` from the repository root, select the **NorthGower** scheme in `StuffApps.xcworkspace` and run on an iPhone or **My Mac (Mac Catalyst)**. The iPhone target inherits the repository’s [minimum system version](../../../Tuist/ProjectDescriptionHelpers/ProjectSettings.swift). For a physical phone, use your development team and a development profile for `com.stuff.northgower`. Set the team for this checkout with `./ide --no-open --team-id TEAM_ID`.

For a locally signed Mac build, run the following after generation.

```sh
mise exec -- tuist xcodebuild build -workspace StuffApps.xcworkspace \
  -scheme NorthGower -configuration Release \
  -destination 'generic/platform=macOS,variant=Mac Catalyst' \
  -derivedDataPath "$TMPDIR/NorthGower" CODE_SIGN_IDENTITY=-
open "$TMPDIR/NorthGower/Build/Products/Release-maccatalyst/NorthGower.app"
```

The Catalyst product can inherit a newer minimum OS from the build SDK. For local testing on macOS 27.0 with Xcode 27.2, append `MACOSX_DEPLOYMENT_TARGET=27.0 IPHONEOS_DEPLOYMENT_TARGET=27.0` to the build command. Apply the override to that Catalyst build, including its libraries. Leave the shared deployment settings alone.

## Drive

![The Opel at the double garage on Michelangelo Court](Screenshots/garage.jpg)

Tap the badge at the upper left, choose **Change vehicle** on the pause screen or press **G** on a keyboard. The vehicles share a trip counter and the same driving conditions. Changing vehicles stops you and releases the pedals. On tracks, you start on a nearby section with room for the whole vehicle. In free steering, if the longer vehicle would hit a tree, a building or a barrier, the game looks for space nearby. Reset and map jumps keep the chosen vehicle and start a fresh trip.

![The iPhone garage with the Powell–Hyde cable car selected](Screenshots/vehicles.jpg)

Choose **Cable car** for [Powell–Hyde 28 to Fisherman’s Wharf](../../../Web/NorthGower/README.md#powellhyde-cable-car-28). It runs at full size with a top speed of about 15 km/h. The grip and brake handles move independently. Switch to the cab camera to stand between the open benches. Hold the look-back control for the conductor’s view from the other end. Tap [**Ring bell**](Screenshots/powell-help.jpg) or press **E** to ring at any speed and turn on sound. The curbside platforms stay open.

![Cable car 28 and the Ring bell control on iPhone](Screenshots/powell.jpg)

At a full stop in a tram or the R68, tap **Open doors** under the badge or press **O**. The doors open on the right, including on the rear sections. The chase camera turns toward the curb unless you have already adjusted it. Tap **Close doors** before pulling away. Another tap during the slide reverses the movement. You can find a reminder under [Controls in the pause menu](Screenshots/door-help.jpg).

![The same stop on iPhone before and after opening the Siemens doors. Arrows mark the nearest doorway.](Screenshots/doors.jpg)

The [R68 model and references](../../../Web/NorthGower/README.md) use the proportions of a 75-foot New York subway car. At 80% size it measures 18.29 metres over the couplers. Both trucks steer to make turns possible on village streets. The game gives it a full-width cab at each end and a fictional red **1** assignment.

![Car 2924 on Michelangelo Court in daylight](Screenshots/r68.jpg)

The [Amsterdam 15G](../../../Web/NorthGower/README.md#amsterdam-tram-3048) shows **5 Westergasfabriek**. With **Follow tracks** off, steer when the leading cab reaches the corner. Its five sections follow the curve in sequence, with the rear truck reaching the bend about 16 metres after the front. Stopping holds the bend. In reverse the other cab leads. On narrow screens, tap the **5** and its arrow to reopen the vehicle chooser.

![GVB tram 3048 on Michelangelo Court with the green and yellow 5 at the upper left](Screenshots/gvb15g.jpg)

Use the overhead camera to watch the rear clear a corner. Here the driver turns from Michelangelo Court onto Russvern Drive. The distances include the approach. At 43 metres the front is straight, but the rear is still rounding the bend.

![Four overhead views of the tram entering the turn, crossing the junction and straightening out on Russvern Drive](Screenshots/tram-turn.jpg)

The [San Francisco Muni cars](../../../Web/NorthGower/README.md#san-francisco-muni) each have a single joint over the centre truck. Choose **Boeing** for the J Church to 30th Street, **Breda** for the N Judah to Ocean Beach or **Siemens** for the T Third to Chinatown. From chase view, tap the camera twice to watch the rear cab follow the front around the corner.

![The Boeing, Breda and Siemens on the same stretch of Michelangelo Court in daylight on iPhone](Screenshots/muni.jpg)

On iPhone, hold a pedal and tap an arrow to change tracks. For free steering, hold the arrow. The orange pedal accelerates. Hold the brake through a short stop to reverse. Hold the round camera button to look back. The other round button sets the handbrake. With VoiceOver, double-tap the route sign to change tracks. Double-tap a pedal or free steering button once to hold and again to release. Drag the view to orbit, then pinch to zoom. With the train parked, drag upwards to lower the view to platform height. The camera follows the vehicle when you pull away.

![The iPhone controls as the Opel heads down Michelangelo Court](Screenshots/driving.jpg)

On Mac use the keyboard, then drag and scroll to adjust the chase camera. The instruments stay in the lower corners, leaving the road clear of touch controls.

![Mac Catalyst at the same garage in daylight](Screenshots/mac.jpg)

| Keys | Action |
| --- | --- |
| W / S or up / down | Accelerate or brake. Hold the brake to reverse. |
| A / D or left / right | Tap to move the switch one exit left or right. Hold to steer when off the tracks. |
| X | Cycle through exits, including the straight route at a crossroads |
| Space | Handbrake |
| G | Choose a vehicle |
| E | Ring the cable car bell and enable sound |
| O | Open or close the right passenger doors at a stop |
| C or B | Cycle chase, hood or cab, and overhead cameras with C. Hold B to look back from the other end. |
| H | Switch the headlights on or off |
| V | Show or hide the instruments |
| T | Preview the light, weather and season |
| M, P or Escape | Pause and open the map, or resume |
| R | Return to the garage |

The cab camera sits behind the right-hand windscreen in the R68 and over the centre of the desk in the 15G and the Muni cars. Hold the round camera button or **B** to look through the cab at the other end.

![The operator’s view along Michelangelo Court](Screenshots/cab.jpg)

Tap the speaker for the Opel’s engine, the R68’s compressor and air brakes, the 15G’s departure gong, the Muni cars’ traction motors and bells or the cable car’s wheel rumble. On trams and the R68 the speaker also enables the door sounds. Pausing during a slide freezes the motion and resuming picks up the sound at the same point. The sound, pedals and trip pause when the game loses focus. The loading bar follows actual preparation stages, including the first frame reaching the GPU.

![Starting the village and loading textures](Screenshots/loading.jpg)

## Switch tracks

The R68, Amsterdam tram, three Muni cars and Powell–Hyde cable car start on fictional rails through North Gower. Try **Siemens**, tap the radar and choose **Russvern Drive**. Switch to the cab camera for a view of the first fork.

Tap the route sign or press **X** before the distance reaches zero. The sign cycles through the available exits. You can also tap a left or right arrow to move one exit at a time. The amber lights and orange line on the map show which way you’ll go.

![The same iPhone cab five metres before the switch. Left stays on Russvern Drive. Right takes Michelangelo Court.](Screenshots/switches.jpg)

When your cab reaches a switch, the sign advances to the next junction. The rest of the vehicle follows the cab through the turn. The vehicle slows for sharp curves and stops at the end of a line. Hold the brake to back out. The sign now shows choices for the other end.

You can turn off **Follow tracks** in Pause. Changing modes stops you and keeps the trip counter. The Opel always steers freely.

![The iPhone pause map shows the orange route and the Follow tracks control below Change vehicle.](Screenshots/track-map.jpg)

## Explore

Tap the radar, then tap a road or choose a destination to start a fresh trip on the nearest suitable track or in the correct lane. The map includes Stevens Creek, North Gower/Marlborough Public School, Mulligan’s parking lot and the recreation centre. **Street View** and **Look Around** send the simulated position to Google or Apple only when you open the corresponding link. Availability varies by street.

![Roads, streams, parking pins and the destination picker](Screenshots/map.jpg)

For reflections, try **Roger Stevens & Fourth Line**, **Dusk**, **After rain** and **Autumn**. The live preview holds the trip and signal cycle still. **Local time** follows the sun in North Gower, even if the device uses a different time zone. **Sunset drive** lasts three minutes of active driving. **Snow** sets the season to winter. Switch to clear weather to stop the flakes and keep the snow on the ground.

![Wet roads in the live conditions preview at Fourth Line](Screenshots/conditions.jpg)

Choose **Drive** to use those conditions. The signals resume and their reflections update with the traffic lights.

![Looking down Fourth Line Road in autumn just after rain](Screenshots/dusk.jpg)

## Development

Run `./test NorthGowerTests` for the survey, driving, input and rendering checks. The app-hosted tests use their own Metal output targets. They skip the normal game at launch so a second village does not compete for GPU memory. Launch the app directly to play afterward.

If **Drive unavailable** appears, use **Try again** to start a new loading attempt. A [missing village or car](Screenshots/retry.jpg) on every attempt can indicate an incomplete bundle. Check that the exported catalog and scene files are present, then rebuild the app.

Swift owns the simulation. The renderer consumes a snapshot of the drive, updates nearby scenery and renders the car, shadows, road and water reflections into a Metal surface. Only that surface changes resolution during sustained slow frames. The instruments and controls keep their native resolution. The map and vehicle chooser stop the frame loop. At rest a clear or wet scene can hold the last image, letting the wind settle. The camera, signals, local sun, open water and active weather can still trigger fresh frames. Changing the selected track also redraws a parked cab so its switch lights stay in sync with the map. A conditions preview finishes its reflections and holds until a selection, local minute or window size changes. Loading and driving both wait for a drawable.

## Local scene files

The exporter writes a versioned catalog and independently compressed raw DEFLATE streams in little-endian order. The first four bytes of `Catalog.ng` give the decompressed JSON length. Its slices store file offset, compressed length and decompressed size in bytes. Catalog version 10 includes the [web game’s street tracks](../../../Web/NorthGower/src/rail/network.ts) and junction exits in approach order. [RailJourney](Sources/Game/RailJourney.swift) remembers switches in both directions while driving. [RunningGear](Sources/Game/RunningGear.swift) fits each vehicle to the same curves used by the map.

- `Village.ng` holds all seven vehicles, scenery tiles, rails, switch lights, bridge decks, signals, water and tree templates. Each vehicle has its own full mesh and a lighter silhouette for both shadow maps. The detailed and shadow meshes share pivots, including the R68’s trucks and four wheelsets. Both meshes, cab views, lights and ground contacts follow the same moving sections. The cable car has grip and brake pivots and a separate conductor’s view. The catalog also stores the door travel for each section in the detailed and shadow meshes. Metal applies that displacement before the section turns. Each Muni car has one central pivot. Only the 15G has intermediate links between its cabs and centre section. The catalog also records the dimensions, handling, camera and lamp locations and clearance probes used by each vehicle. Each mesh has 28-byte vertices followed by 32-bit indices. Draw offsets count indices.
- `Terrain.ng` holds ground heights, planting sites, light-independent road masks, lane records, decals and the distant survey. A one-metre apron around each close road tile lets adjacent tiles filter across their shared edge.
- `Groves.ng` holds transforms and colours for surveyed limbs and leaf clusters. Winter reuses those transforms for bare twigs. `Winter.ng` adds the plough banks.

The [bundled credits](Resources/Credits.txt) identify the public survey and material sources. Open **Sources and licences** on the pause screen for these notices, the model tooling and the linked software.

![The in-game sources and licences panel](Screenshots/credits.jpg)

The models and traffic are illustrative. This game is unsuitable for navigation.
