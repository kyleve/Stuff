# North Gower

This standalone Astro workspace models a 1971 Opel GT and the streets around Michelangelo Court in North Gower, Ontario. The [map notes](src/world/data/README.md) record the City of Ottawa data, coordinate conventions and approximations.

## Validation

From the repository root, use the pinned Node and root lockfile. Run `mise exec -- npm ci` after a lockfile change.

```sh
./prototype check Web/NorthGower
mise exec -- npm run test:unit --workspace stuff-north-gower
```

The Node tests use the same surveyed streets, obstacles and vehicle simulation as the browser. They can run without a GPU.
