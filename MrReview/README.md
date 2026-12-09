# Mr Review

Read GitHub pull requests and discuss Git-backed plans in a native iOS or Mac Catalyst app while the agent edits Markdown in Git. The Swift service on the mini reads the primary checkout and any additional standalone plans you choose to share. Keep review on that Mac or [connect a laptop over Tailscale](Tools/Tailscale.md). The service sends refresh hints over a WebSocket. Closing the app leaves the service running.

## Start at Home

Home groups work by who needs to act. Open a reply, request a batch, continue a stack or snooze one reason until later. **All reviews** also includes quiet reviews. See [how Home decides what to show](Tools/Inbox.md).

Alerts are optional on each device. Enable them for direct replies, decisions, failures and due reminders. New activity waits for the next successful refresh when the app is closed or offline. A previously scheduled reminder can still fire offline. Open the app to check the current destination.

The mini can [share another standalone checkout](Tools/README.md#share-another-standalone-checkout). Inspect the paired devices first. Each gets owner access to every selected plan. If a checkout disappears, copy unsent text from the recovery list before resetting the app.

## Read a pull request

Use a matching app and service build. On the mini, sign in to GitHub with `gh` and explicitly enable each repository. This gives **every paired device** access to its PR descriptions, comparisons and requested snapshots. Run the commands from the served checkout.

```sh
./mr-review repository enable kyleve/Stuff
./mr-review plan register kyleve/Stuff Plans/2026-12-06-plan-review
./mr-review pull read kyleve/Stuff 687
```

Registration is optional. It connects a PR to an existing writable plan in that checkout. Opening a PR never switches the branch. In the app, choose an open PR or paste its GitHub URL. The file menu and position strip navigate the pinned comparison. A wide window also offers a split diff. See [service setup](Tools/README.md) for registration, recovery and the private Git store.

## Try a local review

Use the repository’s [development setup](../README.md) on a Mac. In the trusted installation, prepare the renderer and generate the workspace.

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

Open a plan in the library or use `./mr-review link Plans/2026-12-06-plan-review/README.md`. A link can navigate within the paired library. It cannot grant access. See [planning conventions](../Plans/README.md#illustrate-a-decision) for drawings, focus questions and supplemental inputs.

For data you do not trust, use the command **from a separate trusted installation** with `--checkout /absolute/path` before the subcommand. Never run a wrapper, dependency installer or build from the data checkout. Local files can contain private material. Inspect the selection before granting access.

## Leave a comment

Select a passage or use the action on a figure. Check the quoted text and placement, then send it to the batch. A draft stays private. A successful send writes a readable event under the plan’s `review/` directory. Another person with access to the checkout can read it immediately. Inspect the Git diff before requesting publication. Replies keep the thread open for your decision.

To leave advice without opening a thread, add guidance. Agents can propose a requirement. Only the owner can adopt it. See the [command guide](Tools/README.md) to inspect or change a discussion with the app closed.

## Get an answer or request review

[Link the originating Codex conversation](Tools/Codex.md) on the Mac. **Ask now** can then investigate the checkout in a read-only copy of that conversation while you keep working. The answer goes into the selected thread. You can also explicitly configure fresh Codex sessions.

For edits or publication, inspect the batch and send the approved reference to the original conversation. Paste it there or resume it through the Mac command. Copying alone leaves it pending. Check unfinished edits after moving a question. See [sign-off and completion](Tools/Clearance.md) for the separate GitHub and local checks.

## Read a previous review

Follow [the capture guide](../Plans/README.md#name-a-review-revision) to name a proposal. Open its timeline in the app, read the reason and compare any earlier version. The Mac resolves each requested version and its figures independently. The app aligns the two pinned sets of blocks by source and asset digest. An edit between unchanged passages stays together when a more precise pairing would be a guess. Large rewrites retain the full changed middle. You can always return to the draft.

For a shareable comparison use `./mr-review link Plans/SERIES/PAGE.md --revision ID --from BASE`. Omit the base for clean reading. Register a separate checkout to keep its drafts and links distinct. The original Git entry and immutable IDs survive.

## Update and recover

On Mac, use **Mr Review → Check for Updates…** in a [packaged build](Tools/MacUpdates/README.md). The private feed works even when the review service requires a newer client.

Install the matching set of app and service builds. Keep the build ID in [the shared API](API/README.md) in sync. On mismatch, update and reconnect. Ordinary interruptions and expired sync cursors do not require a private reset.

**Keep the existing pairing whenever the installed builds support it.** A Sparkle update alone needs no new code. Keep the same service registration and private home. Check the release instructions before a coordinated upgrade. If the service rejects its stored build or format, stop and preserve the original installation. Never edit its build marker to force it open.

**Build 0011 still clears pairing on reset.** [Phase 06](../Plans/2026-12-06-plan-review/06-api.md#upgrade-guidance) plans to separate pairing from review data. Until that ships, follow [continuity and recovery](Tools/README.md#continuity-and-recovery). For a breaking private format change, copy anything important out first. A reset discards the affected installation’s private data. Stop the service before using `./mr-review reset --confirm`. Re-pair and obtain fresh links after resetting a registration. Checkout files stay in place. A device-only reset cannot revoke its credential on the Mac. Revoke the old device there.

## Test a change

After installing the dependencies above, use `./test --dry-run` to preview the selection and `./test` to run it. On a stack, pass `--base` with the parent branch to both commands. Affected runs include the standalone Mac checks. To run those alone use `./test MrReviewHostTests`. The [CI selection guide](../Tools/README.md#mr-review-changes) explains when a PR can use the focused iOS schemes and what restores full coverage.

## Implementation

- [API](API/README.md) contains the shared wire values and navigation parser.
- [Portable](Portable/README.md) owns series discovery, document mapping and focus placement.
- [Tools](Tools/README.md) owns the local service and command. The renderer uses the trusted checkout’s pinned Node modules and Playwright Chromium offline. Run `node --test MrReview/Tools/Render/render.test.mjs` after changing it. Diagrams that need scripts, configuration directives or external resources may require reading the source instead.
- The app target assembles MrReviewCore and MrReviewUI. Generate it from the root workspace. The [execution plan](../Plans/2026-12-06-plan-review/README.md) distinguishes the current reader from later PR review and private network access.
