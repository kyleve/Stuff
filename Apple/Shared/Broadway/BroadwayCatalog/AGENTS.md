# BroadwayCatalog – Module Shape

See [README.md](README.md) for the BroadwayUI showcase app.

Read the root [`AGENTS.md`](../../../../AGENTS.md) and the group [`../AGENTS.md`](../AGENTS.md) first.

## Scope

- **Put app-specific views here, not in BroadwayUI.** Resources bundle through the `Resources/**` glob in [`Apps/Project.swift`](../../../../Apps/Project.swift).
- **Declare a Tuist `.app` target** (`com.stuff.broadway.catalog`) for iPhone and iPad destinations.

## Testing

Run `./test BroadwayCatalogTests`. The [group testing contract](../AGENTS.md#testing) owns this app's shared-host exception and backlog link.
