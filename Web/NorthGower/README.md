# North Gower

This standalone Astro workspace models a 1971 Opel GT and the streets around Michelangelo Court in North Gower, Ontario. The [map notes](src/world/data/README.md) record the City of Ottawa data, coordinate conventions and approximations.

The [car](src/car/opel.ts) is a hand-built Three.js model with an articulated body, wheels and rollover lamps. [Opel GT 1900 dimensions](https://www.auto-motor-und-sport.de/test/opel-gt-1900/technische-daten/) guided the scale and 2.43 m wheelbase. The [model-year guide](https://opelgtsource.com/system/notes/files/000/000/007/original/07OpelGTModelIdentification.pdf) informed the wheels, badges and rear lamps. Its handling is tuned for keyboard play.

## Validation

From the repository root, use the pinned Node and root lockfile. Run `mise exec -- npm ci` after a lockfile change.

```sh
./prototype check Web/NorthGower
mise exec -- npm run test:unit --workspace stuff-north-gower
```

The Node tests use the same surveyed streets, obstacles and vehicle simulation as the browser. They can run without a GPU.
