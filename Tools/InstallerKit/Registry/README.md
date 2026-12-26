# Registry

[App registrations](../../../.github/installer-apps.json) supply the identities and build settings used by setup, signing and distribution.
[The registry reader](Sources/installer_apps.py) exposes `load_app` and `load_apps` for those operations.
`load_site_apps` reads presentation data for a site build, including registrations that predate the current signing schema.
[The input reader](Sources/installer_inputs.py) enumerates registered artwork from a checkout or a pinned tree and identifies inputs for the installer HTML.

Run `python3 -m Tools.InstallerKit.Registry.Sources.installer_apps --descriptors` from the repository root to inspect the normalized descriptors.
See [adding an app](../README.md) for the complete setup.
