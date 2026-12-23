# Astro build support

The [shared launcher](Sources/astro_site.py) resolves the pinned toolchain and prepares isolated workspaces. Call `stage_workspace` inside `build_directory` after `mise exec -- npm ci`. Pass `build_environment()` and the site’s prepared inputs to `run_build`. Validate the result with `site_files` before publishing it.

Builds share the installed dependencies. Each invocation owns its generated Astro and Vite state.
