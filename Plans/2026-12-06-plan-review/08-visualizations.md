# 08 — Visualize a file or folder, starting with TLA+ and PlusCal

- **Status** outline
- **Depends on** [07 — Deliver v1](07-ios.md)
- **Shared context** [Visualizations after v1](README.md#visualizations-after-v1), [Q-23 and Q-25](README.md#visualization-decisions) and [STU-370](https://linear.app/kve/issue/STU-370)

## Summary

A large textual diff can hide a new point where two operations can interleave.

1. **Compare TLA+ and PlusCal models in context and follow changes to the exact source lines.** This is the first proposed viewer after v1.
2. **Step through a failing schedule when evidence exists.** Keep the ordinary source available in every case.

## A protocol rewrite in review

You open a PR that rewrites a concurrency model. Most of the lines have changed. Did an operation split into two steps? Can another process now run between them? Did the author remove a check, or just express it differently?

Start with the whole protocol, follow a changed action to the exact lines and step through a failing schedule when evidence exists. The same mechanism should eventually let a reviewer open a dependency graph from a manifest or compare several variants of a screenshot together. Deliver the shared framework and **one built-in viewer family** here. Those other viewers remain examples. [09](09-custom-visualizations.md) adds one-off author bundles separately.

This post-v1 outline owns [US-16 and R-31–32](README.md#requirements). The owner chose built-in viewers selected in `.mrreview`, a common format and an embedded visualization surface. The controls, format and recognition rules below are proposals.

## Read the whole change

In [PR #263](https://github.com/kyleve/Stuff/pull/263), open **Visualize folder** on `Where/Specifications/TrackingReconciliation`. Just two files changed there. The six unchanged case configurations tell us what the author asked TLC to check. Include them as context. Show the comparison endpoints, the question the model asks, its processes, the cases and the limits of available evidence.

![Proposed model comparison for the actual TLA+ to PlusCal migration. The old action and new labeled step each handle the same two branches of a permission response. The reviewer can inspect guards, effects and source on either side.](illustrations/model-diff.svg)

Choose the permission step, then **Source**. Inspect the [old action](https://github.com/kyleve/Stuff/blob/4a3b56beeb489bdc2f85ae45921464be0f4010fb/Where/Specifications/TrackingReconciliation/TrackingReconciliation.tla#L101-L112) beside the [new process](https://github.com/kyleve/Stuff/blob/3f22b9e022e53678fb06e8b6d49039cf1c4cd27f/Where/Specifications/TrackingReconciliation/TrackingReconciliation.tla#L106-L119). Both branches are within one modeled atomic step on each side. The grouping in the sketch is a human comparison. A similar name or passing cases cannot establish semantic equivalence.

Open **Visualize file** on the module to concentrate on those actions. On a configuration, inspect that case’s parameters and properties with a link back to the model. On a manifest, compare the case list. Preserve an ordinary source view for every member. Offer old, new and comparison views with stable layout, aligned entities and explicit added, removed, changed and uncertain labels. Show the actual expression behind a summary. Keep unmatched items on their own side. Never fabricate a one-to-one mapping across a rewrite.

## Select viewers in the repository

Add an optional collection to the [existing settings](04b-diff-rules.md#which-rules-apply). For example, in the root `.mrreview/review.toml`:

```toml
[[visualizations]]
name = "Protocol folder"
target = "folder"
path = '^Where/Specifications/[^/]+$'
viewer = "tla"

[[visualizations]]
name = "Protocol source"
target = "file"
path = '^Where/Specifications/[^/]+/([^/]+\.(tla|cfg)|manifest\.json)$'
viewer = "tla"
```

- Match file paths and ancestor folder paths of changed items on **both** sides. Represent folders without a trailing slash. Reuse scoped, case-sensitive regex matching, the pinned base settings, nested inheritance, explicit proposal preview and temporary PR overrides. Resolve folder rules through that folder, file rules through the containing folder. Match the folder itself as the empty relative path when a rule lives inside it.
- Identify a rule by name. A deeper declaration with the same name replaces it in that subtree. Allow `enabled = false` by name to disable an inherited choice. For distinct matches, offer all applicable views in a picker, grouping identical viewer and target pairs once. Show the rule source and input membership. Preserve separately matched nested folders. Explain unsupported versions or inputs beside **Source**.
- Offer a folder view once in the file navigator, even when only a child configuration changed or all its files start folded. Keep file views at their original paths. Handle an added, deleted or renamed root from the side that exists. Never relocate, duplicate, collapse or mark changed files simply because a view is available.
- Select a registered identifier only. Rules cannot install code, supply commands, authorize data, fetch URLs or run a checker. A proposed new rule can be previewed. Preserve the [settings trust boundary](04b-diff-rules.md#read-the-rules-from-a-known-revision). An absent mapping leaves the ordinary diff intact.

## What another viewer implements

Give the Mac a registry of built-in readers. Each declares its ID and format versions, supported file or folder inputs, how it finds related files, and how to produce a comparison with source references. Give the app the corresponding packaged renderer. For example, a dependency viewer could turn two lockfiles into package nodes and version edges. The framework would already know how to place the view, highlight a changed node, open its old and new lines and fall back to Markdown. A new type can reuse the same discovery, selection, comparison controls and review navigation. Avoid a separate route, permission system or comment store per type.

| Shared part | What crosses the API |
| --- | --- |
| Identity | Format and viewer versions, comparison, target, input digest and evidence identity. Identify each side independently. |
| Inputs | A bounded inventory of authorized paths, roles, versions and digests. Label unchanged context, unavailable dependencies and truncation. |
| Presentation | A versioned JSON manifest naming the renderer, title, accessible Markdown summary, typed data and bounded local assets. Reuse tables, diagrams, legends, selections and previous/next controls. Allow a type to add its own data, such as trace states. |
| Source references | Opaque IDs mapped by the host to the exact side, revision, path and optional span. An element can have several references. Record correspondence confidence and why something could not be placed. |
| Interaction | A selection can identify a source or a restorable item such as a case and step. Native controls validate it against this instance and offer navigation. Keep review mutations outside the renderer. |

For example, a built-in manifest can declare version 1, kind `builtin`, viewer `tla`, a title, an asset inventory and fallback text. Its typed payload could associate a permission node with one source ID on each side and a case with an optional trace. The host supplies comparison identity and verified references. Share this outer format with 09. Select the trust level from the installed registry and actual origin. A repository manifest claiming `builtin` cannot supply trusted code.

Read only pinned Git objects for the actual comparison, including incremental comparisons. Start from the complete inventory before folding. Include declared, authorized dependencies such as unchanged configurations or imported modules. Bound discovery, parsing time, nesting, asset sizes and output. Never follow symlinks, read arbitrary paths, load module overrides, run repository tools or silently substitute the working checkout. Require an explicit partial view or fallback on missing inputs.

Render the visualization region in an embedded WebKit view with framework assets shipped in the app. Keep the document, diff, navigation, toolbar, inspector, comments and confirmation controls native. Treat all input as data, escape labels and limit resources and messages. The built-in renderer accepts no author scripts. [Custom bundles](09-custom-visualizations.md) get a separate isolated context. No web review site is needed.

Use the [existing sync path](SYNC.md) for manifests and assets. Key caches by authorized scope, both input sets, viewer and settings versions and evidence digests. A changed supporting file or newly imported run invalidates the view even at an unchanged visible hunk. Discard stale responses. Honor revocation and show which cached version is available offline. Preserve the source diff when the viewer is missing, crashes or cannot decode a newer format.

## Build the shared library from the protocol viewer

Bundle [D3](https://d3js.org/what-is-d3) for drawing and interaction and [Dagre](https://github.com/dagrejs/dagre) for directed graph layout. D3 lets us draw a protocol map and a trace with the same selection and styling. Dagre saves each author from positioning steps and routing arrows by hand. Keep [Mermaid in the reader](01-reader.md) for ordinary Markdown diagrams. Consider [Observable Plot](https://observablehq.com/plot/what-is-plot) when a real chart needs a simpler author interface.

Start with the permission comparison above. If each side lays out its graph independently, a moved box can look like a changed step. Compute one layout across both sides, sharing positions only for matched steps. Keep those positions when switching sides or advancing through a trace. Mark additions, removals and uncertain matches in words and symbols. Selecting a step highlights its transition, shows the changed values and offers the verified source locations. A missing mapping leaves the trace readable.

Extract the pieces that prove useful into a small versioned Mr Review library. Start with graph drawing, comparison labels, step selection and variable changes. Have MrReviewUI resolve the figure’s typography, colors and motion settings from the window’s Broadway context. Pass these display values and selection IDs as data. Verify that a trait change restyles the figure while preserving the selected step. Keep TLA+ parsing, evidence checks and native actions outside these helpers. [Authors](09-custom-visualizations.md#reuse-a-view-in-a-plan-or-pr) can then reuse a trace interaction for a different kind of event.

Ship pinned library assets and license notices with the app. Record the exact versions and asset digests in a release inventory. Include its identity in render caches. Use [local D3 assets](https://d3js.org/getting-started) and test with external networking disabled. Run `./attribution` and commit the report when adding dependencies. Check each bundled JavaScript library against [About](07-ios.md#about-and-credits). CreditKit’s current generator cannot discover vendored scripts. Include their pinned notices alongside the generated credits.

## Keep ordinary review actions working

- Toggle **Source** and **Visualization** without losing the current item, folds, reading position or draft. Reveal a focus target or thread in its exact source. A visual selection can offer **Ask now** or **Comment on GitHub** through the native composer only after mapping to a valid target. For multiple candidates let the reviewer choose. For unchanged or unmappable context offer a labeled source link or file discussion where supported. Never attach to an approximate line.
- Show coverage and limitations. A folder summary can omit details. Viewing it changes no marks, criticality, GitHub state, agent coverage or clearance. Preserve original order, review counts and all raw files. Only an explicit existing review action changes progress. Explain when a folder spans several personal baselines and offer one labeled pinned comparison at a time.
- Restore viewer, selection and step on explicit device handoff or a pinned link when authorized and still available. Otherwise open the exact source or explain the gap. On iPhone allow one side at a time with the same selection. On a wide display align both sides. Supply navigable text, source lists and tables for VoiceOver, keyboard and larger text. Use symbols and words alongside color.

## What the TLA+ viewer explains

Start from the [repository convention](../../Where/Specifications/README.md). Discover the manifest, authored module, case configurations and explanation on each side. Show links to the README’s production mapping, assumptions and exclusions as author statements. A standalone module still gets a source map without a manifest. A lone configuration can describe its settings without implying which module used them.

1. **Protocol.** Show initial state, variables, processes and actions. Select a variable to highlight readers and writers where known. Follow a process through labeled atomic steps, guards, branches and updates. Show parallel assignments as one transition and expose fairness separately. For raw TLA+ start with the configured specification, initial predicate, next-state alternatives and properties where recognizable. Leave arbitrary formulas inspectable as source. Distinguish a possible structural path from an observed execution.
2. **What changed.** Align defensible identities. Highlight changes to guards, effects, atomic boundaries, initialization, fairness, properties and configuration bounds. A split label can allow a new interleaving. Show the split and ask the reviewer to inspect it. Do not infer reachability from the diagram. Distinguish formatting, unmatched syntax and missing information. The [PlusCal manual](https://lamport.azurewebsites.net/tla/c-manual.pdf) defines labeled steps. Choose parsing support during refinement and disclose unsupported syntax.
3. **Cases.** For each named case show constants and overrides, invariants, temporal properties, deadlock settings and expected result. Highlight removed checks and narrowed bounds even when everything reported passes. Keep **base versus head** separate from **broken versus current**, which are cases within a revision. Handle the older fixture’s missing `source` field explicitly. Its authored module is raw TLA+. Never silently interpret an ambiguous legacy module.
4. **Evidence.** Work from source alone by default. Label expectations, author-reported history and matched run output separately. Show expected versus observed, completeness, tools, counts, depth and exclusions. Distinguish bounded success, an expected named violation, an unexpected violation or pass, an inconclusive run and no evidence. A crash or unrelated failure cannot satisfy a negative control. A reachability witness can be the intended result. Never present model checking as an unbounded proof or validation of Swift.

## Step through a counterexample

![Actual eight-state broken case, summarized for review. The older enable completes last and sets published to On while the requested, stored and active values remain Off.](illustrations/model-trace.svg)

Select **broken** and step from state 7 to 8. The older enable finishes after the stop. Both commands are now done. The UI says On while recording is Off, violating [CorrectAtQuiescence](../../Where/Specifications/TrackingReconciliation/TrackingReconciliation.tla). This is the intended failure of the broken control. In **stale-reachability**, the separate witness ends when a late permission result is rejected. That establishes that the rejection branch was exercised.

Offer previous, next and direct state selection. Show actor when known, action, changed variables with old and new values, full available state, property and source. Retain loops and stuttering for temporal counterexamples where recorded. Use lazy loading for long traces. TLC difference traces omit unchanged values. Carry them forward only from a known state with uninterrupted deltas. Show gaps and the original sanitized excerpt if decoding is partial. Never invent missing transitions, schedules for passing cases or an actor that the trace cannot identify.

[The checker](../../Tools/tla_check.py) writes per-case summaries and logs under an ignored run directory. A summary can be partial. It lacks a complete input identity and structured trace. A TLC line can point into the generated translation. Use verified mappings back to authored labels or offer the generated location separately. Never treat generated line numbers as comment positions.

Propose a separate export from an independently authorized checker run on the Mac. Bind it at run time to a trusted origin, the complete input digests (including configs and dependencies), source tree, case, tool versions, translation mapping, completion status and log digests. Import only bounded, sanitized data through an explicit association. Validate before attaching to a side. Never choose the latest local run by filename. Show historical, mismatched, untrusted or incomplete evidence as such. No run is required to review the protocol. Opening a PR never starts translation, TLC or any repository command.

## Refinement and proof

After 07, use the actual native diff, rules and API to choose the smallest common format. Inspect real logs and [checker tests](../../Tools/Tests/test_tla_check.py) before choosing an export path. If changes to checker output are needed, refine them here under the tools contract. Keep the source useful even without evidence. Reuse the [overview’s measured fixture](README.md#evidence-for-the-first-viewer).

- Reproduce #263 on both platforms. Change only a case, remove a property, split a step and rename a folder in disposable fixtures. Exercise raw TLA+, PlusCal, overlapping rules, one-sided data and unsupported syntax. Confirm expected changes are visible and all source coordinates survive a round trip.
- Import matching, stale, truncated and deliberately wrong evidence. Reproduce both named violations and all four bounded passes. Verify the final changed values against the logs. Exercise a loop, a missing state, large inputs, an untrusted dependency and a generated location with no source map.
- Switch sides in the #263 comparison at a fixed viewport size. Check that matched nodes stay put and source links identify the correct side. Separately step through the eight-state example and check that highlights and variable changes follow the selection wherever a mapping exists. Repeat from an authorized cache without fetching scripts.
- Use a tiny second test reader, such as a JSON key comparison, to prove discovery, transport, fallback and source selection are reusable without adding a second product viewer. Test an unavailable viewer in a matching build, offline use, revoked access, focus, folds, draft preservation, handoff and VoiceOver. Verify opening a view makes no review writes.

## Resume point

Refine after v1 delivery. Capture matched views and source navigation on both devices. The historical comparison and local checker run establish the example. No viewer, parser, evidence importer or framework has shipped.
