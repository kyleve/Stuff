# Mr Review

On the mini, use [Mr Review Server](Tools/ServerApp/README.md) to pair devices, check the library and manage startup. The background service stays available when you close the admin window.

Read GitHub pull requests and discuss Git-backed plans in a native iOS or Mac Catalyst app while the agent edits Markdown in Git. The Swift service on the mini reads the primary checkout and any additional standalone plans you choose to share. Keep review on that Mac or [connect a laptop over Tailscale](Tools/Tailscale.md). The service sends refresh hints over a WebSocket. Closing the app leaves the service running.

## Start at Home

On Mac, choose **Mr Review → Settings…** or press ⌘, to open the Settings window. On iPhone or iPad, tap the gear. Search for a control or use **Connection** to check the paired Mac. Choose **Settings → Notifications** to change inbox alerts on this device.

Home lists new PRs first. After you open a review, Home groups its remaining work by who needs to act. Open a reply, request a batch, continue a stack or snooze one reason until later. **All reviews** also includes quiet reviews. See [how Home decides what to show](Tools/Inbox.md).

Alerts are optional on each device. Enable them for direct replies, decisions, failures and due reminders. New activity waits for the next successful refresh when the app is closed or offline. A previously scheduled reminder can still fire offline. Open the app to check the current destination.

The mini can [share another standalone checkout](Tools/README.md#share-another-standalone-checkout). Inspect the paired devices first. Each gets owner access to every selected plan. If a checkout disappears, copy unsent text from the recovery list before resetting the app.

## Read a pull request

Use the same API version on the app and service. On the mini, sign in to GitHub with `gh` and explicitly enable each repository. This gives **every paired device** access to its PR descriptions, comparisons and requested snapshots. Run these examples from the trusted installation. For a separate library, insert `installed` after `./mr-review` to follow the login job, or use `--checkout /absolute/path` with the matching private home.

```sh
./mr-review repository enable kyleve/Stuff
./mr-review plan register kyleve/Stuff Plans/2026-12-06-plan-review
./mr-review pull read kyleve/Stuff 687
```

Registration is optional. It connects a PR to an existing writable plan in that checkout. Opening a PR never switches the branch. In the app, choose an open PR or paste its GitHub URL. Use the [file tree, compact rail or zoomable review map](MrReviewUI/README.md#read-a-pull-request) to move through the pinned comparison. A wide window also offers a split diff. See [service setup](Tools/README.md) for registration, recovery and the private Git store.

## Try a local review

Use the repository’s [development setup](../../../README.md) on a Mac. In the trusted installation, prepare the renderer and generate the workspace.

```sh
mise exec -- npm ci
mise exec -- npx --no-install playwright install chromium
./ide --no-open
./mr-review serve
```

Follow [app setup](App/README.md) for a Mac development profile and Keychain signing. Run the **MrReview** scheme on Mac Catalyst or an iPhone simulator. In another terminal request a one-time code.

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

## Get an answer or request review

[Link the originating Codex conversation](Tools/Codex.md) on the Mac. **Ask now** can then investigate the checkout in a read-only copy of that conversation while you keep working. The answer goes into the selected thread. You can also explicitly configure fresh Codex sessions.

For edits or publication, inspect the batch and send the approved reference to the original conversation. Paste it there or resume it through the Mac command. Copying alone leaves it pending. Check unfinished edits after moving a question. See [sign-off and completion](Tools/Clearance.md) for the separate GitHub and local checks.

## Read a previous review

Follow [the capture guide](../../../Plans/README.md#name-a-review-revision) to name a proposal. Open its timeline in the app, read the reason and compare any earlier version. The Mac resolves each requested version and its figures independently. The app aligns the two pinned sets of blocks by source and asset digest. An edit between unchanged passages stays together when a more precise pairing would be a guess. Large rewrites retain the full changed middle. You can always return to the draft.

For a shareable comparison use `./mr-review link Plans/SERIES/PAGE.md --revision ID --from BASE`. Omit the base for clean reading. Register a separate checkout to keep its drafts and links distinct. The original Git entry and immutable IDs survive.

## Update and recover

On Mac, use **Mr Review → Check for Updates…** in a [packaged build](Tools/MacUpdates/README.md). The private feed works even when the review service requires a newer client.

On iPhone or iPad, open **Settings → App Updates** to check your installed channel or browse other builds. For a first install or an older version that opens Safari, use the [install site](https://kyleve.github.io/Stuff/apps/mrreview/).

On either platform, check the [API version](API/README.md) when connecting. A newer download can use the same API. A mismatch pauses sync. Install compatible software and retry with the saved pairing.

For the first switch from 0011 follow the [one-time handoff](Tools/Upgrade0013.md). Keep that installation intact until you have accounted for work on every device. Its reset command removes pairing. The new installation requires one new code per device.

For later updates use the [release command](Tools/MacUpdates/Release.md). Keep the same installation identity and private home. [Reset review data](Tools/README.md#continuity-and-recovery) only when necessary. Preserve private work first. Review storage can be replaced while the device remains paired. Forgetting a connection locally cannot revoke its grant on the mini. Revoke a lost device there.

## Test a change

After installing the dependencies above, use `./test --dry-run` to preview the selection and `./test` to run it. On a stack, pass `--base` with the parent branch to both commands. Affected runs include the standalone Mac checks. To run those alone use `./test MrReviewHostTests`. The [CI selection guide](../../../Tools/README.md#mr-review-changes) explains when a PR can use the focused iOS schemes and what restores full coverage.

## Implementation

- [API](API/README.md) contains the shared wire values and navigation parser.
- [Portable](Portable/README.md) owns series discovery, document mapping and focus placement.
- [Tools](Tools/README.md) owns the local service and command. The renderer uses the trusted checkout’s pinned Node modules and Playwright Chromium offline. Run `node --test Apple/Apps/MrReview/Tools/Render/render.test.mjs` after changing it. Diagrams that need scripts, configuration directives or external resources may require reading the source instead.
- The app target assembles MrReviewCore and MrReviewUI. Generate it from the root workspace. The [execution plan](../../../Plans/2026-12-06-plan-review/README.md) distinguishes the current reader from later PR review and private network access.
