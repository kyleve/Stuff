# Offline release data

Read the [module guide](README.md), [installer rules](../AGENTS.md) and [repository contract](../../../AGENTS.md).

- Keep catalog parsing and release identities usable without credentials or imports of Distribution, Signing or Website.
- Bind every URL to the registered app, channel, run and attempt. Published and historical releases share these checks.
- Preserve older releases that lack optional build details and PR titles. Validate the fields whenever present.

Check [installation policy](Tests/test_installer_installation.py) and [offline Pages assembly](../../Pages/Tests/test_publication.py).
