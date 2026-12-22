# 01 — Read plans through the Mac API in Mr Review

- **Status** complete
- **Depends on** None
- **Shared context** [Overview and reader sketch](README.md)

## Summary

Reviewers can lose the passage an agent wants them to inspect while moving between plan pages and diagrams.

1. **Open existing plans and linked review questions in a read-only native reader.** Keep the reading position across layout changes.
2. **Read permitted cached material while reconnecting to the Mac.** Private access away from the local network comes later.

## Opening a decision from chat

Start the service once on the Mac mini and browse the checkout’s plans. Open the agent’s link in Mr Review and inspect a highlighted decision beside its diagram. Resize the window, switch pages and return to the same passage. The same app should already work with a compact layout in the iOS simulator. Real off-LAN access comes in [05](05-tailscale.md).

## Contract

[US-01, US-03, US-10, US-11 and US-15](README.md#user-stories) need [R-01, R-02, R-21, R-23, R-24, R-28 and the first parts of R-10 and R-12](README.md#requirements). Respect [the exclusions](README.md#not-required-and-explicitly-avoided). Ship one read-only native reader, a local data API and the planning guidance. Existing series open without migration. History, comments and code review follow in order. Keep CLI and implementation names below provisional until tested against the current project.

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
| An included figure linked by its relative path | The unique embedded occurrence with its caption or text alternative. For repeated use, link the containing section instead. |
| Prose alone, a broken or unsafe link, repeated text or any ambiguous match | Keep the question, source and reason it could not be placed in the list. Never widen a failed excerpt to the entire section or guess a replacement. |

### 2. Establish one app target and a separate Mac service

Add one `MrReview` iOS app for iPhone, iPad and Mac Catalyst. Opt in to Catalyst per target as RegionViewer does. Enable multiple scenes for the app. Verify the generated scene manifest, scheme, effective identifiers, signing, local network policy and sandbox permissions on the intended builds. Keep local development installation independent of distribution. Update the references to RegionViewer as the only Catalyst target when adding the second target. [App manifest](../../Apps/Project.swift) · [RegionViewer](../../Apple/Apps/Where/RegionViewer/README.md) · [Target guidance](../../Apple/Apps/Where/RegionViewer/AGENTS.md)

#### Follow Where’s app structure

Use the same structure on iPhone, iPad and Mac Catalyst. Group the product under `Apple/Apps/MrReview/`. Put the app in `App/`, Mac commands and their implementation tools in `Tools/` and libraries in sibling directories such as `MrReviewCore/`, `MrReviewUI/` and `MrReviewServiceCore/`. Keep each module’s sources, resources, tests, README and local guidance together. The repository’s app, package, test and workspace manifests retain target ownership. Keep the public `./mr-review` launcher at the repository root. Use Mr Review’s own service types, launch steps and visual language. [Owner decision](README.md#app-structure-decision) · [Where app](../../Apple/Apps/Where/Where/README.md) · [Core](../../Apple/Apps/Where/WhereCore/README.md) · [UI](../../Apple/Apps/Where/WhereUI/README.md)

| Owner | Responsibility |
| --- | --- |
| `MrReview` app | Own the SwiftUI entry point, build configuration, scene connections and process runtime selection. Construct and inject the regular runtime or the separate DEBUG Inspector runtime before opening stores. |
| `MrReviewCore` | Provide UI-independent domain operations, pairing, API client, SwiftData cache and sync. Group focused services in an injectable container. Add the durable send queue when writes arrive. Expose values and operations usable in isolation. |
| `MrReviewUI` | Own the root view, typed client launch plan, observable presentation models, scene routing, screens, localized presentation and styles. Organize by feature. Views render model state and forward intents. Use UIKit bridges where native text selection requires them. |

Keep dependencies pointing from UI to Core. The app wires their public entry points. Declare direct imports on each target. Keep Apple client persistence, Broadway and scene handling on the client side of the shared Swift contracts. The Mac service owns a separate private store and its own process lifetime.

#### Start the app with LifecycleKit

1. Select the runtime once per process. The regular runtime owns the process model and one `LifecycleRunner` for the client session. Inject both into each window. Keep visibility, navigation, selection and pending links in the receiving scene. [Where entry point](../../Apple/Apps/Where/Where/Sources/WhereApp.swift) · [Regular runtime](../../Apple/Apps/Where/Where/Sources/RegularApplicationRuntime.swift)
2. Build a typed launch plan with LifecycleKit. Check the local format and open the protected device store through its isolated owner, restore local pairing and cache state, and construct the session with its services. Return the session to the ready destination. [LifecycleKit](../../Apple/Shared/LifecycleKit/README.md)
3. Start the runner once with `.undetermined`. Until a scene becomes active, run only background-safe steps. On genuine aggregate activation, call `enterForeground()` even if the session is already ready. Recheck activity and session identity after suspension. Each scene supplies its own presentation visibility. [LifecycleKit contracts](../../Apple/Shared/LifecycleKit/AGENTS.md)
4. Render the runner’s progress, applicable gates, terminal failure and ready session through LifecycleKitUI’s `LifecycleContainer`. Let a first launch reach pairing. A temporarily unreachable Mac is a recoverable session state. Allow permitted cached reading and label freshness while reconnecting. A failed required launch step shows the failure and recovery instructions for relaunch. [LifecycleKitUI](../../Apple/Shared/LifecycleKitUI/README.md)
5. Retain an incoming link through startup and pairing. Verify its service, scope and target before revealing content in that scene. Without a destination, open the plan library in 01 and the inbox from 04e. Coalesce refresh work for windows on the same authorized scope. Closing one window must preserve another window’s work and durable sends.
6. When retiring a session, protect inaccessible content immediately, stop and drain its work, and reject late results before publishing a replacement. Use LifecycleKit teardown for session replacement. Follow the existing access and pending-work rules. [Sync recovery](SYNC.md#catch-up-without-a-gap)

Keep review-specific UI decisions in the UI module. For example, Core reports which version is cached and why a refresh failed. The scene model decides which passage to display and the view presents the offline status. From 03, the durable queue owns a submitted operation even after its composer disappears.

#### Use Swift for the service and CLI

| Implementation guidance | Source and scope |
| --- | --- |
| **Requirement** · Use Swift for the Mac service and CLI. Use SwiftData for private persistence on the Mac and each client. | Owner decision [Q-27](README.md#service-and-persistence-decision), starting here and continuing through delivery. |
| **Hint** · Share the schema definition with Inspector. Test it against the models the actual store opens. | Agent suggestion based on [Periscope’s schema test](../../Apple/Shared/Periscope/PeriscopeCore/Tests/PeriscopeStoreTests.swift). |

Start with one heading and one diagram. Read both through the real service, stop it and reopen the cached page on Catalyst and the iOS simulator. Verify this path before expanding the renderer. Use these boundaries to choose targets. The names are provisional. The CLI and server can start as parts of one executable.

| Part | Responsibility |
| --- | --- |
| Portable review rules | Share document identities, validation and review rules as Swift values. Let Core and the Mac tools consume them. Build the Git validator independently of SwiftData and app frameworks for lightweight CI. |
| MrReviewAPI | Share `Codable`, `Sendable` request and response values, errors, stable IDs and the exact build check. Keep persistence models private. |
| MrReviewServiceCore | Share Mac operations and their dependencies across local commands and the server. Import the portable rules. Keep HTTP, process startup and client presentation outside this library. |
| MrReviewServer | Adapt authenticated [Hummingbird](https://github.com/hummingbird-project/hummingbird) requests and [WebSocket upgrades](https://github.com/hummingbird-project/hummingbird-websocket) to scoped operations. Translate results into API values. |
| MrReviewCLI | Keep `./mr-review` as the public entry point. Share Mac operations for reading the checkout, validating and later recording changes. The CLI must work when the app and listener are stopped. |

Keep blocking filesystem work off request event loops and the UI. Use [Swift Subprocess](https://github.com/swiftlang/swift-subprocess) for Mac commands as needed, including Git and later `gh`. Pass validated arguments to trusted executables, bound output and time, handle cancellation and drain output streams. Keep store lock handles, listeners and local control sockets out of child processes. A service shutdown must leave a recoverable operation or a clear failure.

Declare reusable libraries in [Package.swift](../../Package.swift). Keep the portable validation sources buildable independently for [the history check](02-history.md#acceptance-and-verification). Follow [Swift conventions](../../.agents/references/swift-conventions.md), [target ownership](../../.agents/references/targets.md) and [module documentation](../../.agents/references/repository-docs.md). Verify the Mac executable and the generated app graph independently. Select a Markdown parser with block locations. Check deployment support, offline operation, source fidelity and licensing on fixtures. Pin package versions, follow [build guidance](../../.agents/references/build-system.md#attribution), run `./attribution` and commit the report when adding dependencies.

Register Mr Review’s own `attribution-sources.json` with [the root command](../../attribution). Set `shippedFrom` to the client’s shipping package roots and bundle its generated report in the app. Verify registration with `./attribution --list`, check drift with `./attribution --check` and decode the bundled report in an app-hosted test. This keeps notices current while the [About screen](07-ios.md#about-and-credits) waits until delivery.

#### Compose the Mac service

Follow the [Where examples](README.md#what-carries-over-to-the-mac-service). Keep the trusted executable under `Apple/Apps/MrReview/Tools` thin. Parse the command, select its runtime, build dependencies once and translate the outcome into output and exit status. The foreground `serve` command and later LaunchAgent use the same runtime.

In `MrReviewServiceCore`, assemble a small `Sendable` group of services with production and isolated test factories. Start with listing plans, reading a chosen series, checking access and tracking changes. Inject checkout and Git access, the store, credentials, time and trusted tools where used. Supply each operation with its verified caller and exact review selection. For example, a series reader takes an authorized selection and returns immutable blocks and a digest. It has no access to pairing secrets or publication credentials. Two concurrent requests can then read different series without switching a global selection. Add GitHub and agent delivery with their phases.

| Entry | What it can do |
| --- | --- |
| Paired app | Derive the caller from the credential. Offer only the allowed review operations. Check grants and the target again before committing or returning sensitive data after a suspension. |
| Local command needing private state | Use a separately authenticated local channel to the running owner. Keep privileged commands unreachable through the app listener and Tailscale. When stopped, acquire the same exclusive process lock and open the store with the same factory and recovery checks. A failed connection alone never permits opening the store. |
| Checkout command | Construct just the checkout operations. Use the [series lock and stale checks](SYNC.md#what-swiftdata-stores) for changes. From 02, recording a revision works even while another process owns the store. |

Keep validation, access decisions, expected versions and recovery in the operations so both adapters enforce the same rules for equivalent authority. Derive local privileges from trusted local configuration. Never accept a claimed role in the payload. Document how to establish and revoke local command access. A user-private Unix socket with verified peer identity and a separate local credential is one option.

#### Start and stop the Mac process

Use typed Swift steps. For example, opening the store requires proof of exclusive ownership. Only a recovered set of services can start serving requests. Follow Where’s explicit ordering and terminal [shutdown contract](../../Apple/Apps/Where/WhereCore/Sources/WhereShutdownable.swift). Use one [Swift Service Lifecycle](https://github.com/swift-server/swift-service-lifecycle) service group to handle signals and supervise the listener, observation and later workers. Keep signal handling active through startup. Run blocking work away from the coordinator.

1. Validate trusted configuration and the checkout. Acquire private store ownership before checking its format and opening it. Load service identity and grants. Allow a fresh installation to pair locally.
2. Build the services, recover outstanding operations as they are introduced and reconcile selected sources. Cover edits during startup with observation and a rescan. Keep uncertain deliveries pending reconciliation. An unavailable optional source can report stale data without disabling local reading.
3. Admit requests and report ready only after required recovery, access checks and listener binding succeed. Give the local operator the failed step and remedy on error. Unwind partial setup in reverse order, preserve durable data and exit unsuccessfully. Never report readiness just because the process exists.
4. On interrupt, termination or a required task failure, stop admission and new dispatch. Close subscriptions, cancel and await owned tasks and child processes, and finish or leave recoverable writes. Bound the drain. Keep exclusive ownership until all store users finish or the process exits. Repeated stop requests are safe. Return to the caller. Supervised restart belongs to [05](05-tailscale.md#run-the-same-service-under-launchd).

#### Diagnose a running service

Expose local status through the trusted command, including readiness, last successful reconciliation and any failed component. Distinguish inaccessible, starting, busy and stopped where known. Avoid opening a second store to answer status. Keep operator output separate from logs. If the command cannot verify ownership or reach the process, report uncertainty.

Try [PeriscopeCore](../../Apple/Shared/Periscope/AGENTS.md) on native macOS for typed events and timed spans, following [Where’s measured steps](../../Apple/Apps/Where/WhereUI/Sources/Launch/MeasuredStep.swift). Use the repository’s generated, classified events with OSLog and one system per process. Use a fresh injected system in tests. If the host build cannot use the core, record the blocker and use OSLog directly behind the same small diagnostics interface. Keep persistent logging optional. Operation receipts must survive dropped logs.

Allow only fixed operation and stage names, timings, counts and safe outcomes. Scrub framework access logs, tags, scopes, errors and subprocess output at the source. Never record review text, paths, addresses, arguments or credentials. Verify failures with recognizable private fixture values and inspect every enabled sink.

#### Persist the first read

Implement the read-only portion of [the SwiftData design](SYNC.md#what-swiftdata-stores). Persist the service’s checkout, review identities, change history and continuity information. The first reader keeps grants here too. Phase 06 separates pairing so it survives a review data reset. Give each app its own protected cache and scoped cursors. Identify the private store format and share container factories across production, isolated tests and inspection. Introduce later records with their owning phases.

Apply the [exact build check](06-api.md#require-the-same-build) from the first pairing. Require the same build ID across the app, service and commands that use private state. Check before accepting regular requests, socket upgrades and forwarded commands, including after reconnect. A direct private command checks exclusive ownership, the registered build and the local format before use. Checkout-only operations remain independent of a running host. Reject mismatches, show what to install and suspend replay. An unavailable service or mismatched build never triggers erasure.

These personal pre-release installations can use [an explicit reset](06-api.md#reset-private-state) for breaking private formats. Warn what will be lost, including any unsent work once writes exist. Stop work using that store and acquire exclusive access before clearing it. Discard stale cursors and prevent old operations from replaying. Rescan under the existing pairing when trust is intact. Phase 06 adds this guarantee to the original reader. A reset must leave the checkout, Git history and GitHub records intact. We can skip general review store migrations and mixed-build support. Ordinary interruption still requires recovery.

Follow Where’s [runtime selection](../../Apple/Apps/Where/Where/Sources/AppDelegate.swift) and [Inspector runtime](../../Apple/Apps/Where/Where/Sources/WhereInspectorApplicationRuntime.swift). In DEBUG, offer **Inspect on next launch** and a way back on the next restart. Make the choice reachable from launch failure as well as the running app. Use `InspectorModeController` before constructing either runtime. Finish pending recovery erasures first. If cleanup fails, stay in Inspector. Boot directly to `InspectorView` without opening the regular session, pairing or starting sync. This must work even when normal startup fails.

Start small. Open a plan normally, quit and find its cached revision and cursor in [Inspector](../../Apple/Shared/Inspector/README.md) offline. Register only explicit client sources with the matching models and container factory. Follow the [Inspector contract](../../Apple/Shared/Inspector/AGENTS.md) for deletion and recovery. Keep credentials out. Exercise erase on disposable fixtures. Use fixtures only for the service schema. Never link Inspector into the headless executable or expose it over the API. Protect [pending work](03-discussion.md#inspect-a-pending-send) before introducing writes.

Preserve [documentation-only CI](../../Tools/README.md#documentation-only-ci) for plans, including figures and later guidance. The app reads a selected checkout at runtime. Keep build resources and test fixtures outside `Plans/`. Follow [CI selection](../../Tools/AGENTS.md#ci-selection) for actual build inputs. Verify a plan-only diff still skips full validation and a mixed change containing reader code selects it. Keep both providers consistent.

### 3. Start the service and pair locally

For a trusted checkout, run the proposed entry point from its root.

```sh
./mr-review serve
```

Serving registers the current checkout. No plan path is required. Use a thin launcher with early help and [repository discovery](../../Tools/repository.rb). Apply the [root command contract](../../Tools/AGENTS.md) to the wrapper and its implementation under `Apple/Apps/MrReview/Tools`. Show checkout, connection and stop details only in an interactive local session or on explicit authenticated local request. Keep unattended output safe for logging. Document setup, launch, reconnect, port conflicts and Ctrl-C beside the product. Link the instructions from [Tools](../../Tools/README.md) and Plans. Closing the app leaves the service running.

For untrusted input, launch from a separate trusted installation and identify the absolute data checkout on the Mac. Resolve tools, configuration and dependencies from the trusted side. Never build or run commands from the input tree. A trusted Git binary alone is insufficient. Even `git status` can invoke a configured filesystem monitor. Establish the trust boundary **before repository discovery**. For untrusted Git metadata, use inert file and object reads or refuse the operation. Document permitted reads and how they exclude executable configuration, inherited overrides, helpers, hooks, filters, external diffs and text conversion. Apply this rule to refresh, CLI validation, [02’s history check](02-history.md#acceptance-and-verification) and supervised runs.

Bind only to loopback. Require authentication for every review read, including assets. Propose a device credential issued after explicit local pairing. Verify service identity out of band on the Mac before exchanging secrets, use a protected connection and retain credentials in the Keychain. Support revocation and re-pairing. Keep addresses and credentials outside tracked files, links and logs. Reject unexpected hosts, cross-origin requests and arbitrary filesystem or command input. Verify the peer again on reconnect, including when a port is reused. Test the minimum app transport and network permissions without a global security exception. Reserve Tailscale and remote enrollment for 05.

### 4. Define the shared data and navigation

#### Serve the plan library

Discover each direct `Plans/YYYY-MM-DD-topic/` directory with a regular `README.md` in the registered checkout. Include existing and new unpublished plans. Do not recursively discover archives or scan other worktrees. On pairing let the owner grant the whole library, including future plans, or narrow access to specific series. Filter before exposing titles, counts, diagnostics, changes and links. Recheck every read. [04e](04e-inbox.md) adds worktrees, PRs and the activity inbox.

Build a read-only JSON REST interface with bounded responses. Give each review an opaque ID bound to the service identity and registration, for example with a service key fingerprint and a persistent registration ID. Map it to the exact checkout, branch and series. Scope page and asset IDs to that review. Preserve identities across ordinary restarts and edits. On retirement, replacement, uncertain continuity or branch switch, fail visibly and require explicit selection. Never redirect an old link by matching a path.

| Read | Minimum response |
| --- | --- |
| Library | Authorized reviews with stable IDs, titles, availability and a cursor for additions, changes and removals |
| Review | Matching build ID, authorized series identity, ordered pages and a digest for this draft |
| Page at a digest | Ordered native content blocks, inline formatting, source locations, section and figure IDs, accessible text, safe links and focus placements with reasons |
| Asset at the same digest | Declared type, size, verified bytes or a bounded preview, and source or fallback information |
| Refresh | Identify changed input or an unavailable selection. Reject mixed reads across drafts and offer reload. |

Parse once on the Mac. Keep original bytes alongside the series-relative document map so [02](02-history.md) can supply captured inputs. Preserve enough source ranges for later selection and thread placement. The app receives content data and stable identities. It owns layout, navigation and transient interaction state. Keep the server independent of window sizes and platform styling. The CLI uses the same underlying operations directly, including later validation and writes when the listener is stopped. Add authenticated operations alongside each later phase. [06](06-api.md) exercises the build check and reset on installed devices.

#### Define the series inputs

Use one deterministic map for navigation, focus, links, refresh, draft comparison and [02’s capture](02-history.md#2-capture-a-series-without-depending-on-branch-history). Show its contents and errors in the local command so the author can check what will be shared and recorded.

1. Begin with the overview and top-level numbered Markdown pages, including suffixes such as `04a-`. Show the overview first, then numbered pages in overview order and any remaining ones by filename.
2. Follow actual Markdown links to supplementary pages in this series, transitively and once per logical path. Append supplements in first encounter order. For example, [SYNC.md](SYNC.md) participates even though it has no number. Include embedded local figures.
3. For extra inputs such as chart data, support a Markdown list of relative links under `## Review inputs` on an included page. Bound file types and sizes. Explain the convention in the templates. Ordinary references to other files remain links. Never infer inputs by copying a folder.
4. Apply the following exclusions during discovery and before following each link. Read working bytes, including unpublished pages and figures matching these rules. Exclude ignored untracked files, hidden paths, review records and archives, caches and unrelated siblings. A declaration cannot override those exclusions. Treat missing, ambiguous or unsafe required inputs as visible errors. Preserve usable pages and block an incomplete capture.
5. Hash the sorted inventory of normalized logical paths, kinds and raw byte digests with unambiguous framing. Reject path collisions. Keep the map and bytes from the same read together. Recheck membership and contents before publishing a digest. Retry or report stale on change.

Constrain reads to selected pages and referenced local assets. Reject traversal, encoded escapes, symlinks, special files and replacements that escape the allowed root. Never expose a static directory. Display references outside the series as source links when safe. Do not fetch remote embeds. Treat all content as untrusted. Render raw HTML inertly. Permit only reviewed link types and require deliberate navigation.

Convert Mermaid and complex SVG on the Mac with a pinned, isolated offline renderer. Return safe zoomable previews with captions, original source and text equivalents. Bound input, dimensions, time and memory. Block scripts from documents, external resources and configuration that weakens isolation. Test rendering a real diagram and rejection of an unsafe one. On failure report the reason beside the source and continue. Do not ship a second page renderer or load the plan in a web view.

#### Keep the local reader current

Implement the read path of the [sync design](SYNC.md#catch-up-without-a-gap) now. Two local clients must see out-of-band edits without a manual reload. Keep a pinned view stable and indicate when a newer version is available. Leave mutations and the durable send queue to 03 when the first comments arrive.

1. On the Mac, persist a bounded history in SwiftData outside the checkout. Track library membership and compare each series inventory by identity and digest. Include removals and grant changes. Check for changes at startup, on filesystem activity and periodically. Reconcile against disk after interruption. Invalidate history if the service cannot establish continuity.
2. Serve an initial inventory with its matching cursor, then bounded pages of changes since a cursor. Label removals, next position, whether more pages remain and when to start fresh. Return exact versions or an explicit stale result. Never issue a cursor newer than the represented inventory.
3. Authenticate the WebSocket with the same service and grants as REST. Notify after a change is fetchable. Bound message size and reconnect with backoff. Close revoked sessions. Treat incoming signals solely as reasons to pull. Never accept commands or document mutations on that channel.
4. Persist a protected SwiftData app cache scoped to the pairing and selection, excluded from cloud backup. Stage each page with its cursor atomically. Keep the previous view until the inventory is coherent. Restart from a fresh snapshot if a required version disappears during paging. Limit retained bytes. Show missing or evicted content explicitly. Reopen cached pages after a cold launch offline with a last-sync label. Discard inaccessible data on detected revocation. Preserve the last consistent view on transient failure.
5. Serialize pulls. Catch up after subscribing, on wake and reconnect, on request and periodically while active. Repeat if another hint arrived during a pull. On cursor expiry replace the inventory from an authorized snapshot. Reject late results after selection or pairing changes. Keep pinned views labeled and restore reading position when adopting newer content.

#### Open the same destination from chat

Register `mrreview` on the shared target now. Handle incoming URLs in the receiving scene and paste through the same parser. Use explicit plan and PR routes with no version segment.

- `mrreview://plan/r7/p2` names page `p2` within a service-bound review, abbreviated `r7`. A plan needs no PR. Add parameters only as their features arrive. For example, `mrreview://plan/r7/p2?revision=002&from=001&thread=t7` selects a named comparison and thread. The example shortens stable IDs. Use full revision IDs in real links.
- From PR review, `mrreview://pr/kyleve/Stuff/665` names a GitHub PR under the current authorized pairing. Require a matching service-bound `review=r7` for private context or a pinned comparison. Include the precise comparison and location when relevant.

Accept only known routes, IDs and parameters. Never take a server address, credential, command or filesystem path from the link. Preserve the pending destination across authentication. Verify pairing, binding and access before resolving the target. Explain unsupported or unavailable destinations. Cancel stale loads and protect unsent state when another link arrives. Exercise the [shared example](07-ios.md#open-a-review-from-chat) progressively.

Implement the [chat handoff](README.md#open-the-change-from-chat) in the Plans contract and route all planning operations through it, including delegation. For each changed page supply a pinned Git source link or a labeled originating-Mac file link for unpublished work. When the trusted command can verify the registration and target, lead with a copyable app link including section and expected draft digest where applicable. A stopped service can retain valid registrations. Include installation or restart instructions as needed.

Before first registration, after a reset invalidates a binding or when the checkout or target is unknown, send the source link alone. Explain how to start `./mr-review serve` in the intended checkout and pair or register it to obtain an app link. Never invent an ID, silently switch an active checkout, expand a grant or publish merely to make a link.

### 5. Present the review

#### Build the native reader

Start at the authorized plan library. Show a readable title and enough identity to distinguish similar plans. Open the latest draft and keep a route back to the list. Distinguish an empty library, offline cached results and a partial refresh. A broken series must leave other plans usable. Restore the active reader when returning to the foreground.

Follow [the native navigation design](README.md#native-navigation-and-liquid-glass), [UI conventions](../../.agents/skills/building-ui/SKILL.md) and [glass guidance](../../.agents/skills/building-ui/references/glass.md). Use SwiftUI split and stack navigation, standard toolbar placements and native buttons, pickers and menus. Attach actions to the active scene so changing windows cannot target another review. Let the system provide Liquid Glass, scrolling behavior, title treatment and overflow on each destination. Keep native window controls, back gestures and keyboard commands. Avoid custom bar backgrounds, simulated transparency and glass on reading content. Use UIKit where needed for selectable attributed text. Verify a selection can map back to source through line wrapping and formatting before committing to a text component. Finish exact comment selection in 03.

Render headings, tables, tasks, code, captions and zoomable figures. Honor overview order and relative links. Keep location and selection when returning, resizing or reloading. Offer refresh when the digest changes. Explain missing files and unsupported blocks in place. Use semantic text sizes and accessible labels. Test full and compact presentations with the same data and production navigation.

#### Read the marked passages together

Collect entries across the series, preserving source page and order. Offer the list, a direct jump and previous/next controls across pages. In full view mark each target with a numbered label and its question, distinct from a text selection or future thread highlight. Use the same content nodes and source identities in both views. Overlapping marks share a visible range and retain every reason. Support keyboard navigation, meaningful screen reader names, visible focus and a compact layout with reasons inline on small screens.

**Focus only** collapses everything outside the union of placed targets. Keep the list accessible without rendering its prose twice. Retain page titles, ancestor headings and paths back. Show an expandable gap with counts for each omitted run and a summary for pages with no targets. Reveal one gap without leaving the mode. Following a search hit or deep link reveals its destination even inside a gap. Restore the full view near the same passage without moving keyboard focus unexpectedly. If there are no placed targets anywhere, show the complete plan and explain any unplaced notes. Recompute after a draft reload and expose newly missing targets. Toggling or expanding never writes a file.

#### Style review content with Broadway

In `MrReviewUI`, build a `MrReviewStylesheet` conforming to `BStylesheet`. Declare BroadwayCore and BroadwayUI directly where imported. Supply a deterministic default for tests and off-tree layout. Provide one root helper that seeds `broadwayRoot(themes:)` above launch and ready content in each scene. Expose the active sheet through a typed environment property backed by `bContext.stylesheet(MrReviewStylesheet.self, fallback: .default)`. Propagate it to sheets, separately hosted roots and UIKit bridges. [Broadway](../../Apple/Shared/Broadway/README.md) · [Repository styling guidance](../../.agents/skills/building-ui/references/broadway.md)

Group authored typography, spacing, colors, outlines and motion by component. Start with the reader, focus marks and launch surfaces. Extend the same sheet as diffs, threads, guidance and inbox rows arrive. Keep fixed values in nested component defaults. Resolve trait-sensitive choices in `init(context:)`. Keep measurements such as the current column width in layout. Let native controls supply Liquid Glass navigation, menus and toolbars.

For example, a focused line can use a tinted range and a labeled marker. Resolve its emphasis, contrast, text sizing and motion together. Keep the marker legible when color differentiation is unavailable. Changing appearance in a window should restyle the selected text while preserving its source anchor. The same review can then appear in two differently sized windows without either changing the other’s presentation.

### 6. Wire checks into the repository

Use temporary series for service and public command tests. Exercise real loopback pairing and requests, including offline operation with external networking disabled. Add direct tests for document mapping, link validation, digest consistency and access limits. Include these Mac host checks in CI and document their exact invocation. Register native tests and snapshots through [target guidance](../../.agents/references/targets.md). Check selection and shared schemes. Add Catalyst compilation to a macOS job and verify actual launch separately. Capture both layouts with real toolbars and controlled fixtures.

Use the installed Catalyst app for the two-window check because the shared test host disables multiple scenes. Register hosted Core and UI tests in the test project and app wiring tests with their app host. Include ordinary bundles in the shared schemes. Put distinct visual risks in the repository snapshot scheme.

Define [SnapshotKit](../../Apple/Shared/SnapshotKit/README.md) cases beside the production views in MrReviewUI. Reuse them in DEBUG previews and hosted image tests. Link [SnapshotKitTesting](../../Apple/Shared/SnapshotKitTesting/README.md) only in test bundles. Mount the real Broadway root with fresh local fixtures per case. For example, use the same focused passage and figure to check wrapping at large text sizes and highlight contrast in dark mode. Choose configurations for specific risks. Load the figure before measuring. Keep testing actual selection, scrolling and window behavior separately. [Test host](../../Tests/Project.swift) · [Test ownership](../../.agents/references/targets.md) · [Preview guidance](../../.agents/skills/building-ui/references/previews.md)

## Acceptance and verification

Run from the root after implementation. Record exact counts, revisions, captures and gaps.

| Covers | Procedure | Evidence required |
| --- | --- | --- |
| R-01 | Use the revised skill on a disposable failure scenario. Inspect its diagram in Git and in the reader. Change the failure outcome and repeat. | Source, drawing, fallback and prose agree twice. A simple text-only decision remains concise. |
| R-01, R-02 | Start the service once. Browse to the [installer trial](../2026-11-21-installer-snapshot-fixture/README.md) and the [selection study](../2026-11-21-affected-test-selection/README.md). Follow links, refresh after an edit in a disposable copy and inspect in a narrow phone layout and a wide Catalyst window. | Mermaid renders, navigation returns to the passage, overflow stays usable and reading leaves the original series untouched. |
| R-02 | Add an unpublished series during a session. Open it beside another plan. Use a narrower grant in a second client. Retire and replace a series at the same path. | Authorized lists and removals refresh without restarting. No hidden title, count, asset or hint leaks. The old link fails safely. |
| R-02, R-21 | In a copy of the selection study, list `selections.json` as chart data. Change only that file, then only the linked `RESULTS.md`. Add an unrelated private neighbor, a cycle and a missing figure. | Both included edits change the digest and refresh the reader. Ignore the private neighbor. Visit each page once. Report missing input. Carry the fixture into 02. |
| R-02, X-01–03 | Exercise help from another directory, paths with spaces, occupied port, stop, invalid inputs, forged Host, missing or revoked credentials, cross-origin read, script-bearing Markdown/SVG, broken diagrams and symlink swaps. Run the trusted wrapper on a second fixture checkout containing a decoy executable. | Clear diagnostics, no leaked bytes, execution, external requests or unexpected writes. Another process survives a port conflict. |
| R-02, X-05 | Give a disposable data checkout a marker-writing Git monitor, diff driver and filter. Exercise discovery, reads, refresh and CLI checks. Include a control that proves the marker fixture works. | The trusted service performs only inert reads or reports refusal. No marker appears on the reviewed paths. Repeat for capture in 02 and supervision in 05. |
| R-28 | Open the same series in two clients. Edit Markdown and replace a figure externally. Delete a page while the service is stopped. Drop the final hint, disable the socket and restart each process. | Observe a normal live refresh, offline reopening and automatic REST catch-up. Compare each resulting inventory with a fresh read. No lost removal, mixed content or forced navigation. |
| R-28 | Insert an edit between snapshot and subscription and another during pagination. Duplicate a hint. Separate text and figure changes across pages, interrupt installation, remove an intermediate version, expire history and replay an old response after revocation. | Checkpoint and cache agree after every restart. The fresh snapshot recovers every authorized item. No revoked data returns. Test failed authentication for both transports. |
| R-12 | Rehearse creation before registration and while serving another checkout, a delegated edit to two numbered files, an execution checkpoint and an interrupted unpublished revision. Follow the links with the reader running and stopped. Reuse the original message after a port change in a fresh app launch. Test a different service on the old port, re-pairing with colliding local IDs, an absent app, scheme suppression and paste. | Source links always work on their stated host. App links appear only for verified registrations. No secret appears. The coordinator returns the links even after failure. |
| R-21 | Author the [six-paragraph example](README.md#read-just-the-focus-areas) in a disposable series. Link a second page and a figure elsewhere in the series. Inspect Git and both app layouts. | Two paragraphs on the example page stay marked. Three gaps account for the other four. Reach each target and reason by keyboard and touch, expand one gap and restore the same passage. Test live discussion counts in 03. |
| R-21 | Repeat or edit an excerpt, reuse a figure, overlap two marks, remove all targets and reload. Try prose-only legacy notes and a link outside the series. | Preserve all reasons. Surface ambiguous or missing targets without guessing or loading external inputs. A legacy or unmarked plan remains fully readable. Verify no file changes and retain matched full and collapsed captures. |
| R-10, R-23 | Pair locally, open a review in both builds, change a figure between reads, quit and restart each process independently. Inspect requests and Git status. | Same verified input and IDs across layouts. No mixed revision, secret in links, worktree mutation or dependency on Tailscale. Unsupported versions fail clearly. |
| R-10, R-23 | Try a mismatched app, forwarded CLI and socket reconnect. Cancel a private format reset, then confirm it in a disposable installation. | Mismatch explains how to align builds. Rejected attempts and cancellation leave data intact. Reset invalidates cursors and preserves checkout bytes. Repeat in 06 with the same valid pairing and a second device whose access was revoked. Repeat with pending work in 03. |
| R-24 | Navigate and toggle focus while resizing and scrolling. Exercise transitions twice in production containers. Inspect light and dark appearance, larger text, Reduce Transparency, increased contrast and Reduce Motion. | Native Liquid Glass adapts. Check actions in overflow, edge taps, keyboard and pointer on Mac, touch layout, spoken labels and focus order. Record interaction evidence separately from settled images. |
| R-23 | Cold-open a link before pairing. Finish local setup offline before the first activation, then interrupt foreground promotion. Open two real Catalyst windows on different passages. Close one during refresh. Exercise required-step failure and Inspector separately. | One regular session owns the store and sync work. Startup and failure are visible. The original window opens its pending link once. The other retains its own destination. Inspector shows the saved read on iOS and Catalyst. A regular relaunch reopens the cache. A late result from a retired session cannot replace the new view. |
| R-24 | Mount the real Broadway root through the module boundary. Change traits and a theme override in place. Compare a focus mark in the reader, a presented surface and a UIKit host. | Each follows its own root, including at accessibility sizes. A nondefault value reaches the rendered component. This catches a second linked copy of Broadway silently falling back to defaults. Selection survives. Review light and dark snapshots and exercise native controls on both platforms. |
| R-02, R-23 | Read one fixture through the core, CLI and authenticated loopback API. Vary the caller, retire the selection mid-read and try a privileged command through the app port. | Equivalent authority gives the same content, IDs and errors. Unauthorized requests disclose no data. Retired work cannot update the replacement. |
| R-02, R-23 | Race two processes for the same store. Interrupt startup after opening it, occupy the port and stop twice with a refresh suspended. | Only one owner. Failed startup never reports ready. Shutdown waits for the worker. The next process can recover and open the store. Compare a private read forwarded to the running owner with the same command after stop. Verify exit status, local status and redacted output. |
| Integration | Run the checks below. Inspect the first CI decision for a plan-only change. | Reader changes exercise host and app checks. Plan-only changes retain the documentation shortcut. Catalyst launches on the intended Mac. Guidance and attribution agree. |

```sh
./sync-agents
./sync-agents --check
./ide --no-open
mise exec -- tuist inspect dependencies --only implicit
python3 -m unittest Tools.Tests.test_direct_imports
mise exec -- tuist xcodebuild build -workspace StuffApps.xcworkspace -scheme MrReview -destination 'generic/platform=macOS,variant=Mac Catalyst'
./test --all
./test --snapshots
./swiftformat --lint
python3 -m unittest discover -s Tools/Tests -p 'test_*.py'
./attribution --check
```

Use the generated app scheme and [running-tests](../../.agents/skills/running-tests/SKILL.md) for the actual test scopes. Verify selected bundles, run omitted new suites explicitly and exercise the public wrapper and new host tests. Include [Ruby checks](../../Tools/README.md#testing) if using a Ruby wrapper and `./shellcheck` for shell changes. Follow [distribution guidance](../../.agents/references/targets.md) for any linkage or signing changes. Record SDK, running OS, signing and actual Catalyst launch alongside simulator results. A successful generic build alone misses the [known launch risk](../../Apple/Apps/Where/RegionViewer/README.md#build-it-with-an-sdk-that-matches-your-macos).

Run native macOS tests outside the iOS host. Record the command and verify CI actually selects it. Inject deterministic time, temporary checkouts, fake command results and controllable suspension points for service tests. Follow [Where’s shutdown tests](../../Apple/Apps/Where/WhereCore/Tests/RemoteDataChangeReconcilerTests.swift). Use real processes, signals, a loopback socket and temporary disk stores for ownership and restart. Kill the host with a helper still running. Prove the helper cannot retain the store lock or listener. Reconcile uncertain effects before retrying. Check that the Mac target builds independently of the app and the portable validator still builds without Mac dependencies.

Exercise the Mac executable from a terminal without an app lifecycle. Test a failed save, restart during a refresh, graceful termination with a socket open and CLI access while the server is stopped. Use real temporary on-disk stores for reopen and recovery. Inspect the same fixture through the DEBUG tool, compare schema membership and confirm that release builds expose no inspection action. Record actual package versions, test commands and platform results. Run `./test InspectorTests` for the reused inspection path. Run the new Mac host and app suites separately for their own behavior.

## Recovery

Stop only the service you started. A restart may change its address. Reconnect through trusted settings and verify identity before retrying. Revoke lost credentials. Preserve the requested destination when possible and offer the labeled source when unavailable. Leave corrupt inputs intact. Follow [store recovery](SYNC.md#what-swiftdata-stores) on ordinary failures. Use the explicit private reset only after accepting the loss. Check for accidental generated files before publication. Markdown stays usable without the app.

## Decisions and revisions

December 6, 2026 · The request prioritizes richer plans. Start at the authoring prompts and test existing material before depending on a new format. The dedicated command keeps arbitrary plan content outside the trusted build.

December 6, 2026 · R-12 extends the initial handoff to every plan change. Local links and file fallbacks work before mobile access is available.

December 6, 2026 · [Q-16](README.md#focus-decision) adds linked review questions and reversible folding here. Block placement suffices before exact text selection and live thread counts arrive in 03.

December 6, 2026 · [Q-17 and Q-18](README.md#platform-and-controls) replace the planned web workspace with a Mac API, one app target and native Liquid Glass chrome. Earlier browser build and test instructions are superseded. Verify actual app launches, link handling and API access before advancing.

December 6, 2026 · [Q-22](README.md#sync-decision) moves the complete read and recovery path here so later operations share it from the start. Run with loopback only. Physical handoff remains in 05.

December 6, 2026 · [Q-27](README.md#service-and-persistence-decision) selects Swift and SwiftData. Verify the headless service, local store recovery and reuse of Inspector in the first working reader.

December 6, 2026 · Q-28 applies Where’s app structure from the first screen. Exercise the launch and stylesheet paths through the production root. Check that module linkage carries Broadway context into the hosted view. [Direct dependencies and type identity](../../.agents/references/targets.md#direct-dependencies-and-type-identity)

December 6, 2026 · [Q-29](README.md#shared-tooling-guidance) uses the first reader to exercise shared preview cases and real cache inspection. Bundle the attribution report now and present it in 07.

December 6, 2026 · [Q-30](README.md#mac-service-guidance) proposes a shared Mac service library. Verify native logging support, startup failure and exclusive ownership in the first end-to-end read.

December 6, 2026 · The owner approved the review findings. [Serve the checkout](https://github.com/kyleve/Stuff/pull/665#discussion_r4819233660), [group product sources](https://github.com/kyleve/Stuff/pull/665#discussion_r4819236018) and [separate plan and PR links](https://github.com/kyleve/Stuff/pull/665#discussion_r4819123456). The personal pre-release requires matching builds and allows deliberate private resets. Exercise the Git boundary and carry the input map into 02.

## Progress and evidence

- [x] Update author guidance and verify CI selection.
- [x] Verify checkout discovery, grant filtering, inert Git reads, the input map and source-only handoff.
- [x] Prove the shared target, matching builds, reset, local pairing, data API and one diagram on Mac Catalyst and the iOS simulator.
- [x] Verify SwiftData reopen and the inspection fixture, paired live refresh, persistent offline reads, cursor recovery and REST fallback.
- [x] Prove the Mac service and CLI share operations, enforce caller scope, release ownership on stop and keep diagnostics private.
- [x] Verify the Core and UI split, LifecycleKit startup and teardown, separate Inspector launch and independent windows.
- [x] Implement native reading, Broadway styles, Liquid Glass navigation, app links, focus placement and reversible folding.
- [x] Record checks, review the diff and publish.

December 6, 2026 · Began implementation from the reviewed plan at `f98e67910`. Checked the open planning PR and all three replies before starting.

December 6 · The [portable reader](../../Apple/Apps/MrReview/Portable/README.md) found 30 series in this checkout and placed all 19 of this series’ questions. Its package tests cover linked worktrees, input changes, inert Git enumeration and limits on expansion of repeated focus targets. The [authoring example](../README.md#illustrate-a-decision) covers prose, figures and focus. The public command produced a verified draft destination from a disposable registration. A direct HTTPS read with its pinned certificate returned only the granted series.

The first [Mac service](../../Apple/Apps/MrReview/Tools/README.md) check covered five Swift tests and a real process exercise in `Apple/Apps/MrReview/Tools/Tests/command_test.rb`. These passed with paired clients, WSS hints, grant revocation, contention, a restart and explicit reset. Nine offline renderer cases passed. The standalone Periscope consumer hit a duplicate MrReviewAPI target even though PeriscopeCore builds alone. Use a small typed OSLog adapter until we can share that dependency without importing the app graph. The app and service share the SwiftData schema for the DEBUG fixture.

The generated Catalyst target launched on macOS 27.0 with Xcode 27.2 after aligning the linked Catalyst targets to the installed iOS support version. Initial pairing exposed a certificate trust failure. This prompted the production transport check below. The architecture check, implicit dependency inspection, direct imports, agent checks and both attribution reports passed.

December 6 · Published the reader in [PR #667](https://github.com/kyleve/Stuff/pull/667) above #665. The live Swift client now handles streaming certificate challenges per request. After development provisioning on this Mac, the signed app paired, loaded the plan, opened another window and reopened its saved page and diagram with the service stopped. The iPhone 17 Pro simulator on iOS 27.2 did the same cold offline read. Its first link missed the requested heading. A hosted viewport test and a second real launch verified the fix. Use [app setup](../../Apple/Apps/MrReview/App/README.md) for signing.

The independent review through `62b4b87e9` found ignored Unicode filename aliases, large summary expansion, stale offline selection and missing source details. The fixes include exact Git spellings, bounded metadata and explicit navigation after layout. The final reader packages passed 13 portable and seven service tests. The public command regression now drives the actual Swift transport. The repository Python suite passed 604 tests. Rechecked the changed reader with hosted tests and the four [snapshot cases](../../Apple/Apps/MrReview/MrReviewUI/Sources/ReaderSnapshots.swift). Both attribution reports verify, including the separate host dependencies.

December 6 · The full reader verification finished. `./test --all` passed 3,170 hosted iOS tests and `./test --snapshots` passed 90 tests. These totals cover the reader baseline. The [history checks](02-history.md#progress-and-evidence) record later changes separately.

**Ordering assessment.** A lost final hint and a crash between applying a page and advancing its cursor already distinguish unsafe designs. Use periodic pulls and publish a complete local inventory with its cursor. Restart, failed checkpoint and reconnect tests exercise these boundaries. No separate model was needed or run for the read path. Reassess when [03](03-discussion.md) adds durable sends.

On the final development-signed Catalyst build, selected Inspector, quit and relaunched. The real cache showed saved reads, images, history and a library checkpoint. The isolated example service showed one checkpoint. Selected regular startup, quit and reopened the connected library without pairing again. Store tests also reopen both schemas. The two-window check established separate initial destinations.

Manual checks did not cover every interruption or accessibility combination, Inspector on the simulator, a physical phone or remote access. See each PR for hosted checks.

## Resume point

The reader is published in [#667](https://github.com/kyleve/Stuff/pull/667). [02](02-history.md#resume-point) now uses the same series map. Keep later discussion files outside it.
