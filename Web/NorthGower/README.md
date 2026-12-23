# North Gower

This standalone Astro workspace models a 1971 Opel GT and the streets around Michelangelo Court in North Gower, Ontario. The [map notes](src/world/data/README.md) record the City of Ottawa data, coordinate conventions and approximations.

The [car](src/car/opel.ts) is a hand-built Three.js model with an articulated body, wheels and rollover lamps. [Opel GT 1900 dimensions](https://www.auto-motor-und-sport.de/test/opel-gt-1900/technische-daten/) guided the scale and 2.43 m wheelbase. The [model-year guide](https://opelgtsource.com/system/notes/files/000/000/007/original/07OpelGTModelIdentification.pdf) informed the wheels, badges and rear lamps. Its handling is tuned for keyboard play.

## Play

From the repository root, run `./prototype start Web/NorthGower` and open the URL it prints in a WebGL 2 browser. Use `./prototype status Web/NorthGower` to find an existing server and `./prototype stop Web/NorthGower` to stop it. The static build contains the [surface textures](src/world/materials.md) and fonts. It needs no map keys or third-party services.

The game starts parked on Michelangelo Court. The road bends left onto Russvern Drive, which connects to Prince of Wales Drive. The map traces the same streets as the simulation. Select a road in the pause menu to move there and start a new trip. The game keeps no driving history after a reload.

| Control | Action |
| --- | --- |
| W A S D or arrow keys | Accelerate, steer, brake and hold the brake for reverse |
| Space | Handbrake |
| C | Switch between chase, hood and overhead views |
| Drag and scroll | Orbit and zoom in chase view |
| B | Hold to look back |
| H | Roll the headlights up or down |
| M or Escape | Pause or resume |
| R | Return to Michelangelo Court |
| F | Toggle full screen in supported browsers |
| V | Hide or restore the instruments |

On a touchscreen, hold a steering arrow and pedal together. Tap the map for the street selector and the speaker to hear the engine. Sound starts muted.

## Validation

From the repository root, use the pinned Node and root lockfile. Run `mise exec -- npm ci` after a lockfile change.

```sh
./prototype check Web/NorthGower
./prototype build Web/NorthGower
mise exec -- npm run test:unit --workspace stuff-north-gower
```

The Node tests use the same surveyed streets, obstacles and vehicle simulation as the browser. They can run without a GPU.

In a browser, drive past the first bend, brake and reverse. Check the moving map, trip distance, speed, gear, headlights and camera changes. Pause while accelerating and release the key before resuming. Verify that the car coasts and that Reset returns it to the initial street. Check a narrow touch layout in portrait and landscape.
