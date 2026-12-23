# Installer rendering

Read the [module guide](README.md), [installer rules](../AGENTS.md) and [repository contract](../../../AGENTS.md).

- Show only main installs on the homepage. Put PR builds under their app's page.
- Load artwork from registered paths in the trusted checkout. Keep missing historical details explicit.
- Share deterministic examples through [Fixtures](Fixtures/installer_update_fixtures.py). TypeScript tests, previews and WebKit all read them.
  Keep private tests out of the renderer and its cache key.

Run the [site cases](Tests/test_installer_update_site.py) and [website checks](../../../Web/InstallerKit/README.md) after changing the presentation data.
