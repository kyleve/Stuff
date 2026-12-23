# Installer tooling

Read the [installer guide](README.md), [tooling rules](../AGENTS.md) and [repository contract](../../AGENTS.md).
Use qualified imports within `Tools.InstallerKit`. Keep package initializers free of controller imports. The offline renderer and CI selection both read registration data.

## Publication

- Load schemes, signed targets and identities from the trusted controller's [.github/installer-apps.json](../../.github/installer-apps.json) through [Registry](Registry/README.md).
  The selected source supplies project inputs. Never load its Fastfile or Gemfile for a privileged operation.
- Derive bundle identifiers from the generated build settings and verify the host against its registration.
  Pass the app ID through every handoff. Scope artifacts, tags, manifests and pages to that ID.
  Preserve other apps and channels on writes. An app ID cannot change its bundle identifier.
- Deploy the catalog with the exact-build manifests. Retain history for retired channels and omit their install manifests.
  Keep signing credentials and archive enablement out of the site build. [Pages](../Pages/README.md) owns deployment.
  A missing publication branch permits an empty schema-3 catalog. Fail on an unreadable or invalid catalog, including a missing file on an existing branch.
  See the [publication tests](../Pages/Tests/test_publication.py).

## Validation

Run `python3 -m Tools.Testing.tool_tests --group InstallerKit` for all five modules.
Use fake services and temporary files for publication tests.
