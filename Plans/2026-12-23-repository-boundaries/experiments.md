# What broke when we took an input away?

[Summary and limits](02-boundary-trials.md) · [Inventory](inventory.md) · [Implications for tools](research.md)

The most useful result was a passing one. We produced the same 12 installer pages with an installed Python distribution, a directory of prepared data and an isolated copy of the Astro site. A missing icon stopped the producer. A missing input stopped the consumer. That gives [the first package change](03-installer-handoff.md) a concrete target.

The experiments ran on Apple silicon on December 23. All temporary projects used copies of [`04ee60039`](https://github.com/kyleve/Stuff/tree/04ee600398a170de52c5b326573f2a8fbb910a63). No publishing, signing, production packaging, reference edits or dependency updates. Trials used Python 3.12.16, uv and uv_build 0.14.0, Ruby 3.4.10, Bundler 2.6.9, Minitest 5.25.4, Node 24.22.0, npm 11.19.1 and Turbo 2.11.17. These are trial versions. The baseline used the root npm lock and hydrated artwork.

## Can the installer site consume an artifact?

**Today.** [TypeScript tests](../../Web/InstallerKit/tests/site-data.test.ts) start a Python interpreter in the repository. A separate [native fixture builder](../../Tools/Tests/Fixtures/installer_update_site_snapshots.py) calls the Pages renderer on synthetic catalogs and inlines the resulting CSS and artwork. That renderer imports the catalog writer. Moving the TypeScript test under another directory leaves all those reads intact.

**Trial.** Prepare the nine existing scenarios outside the site. Supply a JSON array to Node. Supply one directory per scenario to the existing Astro project. Convert its built pages with the existing inliner. This trial used test data only.

```mermaid
flowchart TB
    inputs["Registration display fields<br/>artwork and nine catalogs"] --> producer["Installed presentation package"]
    producer --> json["unit.json"]
    producer --> prepared["site.json and public files<br/>per scenario"]
    json --> node["4 TypeScript tests"]
    prepared --> astro["Astro site<br/>no Tools or Git checkout"]
    astro --> inline["Existing offline inliner"]
    inline --> bundle["12 pages for WebKit"]
```

| Controlled change | Observed result |
| --- | --- |
| Copy only InstallerKit's workspace and run its existing tests | Python could not import `Tools`. Restoring Tools and a Git marker was sufficient. |
| Keep every TypeScript assertion. Replace the child process with a file read | Four passed with Node restricted to the site and child processes disabled. Omitting the JSON failed with `ENOENT`. |
| Remove the registered Where icon before the producer runs | The installed producer failed reading the missing PNG. |
| Point Astro at an absent `site.json` | Build failed with `ENOENT`. |
| Pass the complete handoff through the renderer and existing inliner | 12 of 12 named HTML strings and the 19,340,227-byte JSON file matched exactly. Ten pages included inline PNG artwork. |
| Change only the installer page color from `#f5f5f7` to `#196283` in the original renderer | All 12 pages contained the new CSS. |
| Separately add a temporary Flyover stylesheet import to the original installer layout and change Flyover's accent | All 12 pages changed. The native fixture depends on what the renderer can read. |

The output SHA-256 was `f9e06371df17e21104b2263b90da75f71a7b8bcb3e5012cb3ca56f4b1aa7fd30` in both runs. The `InstallerSiteSnapshots.json` actually embedded in `ToolsSnapshotTests.xctest` by the full native run had the same length, page count and digest. To check this, take the generated file path from the snapshot build log and run `shasum -a 256` on it. The comparison is of the input to WebKit. Actual screen captures use the existing image tolerances.

The intermediate directory had 92 files totalling 10,225,478 bytes. It included repeated per-scenario assets. Keep this temporary on a worker until moving it between machines shows a benefit.

### Reproduce the handoff

1. In a disposable checkout, run `mise exec -- npm ci` and `python3 -B -m Tools.Tests.Fixtures.installer_update_site_snapshots --output "$tmp/original.json"`. For the color cases edit only `--page` in [site.css](../../Web/InstallerKit/src/styles/site.css), or restore it and add `import '../../../Flyover/src/styles/tokens.css'` in [SiteLayout.astro](../../Web/InstallerKit/src/layouts/SiteLayout.astro) before editing `--accent` below.
2. Make one `installer-presentation` distribution using the Python recipe below without the workspace dependency. Under `src/installer_presentation` keep [installation](../../Tools/InstallerKit/installer_installation.py) and [site data](../../Tools/InstallerKit/installer_site_data.py). Copy `release_tag` and `asset_url` from `github_releases`, `BuildStatus` and `read_catalog` from `installer_update_feed`, and `validate_app_id`, `validate_metadata`, `AppPresentation`, `presentation` and `registered_presentations` from `installer_apps`. Use package-relative imports. Pass the registration map and absolute artwork root into `prepare_site` and the latter into `app_artwork`. Remove checkout discovery and implicit loading. Keep the existing path and content checks.
3. Run `uv lock` and `uv sync --locked --no-editable` in that package, then run the installed interpreter with `-I` outside it. Supply a copy of [the scenario factory](../../Tools/Tests/Fixtures/installer_update_fixtures.py) using the new imports. Pass only `id`, `name`, `bundleIdentifier` and `site` from each registration plus the referenced images. Associate the validated presentations with their bundle identifiers. For each scenario write `PreparedSite.data` as `site.json` and `PreparedSite.files` beneath `public/`. Repeat with an empty registration map for the array in `unit.json`, matching the existing unit setup.
4. Stage only the InstallerKit site and locked npm dependencies. The dependency install used the root package and lock and the three workspace manifests without sibling sources. Put `unit.json` beside the Node test, replace its Python invocation with `JSON.parse(readFileSync(new URL('./unit.json', import.meta.url), 'utf8'))` and run `node --permission --allow-fs-read="$PWD" --test-isolation=none --test tests/site-data.test.ts` from the site.
5. Use the [production staging layout](../../Tools/InstallerKit/installer_update_site.py) for each prepared directory. Link the site's package and TypeScript manifests and installed modules. Set `INSTALLER_SITE_DATA`, `INSTALLER_SITE_PUBLIC`, `INSTALLER_SITE_WORKSPACE` and `INSTALLER_SITE_CACHE` to that directory's file, public folder, root and cache. Run the pinned Astro build with the site config and this root. Apply the fixture builder's `pages` case table and `offline_html` to the built files. Serialize with `json.dumps(pages, ensure_ascii=False).encode()` and compare with `cmp`.

This was a controlled extraction, including small import and argument edits. It did not test every registered app, the CLI bootstrap, live Pages, or a build against a hostile source tree. The regular native run used the production producer. Byte equality at the file consumed by WebKit is the comparison here. [Node's permission model](https://nodejs.org/api/permissions.html) limits accidental access. The full Astro build ran with ordinary host permissions.

## Can a workspace tool see a real cross-language dependency?

[The #814 reader](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped) was synthetic. The last row below uses a **real, unmodified consumer**. [Flyover's catalog test](../../Web/Flyover/tests/catalog.test.ts) reads [a native manifest](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) outside all three npm workspaces.

Each cell reports which *site unit commands* appeared in Turbo's dry run. F is Flyover. I is InstallerKit. A dash means neither. The synthetic data-only package has no runnable unit script. Mosaic was absent throughout.

| One-file edit | Force the commands | Default packages | Task inputs | Plus dependency order | Explicit file inputs |
| --- | --- | --- | --- | --- | --- |
| Private Flyover CSS, no reader | F 15/15, I 4/4 | F | F | F | F + I |
| Same CSS, reader only on target and merge | F 15/15, I 4/5 | F | F | F | F + I |
| Shared CSS exported by a package declared by both | F 15/16, I 4/5 | F + I | — | F + I | F + I |
| Real fixture version changed to 999 | F 14/15, I 4/4 | — | — | — | F |

The last column hardcodes the reads **including in the control**. It fixes both missing consumers and runs an unnecessary site on the private change. The lesson is to make these declarations part of what actually supplies the files. A second list kept just for CI can drift again.

### Reproduce the affected runs

Use a temporary Git history with the same source, a root `packageManager` of `npm@11.19.1` and `turbo.json` containing `{"tasks":{"test:unit":{"cache":false}}}`. Install Turbo outside the repository. Ignore `node_modules`, `.turbo` and Python caches. Commit configuration before branching. Keep identical configuration across the two compared commits.

- Create a topic changing only `--accent: #3157e8;` to `--accent: #196283;` in [tokens.css](../../Web/Flyover/src/styles/tokens.css). First compare with the unchanged parent. Then add the linked #814 test on a separate target branch and merge the topic there. The added fifth installer test passes on the target. Compare **target to merge**, where only the CSS differs. The two separate loader tests passed with both colors. Copying the reader alone to a site directory without Flyover gave `ENOENT`. Restricting Node to the site in the full tree gave `ERR_ACCESS_DENIED` naming the sibling stylesheet.
- On a separate base append `Web/Theme` to the root `package.json` workspace list. Create the package as `stuff-theme@1.0.0` with `exports: {"./tokens.css":"./tokens.css"}`, both consumers depending on version `1.0.0` and equivalent assertions using `new URL(import.meta.resolve('stuff-theme/tokens.css'))`. Install and commit the workspace lock before changing the shared copy's accent. The new assertions pass at the base. The trial tests read the new package directly, without migrating the sites' production styles.
- Separately change only `schemaVersion` of the shared native fixture. Force both sites at each revision. Use the workspace's `test:unit` script, plus `node --test Apple/Shared/Flyover/Tools/Tests/load_atlas_test.js` for the two separate Flyover loader cases on the style trials.

```sh
TURBO_SCM_BASE="$base" TURBO_SCM_HEAD=HEAD turbo run test:unit --affected --dry=json
npm run test:unit --workspace stuff-flyover-site
npm run test:unit --workspace stuff-installer-site
```

Read `tasks[].taskId`, then compare with the forced results. Repeat the histories with `futureFlags.affectedUsingTaskInputs` enabled. Then add `dependsOn: ["^test:unit"]` to the generic task. Finally give each site its own `<package>#test:unit` definition with `cache: false` and `inputs` containing `$TURBO_DEFAULT$`, `$TURBO_ROOT$/Web/Theme/tokens.css` and one extra path. Use `$TURBO_ROOT$/Web/Flyover/src/styles/tokens.css` for InstallerKit and `$TURBO_ROOT$/Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json` for Flyover. In this last variant those site-specific definitions replace the generic task settings.

## Will a package catch a missing import dependency?

| Consumer using real source and tests | Declared dependency | Remove declaration, fresh install | Still undeclared, widen search |
| --- | --- | --- | --- |
| Flyover schema and image validation | 3 tests passed | `ModuleNotFoundError: flyover_values` | All workspace members installed, 3 passed |
| Agent skill installation | 6 tests, 38 assertions passed | `LoadError: file_transaction` | Add the producer's `lib` to the load path, 6 passed |

Both installers succeeded without the declaration. **Executing the installed consumer** exposed the error. Both properly installed consumers could read a supplied absolute path outside the package. Neither experiment restricted ordinary filesystem reads or subprocesses.

### Python

Make a root `pyproject.toml` with `[tool.uv.workspace]` and `members = ["members/*"]`. Use `src/flyover_values/__init__.py` for [the value validators](../../Tools/Flyover/flyover_schema_values.py). In the second project copy `flyover_schema.py`, `flyover_images.py` and `flyover_canvas.py` to `src/flyover_schema/{__init__,images,canvas}.py`, respectively. Rewrite their imports to these packages. Copy [the image tests](../../Tools/Flyover/Tests/test_flyover_images.py) and `flyover_test_support.py` into a separate checks directory. Adjust imports, leaving assertions unchanged.

```toml
[project]
name = "flyover-schema"
version = "0.1.0"
requires-python = ">=3.12"
dependencies = ["flyover-values"]

[tool.uv.sources]
flyover-values = { workspace = true }

[build-system]
requires = ["uv_build==0.14.0"]
build-backend = "uv_build"
```

Use the same metadata for `flyover-values` without dependencies or sources. Set `UV_PYTHON` to the pinned interpreter. For each case give `UV_PROJECT_ENVIRONMENT` a new absolute path, run `uv lock` and `uv sync --locked --no-editable --package flyover-schema`. From outside the tree run `"$UV_PROJECT_ENVIRONMENT/bin/python" -I -m unittest discover -s "$checks"`. Delete both dependency and sources declarations for the negative control. Then replace `--package flyover-schema` with `--all-packages`.

### Ruby

Under `gems/files/lib` put [file_transaction.rb](../../Tools/file_transaction.rb). Under `gems/installer/lib` put `agent_skill.rb` and [agent_skill_installer.rb](../../Tools/Agents/agent_skill_installer.rb). Use `require "file_transaction"` across gems. Copy [the existing installer test](../../Tools/Agents/Tests/agent_skill_installer_test.rb) outside the gems and use `require "agent_skill_installer"`. Give each directory a gemspec at version `0.1.0` with `Dir["lib/*.rb"]` as its files. Name them `stuff-transaction` and `stuff-skills`. Only the latter declares `s.add_dependency "stuff-transaction", "= 0.1.0"`.

```ruby
source "https://rubygems.org"
gem "minitest", "5.25.4"
path "gems" do
  gem "stuff-skills"
end
```

With Minitest in `vendor/cache`, build both gems using `gem build` and install the local path bundle with `bundle install --local`. Use a fresh directory and lock for each variant, `BUNDLE_DISABLE_SHARED_GEMS=true`, `BUNDLE_IGNORE_CONFIG=1` and absolute `BUNDLE_PATH` and `BUNDLE_GEMFILE`. From elsewhere run `BUNDLE_FROZEN=true bundle exec ruby "$test"`. Remove the sole runtime dependency and repeat, then add `-I "$files/lib"` to Ruby. Bundler used the gem directories. The trial did not install published gems.
