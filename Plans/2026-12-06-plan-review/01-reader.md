# 01 — Read a visual plan locally with Mr Review

- **Status** ready
- **Depends on** None
- **Shared context** [Overview and reader sketch](README.md)

A reviewer should be able to spot a missing failure path in a diagram, follow the requirement to a numbered plan and return to the same paragraph. An author should know which question the figure helps answer. This first delivery covers the live pages and authoring guidance. History and discussion follow separately.

## Contract

[US-01, US-03 and US-10](README.md#user-stories) need [R-01, R-02, the first part of R-12 and plan placement for R-21](README.md#requirements). Respect [X-01 through X-03](README.md#not-required-and-explicitly-avoided). Keep the reader read-only here. No migration, embedded application code, hosting or changes to prototype commands. The proposed commands below are implementation targets.

## Steps

### 1. Give the skill a visual editing pass

Update [develop-plan](../../.agents/skills/planning/references/develop-plan.md), [revise-plan](../../.agents/skills/planning/references/revise-plan.md) and the relevant prompts in [assets](../../.agents/skills/planning/assets/). Put durable authoring expectations in [Plans/AGENTS.md](../AGENTS.md). Keep invocation routes in [the skill](../../.agents/skills/planning/SKILL.md). Follow [guidance ownership](../../.agents/AGENTS.md) and [maintenance](../../.agents/references/agent-maintenance.md).

Ask what a reader needs to judge at each consequential decision. Draw the missing branch in a flow, show ownership over time in a sequence, plot actual measurements with units and source data, or put comparable screens side by side. Match example, crop, axes and scale, and mark the change. Prefer simple text when it answers the question completely. Avoid diagram quotas.

Use fenced Mermaid and relative, tracked figures with descriptive text. Distinguish proposals, observed behavior and illustrative data. State the takeaway, assumptions and omitted cases in prose. For a measured chart keep a small table or link the underlying data. Verify diagrams against requirements and inspect rendered output at narrow and wide sizes. On revision, update the visual, explanation and evidence together. Report any unrendered figure. Include a worked example in [Plans usage](../README.md).

#### Place a focus area

Teach the planning skill to identify decisions worth the reviewer’s attention when creating, revising or handing off a plan. Prefer a concrete question and explain the consequence of getting it wrong. Check each link against the actual passage. Update, move or retire stale guidance when the decision changes. Preserve human input and record material changes in the log. Omit the section when there is nothing useful to flag.

Offer an optional `## Review focus` in the overview and numbered plan templates. Replace the overview template’s free-text delivery prompt with this single authoring location per page. Read older **Review focus** fields under delivery as notes. Leave existing series untouched. The [live example in this proposal](README.md#review-focus) works in a plain Markdown viewer. The following excerpt illustrates how to select just the first marked paragraph in the [download sketch](README.md#read-just-the-focus-areas).

```markdown
## Review focus

- [Timing](02-downloads.md#replacing-a-saved-guide) Is it safe to remove the old copy after verification?

  > Keep the saved guide until the new copy passes verification.
```

Parse actual Markdown blocks. Read entries only from the selected version’s plan pages. Ignore examples and discussion files. Exclude archive copies from live discovery. In 02, read the captured pages when the reviewer selects their revision. Use the leading link as the target and retain the rest as the reason. Give separate targets separate bullets. Resolve only within the selected series and version using the same document map and safe paths as the reader.

| Author points to | What receives the mark |
| --- | --- |
| A heading on this or another plan page | Its heading and content up to, but excluding, the next heading of equal or higher level or the end of the page. Keep tables, code and diagrams intact. |
| A section with a nested quoted excerpt, as above | Narrow to the one paragraph containing that literal excerpt in rendered text, ignoring formatting and collapsing whitespace. Exclude the focus list itself. |
| A tracked figure linked by its relative path | The unique embedded occurrence with its caption or text alternative. For repeated use, link the containing section instead. |
| Prose alone, a broken or unsafe link, repeated text or any ambiguous match | Keep the question, source and reason it could not be placed in the list. Never widen a failed excerpt to the entire section or guess a replacement. |

### 2. Make room for a new Markdown consumer before serving it

[Tools/AGENTS.md](../../Tools/AGENTS.md#ci-selection) requires rendered inputs to leave the documentation shortcut. In [ci_changes.py](../../Tools/ci_changes.py) classify the repository's Plans tree as input. Test Markdown edits, moves into and out of it, mixed changes and unaffected documentation in [test_ci_changes.py](../../Tools/Tests/test_ci_changes.py). Preserve the common decision for both providers. This deliberately costs full CI on plan changes under current policy. Record that cost when reviewing the first PR.

Add the trusted `stuff-mr-review` workspace at `Tools/MrReview` to the root npm setup. Follow the [product naming](README.md#product-name-and-identifiers) in page headers, browser titles, command help and chat links. Extend explicit web, CSS and TypeScript file lists in the root scripts and configs. Pin direct dependencies for Markdown, sanitization, Mermaid and bundling in the existing lockfile after checking compatibility with [.mise.toml](../../.mise.toml). Use the existing browser test dependencies. Follow [build guidance](../../.agents/references/build-system.md#attribution) for package and tool changes. Run `./attribution` and commit any report change. Keep caches and built pages ignored.

### 3. Serve one series as data

Run the proposed entry point from the repository root.

```sh
./mr-review serve Plans/2026-11-21-installer-snapshot-fixture
```

Use a thin root wrapper with help available before setup, [repository root discovery](../../Tools/repository.rb) and a foreground Node HTTP process using the pinned runtime. Print the verified loopback URL, checkout, selected series and stop instructions. Document startup, missing dependencies, port errors and Ctrl-C in [Tools](../../Tools/README.md) and link from Plans. Include a restart command that survives the session.

Implement the [chat handoff](README.md#open-the-change-from-chat) in the Plans contract and route all planning operations through it, including delegated work. Have the reader generate and verify a direct URL for the changed page and section. Keep authentication separate from the link. Never paste a bootstrap secret in chat. Label a loopback link as local to the Mac.

A foreground server can stop or change ports before the reviewer taps. Pair each temporary link with the source at the published commit or the local file for unpublished edits. Use that source as the primary link when the reader is unavailable. Say which copy it opens. Provide a restart command that reopens the same destination through local authentication, even in a fresh browser. Never link stale remote content as the new change. Include the normal PR link separately. Generating a link must never trigger publication or remote access.

Build the trusted client from the workspace. Do not run Astro, MDX, plugins or build scripts from a series. Do not add a LAN flag. Bind only to loopback on an available port. Restrict Host and cross-origin access, frame embedding and caching of private responses. Establish a fresh local session from the launch link, exchange any bootstrap secret without logging or forwarding it, and require the session for document data. Recheck origins and require an anti-forgery token before any later write.

Separate loading from display. Read the overview, numbered pages and supported relative figure inputs into a map keyed by series-relative paths, with source bytes and content digests. Give the renderer this map so [02](02-history.md) can supply historical bytes. Scope asset access to explicitly referenced local inputs. Reject traversal, encoded escapes, symlink components and special files, including during replacement. Bound read sizes. Never serve the checkout as a static directory. Show source paths for links outside the series, with an explicit repository link when available. Do not fetch remote embeds.

### 4. Keep the document readable when a figure fails

Render headings with deep links, tables, task lists, code, relative navigation, captions and accessible zoom. Keep the overview's order and links authoritative. Offer an outline and a reliable route back. Preserve location and focus on refresh. Detect changed files while the reader is open and offer to reload the live view. Missing files, invalid diagrams and unsupported formats get an explanation and safe source or alt text. Leave the rest usable.

Escape raw HTML. Allow only safe link targets and sanitized output. Bundle the renderer and fonts or use system fonts offline. Isolate Mermaid and any SVG rendering from the reader origin, scripts, navigation and network access. Ignore author-supplied configuration that weakens these restrictions. Constrain oversized diagrams and show source on render failure. Give a keyboard path to each figure and a text equivalent. Keep stable page, section and figure identities available to callers. Defer exact selection mapping to 03.

#### Read the marked passages together

Collect entries across the series, preserving source page and order. Offer the list, a direct jump and previous/next controls across pages. In full view mark each target with a numbered label and its question, distinct from a text selection or future thread highlight. Use the same content nodes and source identities in both views. Overlapping marks share a visible range and retain every reason. Support keyboard navigation, meaningful screen reader names, visible focus and a compact layout with reasons inline on small screens.

**Focus only** collapses everything outside the union of placed targets. Keep the list accessible without rendering its prose twice. Retain page titles, ancestor headings and paths back. Show an expandable gap with counts for each omitted run and a summary for pages with no targets. Reveal one gap without leaving the mode. Following a search hit or deep link reveals its destination even inside a gap. Restore the full view near the same passage without moving keyboard focus unexpectedly. If there are no placed targets anywhere, show the complete plan and explain any unplaced notes. Recompute after a draft reload and expose newly missing targets. Toggling or expanding never writes a file.

### 5. Verify the public path

Use temporary fixture series in direct tests and through the command. Add workspace `check`, `test:unit` and `test:browser` scripts. Follow the [Flyover browser matrix](../../Shared/Flyover/Web/playwright.config.ts) for Chromium and WebKit. Include keyboard, touch and accessibility checks. Wire browser tests and failure artifacts into [web CI](../../.github/workflows/ci.yml), which currently runs only Flyover's browser script. Keep browser tests on the Node entry point to respect the [Node-only job guard](../../Tools/Tests/test_ci_workflows.py). Exercise the public wrapper in retained tool tests. Keep tool tests offline.

## Acceptance and verification

Run from the root after implementation. Record exact counts, revisions, captures and gaps.

| Covers | Procedure | Evidence required |
| --- | --- | --- |
| R-01 | Use the revised skill on a disposable failure scenario. Inspect its diagram in Git and in the reader. Change the failure outcome and repeat. | Source, drawing, fallback and prose agree twice. A simple text-only decision remains concise. |
| R-01, R-02 | Open the installer trial above and the [selection study](../2026-11-21-affected-test-selection/README.md). Follow links, refresh after an edit in a disposable copy and inspect at 390 and 1280 px. | Mermaid renders, navigation returns to the passage, overflow stays usable and reading leaves the original series untouched. |
| R-02, X-01–03 | Exercise help from another directory, paths with spaces, occupied port, stop, invalid inputs, forged Host, missing session, cross-origin read, script-bearing Markdown/SVG, broken diagrams and symlink swaps. | Clear diagnostics, no leaked bytes, execution, external requests or unexpected writes. Another process survives a port conflict. |
| R-12 | Rehearse creation, a delegated edit to two numbered files, an execution checkpoint and an interrupted unpublished revision. Follow the links with the reader running and stopped. Reuse the original message after a port change in a fresh browser. | Each changed plan is reachable, the link label identifies its destination and no secret appears. The coordinator returns the links even after failure. |
| R-21 | Author the [six-paragraph example](README.md#read-just-the-focus-areas) in a disposable series. Link a second page and a figure elsewhere in the series. Inspect Git and both browser widths. | Two paragraphs on the example page stay marked. Three gaps account for the other four. Reach each target and reason by keyboard and touch, expand one gap and restore the same passage. Test live discussion counts in 03. |
| R-21 | Repeat or edit an excerpt, reuse a figure, overlap two marks, remove all targets and reload. Try prose-only legacy notes and a link outside the series. | Preserve all reasons. Surface ambiguous or missing targets without guessing or loading external inputs. A legacy or unmarked plan remains fully readable. Verify no file changes and retain matched full and collapsed captures. |
| Integration | Run the checks below. Inspect the first CI decision for a plan-only change. | Guards exercise the new files, browser runs execute, guidance and attribution agree. |

```sh
./sync-agents
./sync-agents --check
mise exec -- npm ci
python3 -m unittest discover -s Tools/Tests -p 'test_*.py'
mise exec -- npm run lint
mise exec -- npm run test:lint
mise exec -- npm run check
mise exec -- npm run test:unit --workspace Tools/MrReview
mise exec -- npx playwright install --only-shell chromium webkit
mise exec -- npm run test:browser --workspace Tools/MrReview
./attribution --check
```

Run the [retained Ruby tests](../../Tools/README.md#testing) if adding a Ruby wrapper and `./shellcheck` for shell changes. Check the lockfile and report diff. The shared npm manifests are [installer fixture inputs](../../Tools/test_selection.py). Run `./test ToolsSnapshotTests --review` on macOS for changes affecting that renderer. Confirm help and startup from a fresh install. Check that the command identifies Mr Review and the browser title distinguishes the open plan.

## Recovery

Stop only the foreground process you started. Rebuild the trusted client from the locked install after interruption. Leave corrupt or unsupported input intact, name the affected path and continue with readable pages. Check the working tree for accidental generated files before publication. Markdown remains usable throughout rollout.

## Decisions and revisions

December 6, 2026 · The request prioritizes richer plans. Start at the authoring prompts and test existing material before depending on a new format. The dedicated command keeps arbitrary plan content outside the trusted build.

December 6, 2026 · R-12 extends the initial handoff to every plan change. Local links and file fallbacks work before mobile access is available.

December 6, 2026 · [Q-16](README.md#focus-decision) adds linked review questions and reversible folding here. Block placement suffices before exact text selection and live thread counts arrive in 03.

## Progress and evidence

- [ ] Update guidance and CI selection.
- [ ] Implement and document local reading, focus placement and reversible folding.
- [ ] Record checks, review the diff and publish.

No execution evidence or implementation PR yet.

## Resume point

Await authorization. Recheck current guidance, tooling pins and CI paths, then start with the authoring example. Revisit 02 using the actual set of supported inputs.
