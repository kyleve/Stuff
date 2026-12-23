# Pages assembly

Read the [module guide](README.md), [tool rules](../AGENTS.md) and [repository contract](../../AGENTS.md).

- Keep workspace discovery data-only. CI must read a proposed tree without running any package scripts.
- Keep credentialed catalog and atlas access in the trusted deployment steps. The builders run on a trusted checkout with an explicit environment. They never receive publication credentials.
- A retry can check out a different revision of main. Keep the deployment-only flag on Pages so an older workflow cannot upload only the installer.
- Validate every contribution before exposing the combined directory. Keep the Flyover size check after composition, since all sites share one budget. Run the [Pages group](README.md) with local catalogs and fake releases.
