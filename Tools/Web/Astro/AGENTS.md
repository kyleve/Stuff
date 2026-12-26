# Astro build support

Read the [module guide](README.md) and [repository contract](../../../AGENTS.md).

Keep the environment allowlist free of deployment credentials. Run Astro from the isolated workspace so that generated files cannot interfere with a live preview.

Run [launcher tests](Tests/test_astro_site.py) and [site selection](../../CI/Tests/test_web_selection.py). Check [Pages assembly](../../Pages/README.md) with a local catalog.
