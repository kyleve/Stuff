# Catalog

[Catalog reads](Sources/installer_catalog.py) validate schema-3 app metadata, unique identities, channel names and build status.
Use `app_in` and `channel_in` to find existing entries and `build_order` to compare attempts.
[Installation rules](Sources/installer_installation.py) validate each channel and release against its repository and feed URL.
They also generate release tags, asset URLs, over-the-air manifests and install links.

Both [Website](../Website/README.md) and [Distribution](../Distribution/README.md) use these offline rules.
Only Distribution writes a catalog.
