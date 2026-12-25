# Mr Review

On the mini, use [Mr Review Server](Tools/ServerApp/README.md) to pair devices, check the library and manage startup. The background service stays available when you close the admin window.

Read GitHub pull requests and discuss Git-backed plans in a native iOS or Mac Catalyst app while the agent edits Markdown in Git. The Swift service on the mini reads the primary checkout and any additional standalone plans you choose to share. Keep review on that Mac or [connect a laptop over Tailscale](Tools/Tailscale.md). The service sends refresh hints over a WebSocket. Closing the app leaves the service running.

The [client core](MrReviewCore/README.md) and the [service](Tools/README.md) can run together in [two-device tests](Tools/README.md#run-a-review-on-two-devices). The reader screens, app target and Sparkle plug-in arrive in [the reader PR](https://github.com/kyleve/Stuff/pull/714). Follow links to those directories on that branch.

## Try a local review

Use the repository’s [development setup](../../../README.md) on a Mac. In the trusted installation, prepare the renderer and generate the workspace.

```sh
mise exec -- npm ci
mise exec -- npx --no-install playwright install chromium
./ide --no-open
./mr-review serve
```

See [local commands](Tools/README.md) for the library and device controls. With a matching reader installed, request a one-time code in a second terminal.

```sh
./mr-review pair
```

Enter the address, six digits and a recognizable device name. The local address includes the certificate fingerprint. Keep the code private. It expires in five minutes. The app saves a separate credential in Keychain.

**Every paired app acts as the owner.** It can read every plan, including unpublished edits and future additions, see shared drafts, leave comments, adopt guidance and resolve threads. Pair only your devices. Use `./mr-review devices` and `./mr-review revoke ID` on the Mac to remove one installation. Stop with Ctrl-C and restart in the same checkout to reconnect.

Upgrading from an earlier reader? Preserve pending work with the old build first. [Check the recovery options](Tools/README.md#continuity-and-recovery). Never promote an older restricted credential to owner access.

Open a plan in the library or use `./mr-review link Plans/2026-12-06-plan-review/README.md`. A link can navigate within the paired library. It cannot grant access. See [planning conventions](../../../Plans/README.md#illustrate-a-decision) for drawings, focus questions and supplemental inputs.

For data you do not trust, use the command **from a separate trusted installation** with `--checkout /absolute/path` before the subcommand. Never run a wrapper, dependency installer or build from the data checkout. Local files can contain private material. Inspect the selection before granting access.

## Leave a comment

Select a passage or use the action on a figure. Check the quoted text and placement, then send it to the batch. A draft stays private. A successful send writes a readable event under the plan’s `review/` directory. Another person with access to the checkout can read it immediately. Inspect the Git diff before requesting publication. Replies keep the thread open for your decision.

To leave advice without opening a thread, add guidance. Agents can propose a requirement. Only the owner can adopt it. See the [command guide](Tools/README.md) to inspect or change a discussion with the app closed.

## Test a change

Run `mise exec -- ruby Apple/Apps/MrReview/Tools/host_tests.rb` for the shared packages, service and two-device checks. See the [verification guide](Tools/README.md#verification) for focused runs.

## Implementation

- [API](API/README.md) contains the shared wire values and navigation parser.
- [Portable](Portable/README.md) owns series discovery, document mapping and focus placement.
- [Tools](Tools/README.md) owns the local service and command. The renderer uses the trusted checkout’s pinned Node modules and Playwright Chromium offline. Run `node --test Apple/Apps/MrReview/Tools/Render/render.test.mjs` after changing it. Diagrams that need scripts, configuration directives or external resources may require reading the source instead.
