# 09 — Embed a custom visualization in a plan or PR

- **Status** draft · bundled-data figure first, exact diff inputs later
- **Depends on** [08 — File and folder views](08-visualizations.md) for the shared format, pinned source references and packaged libraries. Static preview and revision capture can be designed alongside 08. Interactive delivery has its own platform checks.
- **Shared context** [Visualizations after v1](README.md#visualizations-after-v1) and [Q-24–25](README.md#visualization-decisions)
- **Tracking** [STU-371](https://linear.app/kve/issue/STU-371)

## Summary

A static diagram may leave reviewers guessing what happens if an operation stops halfway through.

1. **Reuse one interactive example in a plan and its PR with links back to the source.**
2. **Run custom content only after deliberate activation in a verified isolated viewer.** Keep a readable fallback available.

## Simulating an interrupted download

Imagine a plan for downloading an offline guide. If the download stops before the replacement passes verification, the traveler can still open the old guide. The author adds a slider to illustrate that promise. Drag it to interrupt the simulated download at any point and see which copy the traveler can open. The same explanation appears in the PR beside the downloader. A reviewer can question a step, inspect its source and return to the diff.

For [US-17 and R-33–34](README.md#requirements), let authors supply arbitrary HTML, CSS and JavaScript in a self-contained bundle. Keep navigation, review controls and the surrounding document native. This post-v1 exception to the [execution and web restrictions](README.md#not-required-and-explicitly-avoided) applies only inside a verified isolated viewer after deliberate activation. The format and controls below are proposals. Keep the earlier reader’s inert Markdown and figure behavior for all ordinary content.

## What to implement first

Start with **Interrupt the update**. The author supplies its simulated events in a bundled `cases.json` file. The reader should be able to tell which guide stays readable at each interruption, even if they never run the slider. Placing it beside the downloader gives it no access to the downloader's source.

| Order | What changes | How to tell it works |
| --- | --- | --- |
| 1. Show a static figure | Use one example bundle to agree the manifest and source references with 08. Open its native title, readable fallback and list of declared files from the plan. Keep every script inert. | Read the takeaway on Mac and iPhone without running code or contacting another origin. Remove an asset and check that the native reader explains what is missing and still opens the source. |
| 2. Preserve the reviewed version and placements | Extend the [plan input list](../../Apple/Apps/MrReview/Portable/Sources/MrReviewDocuments/PlanLibrary.swift) to include the declared bundle files within the existing series limits. The draft digest and [revision archive](../../Apple/Apps/MrReview/Portable/Sources/MrReviewDocuments/Archive.swift) must use that same list. Resolve the same figure from a pinned PR-body link and from a file or folder attachment. Deduplicate repeated references at each location. This work can proceed while 08 builds its protocol viewer. | Change only `cases.json`, with the Markdown unchanged. Compare the two versions after a squash and fresh clone. Remove the live figure. Its archived copy must still open from the named revision and disappear from the live attachment list. Edit the PR description without pushing a commit. Each location still identifies the version it shows, and a file with two matching placements offers the figure once. |
| 3. Run the bundled-data slider | After 08 publishes its library inventory, test a disposable embedded viewer separately on iOS and Mac Catalyst. Enable **Run this version** on a platform only after it passes the [isolation checks](#prove-isolation-before-enabling-run). Obtain live authorization each time. | Open the same review on both platforms. With authorization and a passing viewer, activate, interrupt the simulation, stop and return to the same draft. Offline, on a platform without a passing viewer or with a missing library release, the fallback remains readable and Run is unavailable. |
| 4. Add exact diff inputs | Extend the manifest when an author needs actual compared source. Declare the side, path and bounded range for each input. Resolve it against the pinned comparison and list it outside the frame before activation. | With another changed file beside the target, verify the figure receives only the declared range. Changing the comparison invalidates the prior run. If an input is missing or no longer authorized, keep the fallback and explain which input prevents activation. |

The first release accepts only bundled author data. A manifest that requires a diff input shows the readable alternative until step 4 supports it. Never silently run a simulation on sample data in place of a missing input.

## Author once and choose where it appears

Use the [08 framework](08-visualizations.md) for identity, placement, bounded assets, fallback and source links. Add a distinct custom content type. Provide a small example and optional local helpers for sizing, appearance, accessible controls and source references. An author can use plain JavaScript or ship a library in the bundle. No package installation or build runs when someone reads it.

In the plan, put an ordinary Markdown link where the interactive figure belongs. Keep the takeaway visible without Mr Review.

```markdown
The old guide stays readable until verification succeeds.
[Explore an interrupted update](figures/retry/view.mrreview.json)
```

One possible manifest for that link follows. Asset paths are relative to the manifest. Optional diff targets are exact repository paths. In this example the same figure is offered on a file and its containing folder.

```json
{
  "version": 1,
  "kind": "custom",
  "title": "Interrupt the update",
  "entry": "index.html",
  "assets": ["index.html", "simulation.js", "cases.json", "fallback.md"],
  "fallback": "fallback.md",
  "targets": [
    { "file": "Guides/Downloads/Downloader.swift" },
    { "folder": "Guides/Downloads" }
  ]
}
```

In the PR description, link to the same manifest at the reviewed commit. Include the takeaway and a link to the readable walkthrough in ordinary GitHub Markdown. For a PR without a plan, commit the bundle in the repository and link it the same way.

```markdown
[Explore an interrupted update](https://github.com/OWNER/REPO/blob/FULL_SHA/Plans/SERIES/figures/retry/view.mrreview.json)
```

Recognize the explicit link in prose, ignoring code examples. Offer the figure there. Omit targets for inline use alone. For a single PR, let the author put an optional list like this directly after the link. Bind these placements to the observed body and comparison.

```markdown
Also show beside

- File `Guides/Downloads/Downloader.swift`
- Folder `Guides/Downloads`
```

For recurring attachments, discover `*.mrreview.json` manifests in both pinned trees under bounded indexing. Report incomplete discovery. A manifest target offers the figure beside changes there even without an inline link. Recheck unchanged manifests when the target or an asset changes. Show an old or removed attachment on its original side. Deduplicate by bundle identity at each location. Explain unmatched, ambiguous or retired targets.

Keep the [built-in rules](08-visualizations.md#select-viewers-in-the-repository) separate. A one-off attachment needs no settings change and cannot replace, fold or reorder source.

Label bundled values as author data. If they depict a particular comparison, have the author record the two input identities and show any mismatch. In step 4 the mini can supply explicitly declared diff values. A file or folder placement never permits implicit repository reads, even when the figure and its target share a directory.

## Reuse a view in a plan or PR

Offer the [libraries shipped in 08](08-visualizations.md#build-the-shared-library-from-the-protocol-viewer) inside the isolated instance. Authors can use the Mr Review helpers, call D3 and Dagre directly, or bring their own local code. Supply the same bounded display values derived from Broadway in 08, available size, declared resources and permitted source IDs. Sharing drawing code grants no access to the built-in viewer or the live API.

For example, the download simulation can reuse the protocol viewer’s graph and step selection. Dragging the slider selects a simulated interruption. Highlight the last completed operation and show which guide is readable. The following sketch illustrates the proposed author interface. Settle names against the working viewer.

```js
const graph = review.graph({ nodes, edges })
review.timeline({
  steps: interruptions,
  onStep(step) {
    graph.highlight(step.transition)
    review.inspect({ readableGuide: step.guide })
  }
})
```

These calls draw inside the figure. The native app owns any request to open source or start a discussion. For figures using shared libraries, declare the exact release in the manifest. Capture its inventory digest with the figure and include it in comparisons and activation identity. Resolve only matching, still-supported assets installed with the app. If unavailable, show the readable alternative and explain why. Never silently substitute a new library or download code. Local packaging leaves the live authorization rule below intact.

During implementation, document the versioned interface in a shared authoring skill. Link it from [planning](../../.agents/skills/planning/references/develop-plan.md) and [PR writing](../../.agents/skills/github-workflow/references/pr-writing.md). Include a small gallery with copyable source, manifests and readable fallbacks. Show the interruption example and a custom D3 drawing. Explain inputs, interactions, outcomes and limitations. Label simulations and illustrative data. Keep dependencies inspectable and attributable. Validate manifests and assets without executing author code.

## Preserve exactly what was reviewed

- Resolve a plan link inside the selected series. Extend [revision capture](02-history.md) to retain the manifest and every declared input as inert bytes. Hash names and contents. Include changes to nested scripts, data and fallback in the revision explanation and comparison even when the link stays the same.
- Resolve a PR link against verified Git objects on its stated side. Reject an unrelated repository, moving ref or unavailable commit. Keep the observed description, its digest and the compared trees together. Recheck on body edits even at the same head. If historical wording is unavailable, say so. Never silently run today's bundle against an older review.
- Show origin, side, version, input list, raw changes and the static alternative outside the frame. Offer matched comparisons and separate activation on each side. A chat link, handoff, sync, background refresh or restored session can select the figure but cannot start it. Recheck access and bytes before each activation. Invalidate running content on replacement, detected revocation or retirement. For offline reading, keep permitted cached fallback and source available. Require live authorization to run until a safe offline policy is established.
- Anchor a plan comment to the figure occurrence and digest using [03](03-discussion.md). For code, let the reviewer select a verified source destination in native UI under [04c](04c-code-discussion.md). Preserve the original version and explain unavailable mappings. A script cannot author feedback, claim evidence, mark progress or affect sign-off.

## Prove isolation before enabling Run

Treat the author, manifest, HTML and all transitive assets as untrusted. Start with a native preview, visible **Custom visualization** label, source inspection and explicit **Run this version**. Keep the origin, Stop and fallback controls outside the content. Only the isolated app viewer runs author code. Keep it inert in the Mac API process, during indexing, in CI validation and in an ordinary Markdown renderer.

1. Display the title as text and parse the fallback with the bounded native Markdown reader. Disable scripts, recursive embeds and remote loads even before activation. Resolve a bounded allowlist on the Mac. Reject path escapes, ambiguous encodings, links, special files, undeclared inputs, unsupported versions and excessive sizes. Give the viewer only verified bundle bytes, the declared app library release if requested, and explicitly authorized inputs. Never expose the checkout, device filesystem, API address, tokens, drafts or ambient review context.
2. Investigate a fresh disposable WebKit view per activation, isolated from trusted viewers and other bundles. Use an ephemeral store and a private resource loader scoped to this exact bundle. Enforce denial of external and loopback traffic, arbitrary navigation, nested browsing, downloads, persistent or shared storage, device permissions, clipboard and app URL handlers. Test actual enforcement below author control. Test a host-controlled sandbox, a restrictive resource policy and platform network restrictions together. Apple documents [nonpersistent data stores](https://developer.apple.com/documentation/webkit/wkwebsitedatastore/nonpersistent%28%29) and [content worlds](https://developer.apple.com/documentation/webkit/wkcontentworld). Neither establishes this boundary on its own. Keep untrusted visuals visibly framed. Never let them cover trusted controls or request credentials.
3. Offer no general native bridge. Prefer native links beside the figure. If the framework accepts a source selection, allow only a bounded opaque ID already mapped by the host. Check the live instance, sender, shape, rate, authorization and pinned target. Require an explicit native action to navigate. Ignore forged, stale and unknown messages.
4. Bound load, memory and interaction costs. Keep Stop responsive. Tear down the instance, handlers, pending loads and transient state on stop, timeout, crash, context change or loss of access. Never auto-restart. Preserve the parent review, selection and draft.

If either platform cannot enforce these boundaries, show the static alternative and explain the limit there. Record the failed case and keep interactive delivery open for that platform. Do not weaken isolation to make the example run.

## Refinement and proof

For the static work, test against the same reviewed tree and source identities used by 08. Before promoting interactive delivery to ready, exercise the bundled slider in a disposable installation on each supported platform. Independently observe resource access, storage, teardown and the surrounding review. Record OS, renderer, case results and limits. A working slider alone cannot establish isolation. Require independent evidence of denial for every prohibited capability in the preceding section. Record any failed check and keep Run unavailable on that platform until the revised design passes.

- Use a benign fixture and platform diagnostics to verify that only declared resources load, no session data survives across instances, and native navigation and review state stay unchanged. Repeat Stop, retirement and revocation with a load pending. Verify that Stop remains usable and the reader can return to the same draft.
- Verify all three placements, hostile fallback Markdown, changes to only a script or target, stale input approval, two versions with the same path, one missing asset, a changed PR description and a squash followed by a clean clone. Reopen on the other device. Confirm no activation on discovery or navigation and no change to coverage or discussion ownership.
- Recreate a gallery figure from the skill. Exercise helpers, direct library calls and plain JavaScript with only the host app able to reach the authorized Mac. Change just the library release and verify a visible revision and fresh activation. Reopen the original on a device missing that release and check the fallback. Try a forged inventory digest.
- Try touch, keyboard, VoiceOver, larger text, dark appearance and Reduce Motion. Confirm that a reviewer who never runs code can reach the same explanation, source diff and review actions. Keep the [native Liquid Glass controls](README.md#native-navigation-and-liquid-glass) usable throughout.

## Resume point

December 10, 2026 · The owner chose bundled data first and explicitly declared diff inputs later. Start with the interruption walkthrough and static manifest checks alongside 08. Reuse its settled format before publishing the authoring example. No interactive runtime has been verified on either platform. Keep the outstanding v1 device trial open independently.

December 6, 2026 · The owner chose bundled HTML and JavaScript and all three placements.
