# Installer registration

Read the [module guide](README.md), [installer rules](../AGENTS.md) and [repository contract](../../../AGENTS.md).

- Keep registry reads independent of signing, publication, rendering and provider routing. An icon lookup or CI comparison must work without loading those implementations.
- Accept historical presentation metadata when enumerating artwork. A record with no current signing policy cannot authorize an archive.
- Keep both old and new renderer paths in the input rules while comparisons span a move. The cache and native selection must use the same registered icons.

Run the [registration cases](Tests/test_installer_apps.py) and the [snapshot cache tests](../../../.circleci/Tests/test_installer_snapshot_fixture.py) when changing input discovery.
