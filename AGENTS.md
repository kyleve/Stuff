# Stuff — Repository contract

**Optimize for the resulting system.** Treat every substantial change as an opportunity to improve the architecture it touches.
Choose the simplest, well-structured design that preserves the required behavior and guarantees.
When a change seems harder than it should be, trace the extra work to its source before adding a workaround. What does the problem require? What does the current design impose?
Prefer consistent conventions, clear ownership and designs that make ordinary future changes straightforward.
Accept additional implementation effort when it meaningfully improves simplicity, maintainability or safety.
Reassess the design as implementation reveals new information, and leave the affected system easier to understand, extend and verify.

Read the descendant `AGENTS.md` files for affected paths, including source directories; they are not all loaded when starting at the root.
Task-specific references below carry the owning instructions' authority.

Use module READMEs for APIs and local instructions for contracts.
`Package.swift` owns libraries. `Apps/Project.swift` owns apps, extensions, and their app-hosted tests.
`Tests/Project.swift` owns `StuffTestHost` and its test bundles. `Workspace.swift` combines both projects and defines the aggregate test schemes.
Read exact tool versions from `.mise.toml`, lockfiles, and `.xcode-version`.

## Required task guidance

Read the matching guidance before design, implementation or review. Read only relevant sections of long references.

| Task | Required guidance |
| --- | --- |
| Durable plans and substantial ad hoc changes, such as work across owners, new shared abstractions or growing exceptions | [Architecture and prework](.agents/references/architecture.md) |
| Design, change or review function inputs and results, dependencies, error handling or data formats in any language | [API design](.agents/references/api-design.md) |
| Design or review coupled state, mutually exclusive outcomes or transitions in any language | [Modeling state](.agents/references/modeling-state.md) |
| Any Swift source or test change | [Swift conventions](.agents/references/swift-conventions.md) |
| Build tools, project generation, icons, audiences, metadata, attribution, or architecture enforcement | [Build system](.agents/references/build-system.md) |
| Target graph, package links, snapshots, deployment, signing, or distribution | [Targets and distribution](.agents/references/targets.md) |
| Design, write, or review tests and coverage | [Test design](.agents/references/test-design.md) |
| Choose coverage, run checks, debug a simulator, or review snapshot differences | [running-tests](.agents/skills/running-tests/SKILL.md) |
| Create, change, or review SwiftUI/UIKit UI, styling, accessibility, previews, or snapshots | [building-ui](.agents/skills/building-ui/SKILL.md) |
| Add or change module documentation, repository rules, or plans | [Documentation contracts](.agents/references/repository-docs.md) |
| Change agent instructions, skills, or their installation | [Guidance ownership](.agents/AGENTS.md) and [agent maintenance](.agents/references/agent-maintenance.md) |
| Worktree setup, cleanup, Linux limitations, or CI behavior | [Environments and CI](.agents/references/environments.md) |
| Change a root command or its policy implementation | [Tools contract](Tools/AGENTS.md) |

## Essential commands and boundaries

- Prepare each checkout with `./setup`. Regenerate with `./xcode --no-open`. Never open Xcode or bypass the wrapper with `tuist generate`.
- Use `./test` for iOS bundles. Never hand-roll `tuist test` or `xcodebuild` for them.
- Use root commands for their owned state. Read `--help` instead of reimplementing a command.
- For [Astro development](Tools/README.md#astro-development-previews), use `./web-prototype` for prototypes and each site's own commands otherwise. Share verified localhost and tailnet URLs as you iterate. Skip Tailscale if unavailable. Use `--lan` only on request.
- Use `./icons` for icon catalogs and manifests. Never hand-edit them or add icon Swift.
- Run `./attribution` after adding or updating a package, external skill, or development tool. Commit the report.
- Run `./lint architecture` after a Where dependency, composition-root, or documented concurrency-boundary change.
- Keep generated `.xcodeproj`, `Derived/`, local `CLAUDE.md`, and `.claude/skills/` links out of commits.
- Bundle IDs follow `com.stuff.<suffix>`.
- Keep the invariant, executable rule, rule catalog, and mutation test together when changing architecture enforcement.
- Keep affected module documentation current; retain instructions for decisions not evident from code.
- Linear's Stuff team owns actionable work. Follow [BACKLOG.md](BACKLOG.md); unavailable access does not establish an empty backlog.
- Durable plans live in [Plans/](Plans/README.md). Use the [planning skill](.agents/skills/planning/SKILL.md) for their lifecycle.

## Formatting

- Python/web: `mise exec -- npm run lint` checks Ruff, type-aware ESLint, Astro, and Stylelint. `npm run test:lint` exercises their failure guards.
  Use `mise exec -- npm run format:python` for Python formatting. Keep formatting-only changes separate from behavior changes.
- Swift: `./swiftformat` applies `.swiftformat`; `./swiftformat --lint` checks it. The pre-commit hook formats and re-stages staged Swift files.
- Shell: `./shellcheck` lints tracked shell files by shebang.
- String catalogs must match Xcode serialization. Write them through Xcode or normalize with `./xcstrings`; use `--lint` for checking.

## Writing

Write for a teammate who knows the repository but missed the discussion. Give them enough context to follow the reasoning on the first read.
Use another sentence or a concrete example when shorthand would make them reconstruct why something matters.

In code, prefer names that make the operation clear. Put a comment beside a decision when a future maintainer could reasonably miss the constraint.
Explain what can happen and why the code handles it this way. For example, “A cancelled search can still finish. Comparing request IDs keeps a late response from replacing the results for the new query.”
Skip comments that only narrate the code.

When a visual would make a change or tradeoff easier to judge, create one and show it inline in chat.
For before-and-after comparisons, use the same example, framing, and scale. Mark the difference and, when useful, measure it from the data or rendered output. Identify illustrative examples as such.

## Working in this repo

- **Never commit on `main`.** Branch first (`git checkout -b <name>`). Keep
  every commit for one piece of work on that one branch.
- **Run checks in proportion to risk.** Never commit a known-red tree.
- **Multi-step work lands one commit per step**, so history stays bisectable and
  can land piecewise — including pure-groundwork steps, which say so in the body.
- **Commit and push verified work eagerly.** Finished feature work ends with a ready-for-review PR, including work without a formal plan.
  Honor explicit requests to keep work local or uncommitted.
- When updating an open PR, you may rewrite its branch and any dependent open PR branches in the stack without separate approval.
  For rewrites, pin each push lease to the remote commit you inspected. Reconcile any intervening changes before retrying.

### GitHub

Load the [`github-workflow`](.agents/skills/github-workflow/SKILL.md) skill
for PRs, pushes, review feedback, CI, and posting as the user. Always-on: use
`gh`. Mark AI-posted content. **Addressing review feedback
includes GitHub replies** on the threads you touch — not code-only fixes.

Use [`review-lessons`](.agents/skills/review-lessons/SKILL.md) for historical PR audits,
recurring feedback and designs simplified after review.
[`code-review`](.agents/skills/code-review/SKILL.md) owns reviewer selection, procedure and evidence.
Use it for substantial or performance-sensitive designs, PR or branch reviews and the completed diff before publication or handoff.
`github-workflow` owns publication and replies.
