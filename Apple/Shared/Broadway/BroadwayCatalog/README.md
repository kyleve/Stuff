# BroadwayCatalog

A showcase app for BroadwayUI components.
It is the living catalog for the Broadway design system.

## Structure

- `Sources/` — app views and entry point (`BroadwayApp.swift`, `@main`).
- `Resources/` — bundled resources (asset catalogs, etc.).

## Build & run

Declared as a Tuist `.app` target (`com.stuff.broadway.catalog`, iPhone/iPad) in [`Apps/Project.swift`](../../../../Apps/Project.swift).
Generate the project with `./xcode --no-open`.
Then build/run the `BroadwayCatalog` scheme.
Run tests with `./test BroadwayCatalogTests`.
