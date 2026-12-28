# Which parts can we buy off the shelf?

[Overview](README.md) · [Test results](experiments.md) · [Selection proposal](08-affected-checks.md)

**Use the existing build systems to describe what they actually build.** Adopt standard packaging for the tools. Give generated outputs a real consumer before considering another scheduler. Reconsider a repository-wide build system if we are willing to move the actual builds into it. The hard part here is that a site test can start Python, read another site's CSS, or load a Swift fixture. Finding downstream nodes in a graph with those edges already present is straightforward.

## What other repositories did

| Precedent | What carried the responsibility | What to borrow here |
| --- | --- | --- |
| [Dropbox's Bazel CI](https://dropbox.tech/infrastructure/continuous-integration-and-deployment-with-bazel) | The server monorepo built and tested with Bazel. CI queried the build graph, rolled up affected tests and tracked historical status for tests that hadn't run. | Query the system that builds the artifact. Their status propagation requires its own correctness argument. Keep full results for now. |
| [Meta's Buck2](https://engineering.fb.com/2023/04/06/open-source/buck2-open-source-large-scale-build-system/) and [change detector](https://github.com/facebookincubator/buck2-change-detector) | Language rules live outside the engine. One tool extracts target information and another works out impact. | Have Swift, Python, Ruby and npm owners supply facts. A consumer of those facts should never have to parse a Ruby command line. |
| [Tinder's bazel-diff](https://github.com/Tinder/bazel-diff) | Computes hashes from the target graph at two revisions and compares them. | Read both complete revisions. A reader removed in the proposed tree is still evidence about what changed. Avoid mixing edges from unrelated revisions. |
| [Uber's iOS monorepo](https://www.uber.com/us/en/blog/ios-monorepo/) | Modular apps could evolve together after the cost of synchronizing independently versioned internal repositories became too high. | Keep source packages local. Give separately retained artifacts such as atlases and update feeds compatibility contracts. Private helper packages do not need a release train. |
| [Shopify's Packwerk experience](https://shopify.engineering/a-packwerk-retrospective) | Static checks make forbidden constant references visible against declared boundaries. [Packwerk assumes Zeitwerk](https://github.com/Shopify/packwerk). | Enforce allowed import directions where meaningful. Our Ruby is made of scripts, generators and Fastlane. A Rails constant checker would miss their most interesting inputs. |

These examples address different parts of the problem. [Bazel's dependency model](https://bazel.build/concepts/dependencies) makes the crucial assumption explicit. All actual inputs, including those used when the program runs, must be covered by declarations. A conservative dependency costs work. A missing one can return an incorrect result. Even [a sandboxed action](https://bazel.build/docs/sandboxing) can see host files by absolute path.

## Evaluate the same change across tools

Use the missing reader from [the stylesheet trial](experiments.md#can-a-workspace-tool-see-a-real-cross-language-dependency), then add a fourth site or remove a reader. Each option still needs a source of truth for generated and cross-language inputs.

| Tool | What we could delegate | Remaining work and verdict |
| --- | --- | --- |
| [Tuist selective testing](https://tuist.dev/en/docs/guides/features/selective-testing) and SwiftPM | Local targets, sources, explicit links and resources. Generated projects have target hashing. | The evaluated graph found the 24 logical bundles, but no installer CSS input. The pinned CLI 4.200.5 also predates the documented 4.221.0-rc.1 minimum for branch rules. Use the graph on a prepared Mac. Keep our existing explicit runner and evidence. |
| [uv](https://docs.astral.sh/uv/concepts/projects/workspaces/) and [Bundler path gems](https://guides.rubygems.org/monorepo/) | Local dependency declaration, resolution, reproducible installation and package entry points. | Both caught missing dependencies when executing isolated installs. Neither covers arbitrary files. Adopt in the first real consumer of each language. |
| [Turbo](https://turborepo.dev/docs/reference/run#--affected) | Web package dependents or task input filtering. An added workspace can enter through npm metadata. | [Our four runs](experiments.md#can-a-workspace-tool-see-a-real-cross-language-dependency) needed explicit paths for the current native JSON and target-only CSS. Start with the existing workspace scripts. Revisit if a growing web graph justifies maintaining tasks. |
| [Nx affected](https://nx.dev/docs/features/ci-features/affected) | Task inputs, outputs, explanations and scheduling. Useful as a cross-language runner when definitions also run the builds. | [#814's Nx 24.1.1 trial](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15c-dependency-graph.md#build-tool-trials) matched eight simple changes but lost reader identity on deletion and missed an index-only dependency with a different working copy. Re-evaluate against two clean trees once artifacts have owners. |
| [moon](https://moonrepo.dev/docs/concepts/affected) | Project and task dependencies, file inputs and a runnable command graph. | Fits heterogeneous commands, but the caller must still tell it about a fixture another workspace opens. Compare it with Nx if execution moves into a common runner. |
| [Pants](https://www.pantsbuild.org/2.33/docs/getting-started/incremental-adoption) | Python import inference and staged execution. Resource dependencies may need declarations. | Attractive if local Python environments become a second build system. It would still need our rules for the Xcode hosts, gems, JSON handoffs and trust boundaries. Try the installer package in isolation first. |
| [Bazel](https://bazel.build/concepts/dependencies) or [Buck2](https://buck2.build/) | Build and test rules, actions, input accounting and graph queries under one authority. | The strongest alternative if we replace the systems that perform the work. Wrapping `./test` in one action still yields one opaque test. Prove an actual build, simulator test, resource, generated fixture and editor workflow before migrating app targets. |

Only Turbo and the prepared Tuist export were run here as candidate graph tools. The earlier trial also measured a cold Tuist failure before dependencies were installed. The rest are comparisons with published behavior and prior work, not measured savings.

## Which language should own a new tool?

Start with **Python for new repository policy, orchestration and generators**. Most of the live product tooling already uses it. The GIS ecosystem requires it. Keep shell at the command boundary for locating the correct checkout, bootstrapping, passing arguments and preserving exit status. Keep native target knowledge in Swift build metadata. Use TypeScript for browser behavior and tests. A tool should not need a subprocess solely to call a helper written in another language.

| Choice | Effect on present callers | Decision |
| --- | --- | --- |
| Continue adding either Python or Ruby freely | Lowest immediate conversion cost. Maintains two places to learn how to start a command, resolve a checkout, replace files and test an integration. | Bound the existing implementations, choose one default for new work. |
| Convert everything to Python | Leaves Fastlane's Ruby entry points and the custom signing behavior. Rewrites tested installation, artwork and file replacement code before any visible benefit. | At 02 we kept working Ruby tools. After [06’s rewrite](06-region-release.md#outcome), the owner chose [a local Fastlane gem and staged Python ports](README.md#where-should-ruby-stop). |
| Convert everything to Ruby | Moves more existing code and leaves the Python GIS environment or demands a replacement. | Poor fit for the present inventory. |
| Standardize on Swift or TypeScript for all tools | Good fit for their platforms. A minimal model check or checkout operation would then need the Apple or Node toolchain. | Retain their domain ownership. Revisit a new compiler-facing or web-only tool on its own merits. |

[The earlier package experiment](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/13-module-boundaries.md#probe-and-reader-trial) required the old classifier to understand a checkout before installation and to shrink immediately. A real Ruby `require` made its scanner less reliable. That was evidence against using the scanner. With full validation, we can evaluate whether a command is installable and its consumers can be tested alone. The [paired trials](experiments.md#will-a-package-catch-a-missing-import-dependency) say yes, provided search paths are controlled.

Use [Python's `src/` layout](https://packaging.python.org/en/latest/discussions/src-layout-vs-flat-layout/) and [locked, non-editable sync](https://docs.astral.sh/uv/concepts/projects/sync/) in consumer checks. A workspace lock covers joint resolution, and a worktree-local environment is convenient for development. A single environment containing every package hides missing declarations. Use a fresh environment per checked consumer. Dependencies of dependencies can still be imported, so enforce direct imports separately where needed. Keep the pinned GIS environment separate until both native wheels and data replay are demonstrated.

Use a gemspec's [runtime dependencies](https://guides.rubygems.org/specification-reference/#add_runtime_dependency) and a consumer Gemfile with local path sources. Build the gem and also check what the installed files contain. A path gem can read files absent from a packaged gem. Keep signing's Fastlane lock separate from ordinary developer tests. Evaluate executable manifests only on unprivileged workers or from the trusted controller revision. [The Fastlane trial](README.md#what-did-the-fastlane-gem-prove) reproduced both a missing file and a reverse import on the pinned stack.

## Cost is an outcome

The [December 22 measurement](../../CI_COST.md#what-a-full-run-costs) found $5.10–$5.42 in **native CircleCI** cost per full validation at the report's historical rate. Snapshots accounted for 62.6% of credits, including the empty intake worker. This excludes websites, GitHub jobs, fresh signed archives and the extra daily compiles. It is a baseline, not the cost of this PR. For scale, 100 additional runs at that rate would be roughly $510–$542 in native work alone.

Measure the reset with [the weekly audit](../../Tools/README.md#weekly-ci-cost-audit). Count setup, installation, worker minimums, artifact transfers, retries, full comparisons and time to a usable result. A smaller selected set that starts the same Macs and builds the same products may save little. Price whole-family execution as an alternative every time an exception is proposed.
