# 07 — Review plans and PRs in Mr Review for iOS

- **Status** outline
- **Depends on** [06 — Shared review API](06-api.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

On the train, open the offline guide plan on your iPhone. Jump to the agent's reply, compare the two diagrams and read why the failure path changed. Resolve the thread or ask a follow-up without losing your place. Back at the Mac, the same conversation is waiting in the checkout.

This delivers [US-06](README.md#user-stories), [R-11, iOS opening for R-12 and combined review for R-18](README.md#requirements). Preserve the review and publication rules in R-03–10 and [X-01–06](README.md#not-required-and-explicitly-avoided). A native iPhone client is the proposed first target. Decide the device scope and installation route in [Q-09](README.md#later-decisions).

## Open a review from chat

Tap **Open in Mr Review** in the agent’s message. Register `mrreview` as the [custom URL scheme](https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app) on the app target and route incoming links through the receiving [SwiftUI scene](https://developer.apple.com/documentation/swiftui/view/onopenurl%28perform%3A%29). Use the [same destination](06-api.md) as the linked browser review. These example URLs describe one selection in the illustrated review. Replace the example HTTPS host with the configured private origin.

```text
mrreview://review/v1/r7/p2?revision=002&from=001&thread=t7
https://mrreview.example/review/v1/r7/p2?revision=002&from=001&thread=t7
```

In the app link, `review` is a fixed route name. Map it to the browser’s `/review/` path on the configured server. Keep the remaining path and query intact.

Teach the agent’s link generator to offer the app link beside the working browser link in supported chats. Also put **Open in Mr Review** on the private review page. That gives a route from chat clients that suppress custom schemes. Keep reading in the browser possible without an installed app.

An ordinary HTTPS Universal Link would be convenient. [Apple’s associated domains documentation](https://developer.apple.com/documentation/xcode/supporting-associated-domains) and [TN3155](https://developer.apple.com/documentation/technotes/tn3155-debugging-universal-links) describe the usual Apple CDN fetch and alternate development arrangements. A private Tailscale origin is unreachable to the normal fetch. Keep the registered scheme independently usable. Only promise direct HTTPS app opening if verified for the intended installation and chat client. Keep the service private.

Treat inbound links as untrusted navigation requests. Other apps can claim a custom scheme. Include no secret, filesystem path, arbitrary server address or comment body. Validate the route and resolve it only against the configured, authenticated Mac. Require pairing if needed and resume the exact destination afterwards. Never post, resolve or run anything by opening a link.

On cold launch, navigate after initialization. In a running scene, preserve unsent text and prevent an earlier load from replacing the newly selected review. On disconnection, offer reconnect and retry. For an invalid or retired destination explain what failed and let the owner choose another review.

## The first useful trip through the app

1. Connect to the configured Mac mini over Tailscale and establish a revocable owner session. Explain whether the service is unreachable, authorization expired or the API needs a newer app. Keep credentials in device-protected storage.
2. Open an exposed review and resume a page or thread. Show the branch and whether the reader is following the draft or a named revision. Step through history, toggle changes and inspect a figure at a readable scale.
3. Select a passage or figure. Default each plan message to **Add to batch**. To get one answer in the thread, choose **Ask now** for that message. Return to the open list, including detached discussions. Keep the requested-batch handoff for edits and publication.
4. Refresh on return. Follow a reply to the exact change, reply, reattach, resolve or reopen. Distinguish what is saved on the Mac from what has reached Git. Clearly mark stale views.
5. Lose connectivity during submission or background the app. Retain the unsent text and target, reconcile the original operation on return and ask for a new placement if necessary. Never apply a late result to a different open review.

If the app retains private pages or unsent text, scope them to the owner and the relevant checkout or PR comparison and exclude them from cloud backup and sync. Decide how long they survive interruption. On sign-out or detected revocation, clear protected caches and prevent replay under a new session. Warn about unsent text before voluntary sign-out. Test revocation on reconnect and document what remains accessible while offline.

## Review the PR on the phone

Open a PR at the same head as the browser. Move between the diff and its plans without losing position or typed text. Inspect the full comparison, preview personal rules, override one for this PR and expand a folded edit with touch or VoiceOver. Opening a code link uses the same scene routing and reveals the original side. Standalone plan links keep their current meaning.

In both views start with [review focus](README.md#read-just-the-focus-areas) highlighted. Give reasons, unplaced references and threads distinct accessible labels. Test **Focus only** with enlarged text and VoiceOver. Read a reason, hear the folded counts, follow a hidden thread and restore the full view. Match browser placement and precedence after a PR body edit and a plan version switch.

Use different actions and confirmation text for local plan comments and GitHub feedback. Preview the exact account, target and text before explicitly submitting code feedback through the Mac. On interruption show what is still private, confirmed or uncertain. Reconcile before offering retry. Never place GitHub credentials on the device.

For [R-19 and R-20](README.md#requirements), show where each answer will live before asking. Rejoin the Mac’s request after backgrounding or losing connectivity. Show unavailable or revoked access without silently changing the action. A plan answer remains open for the owner to resolve. A private code answer stays out of the plan. Offer text selection and **Copy to draft** with attribution, followed by a separate submission preview. There is no immediate edit action.

Demonstrate the [mixed lockfile example](04b-diff-rules.md) on the phone and browser with the same settings. Verify matching visible changes and discussion targets, including a reply on a removed line. Use controlled submission fixtures and the authorized delivery check from [04c](04c-code-discussion.md). Repeat with a changed PR head while the app is backgrounded and with a code-only PR that has no plan checkout.

Interrupt an immediate question in each discussion type. Reopen the app and verify one answer in the same place as the browser. Copy a private excerpt, cancel submission and confirm the attributed draft survives without a GitHub post. Verify that tapping a link never requests an answer.

## Design choices to test

Use **Mr Review** as the display name. The [proposed identifiers](README.md#product-name-and-identifiers) are `MrReview` for the target and build scheme and `com.stuff.mrreview` for the bundle. Verify signing and scheme registration during implementation.

Use the existing [app project](../../Apps/Project.swift) and [target and distribution guidance](../../.agents/references/targets.md) when choosing a target, tests and a private device install. Follow [UI conventions](../../.agents/skills/building-ui/SKILL.md). A SwiftUI shell can own navigation and discussion. Compare native document rendering with reusing the isolated web renderer for diagrams, diffs and selection. Judge both with the same long plan, overlapping highlights, Dynamic Type and VoiceOver. Keep untrusted page content isolated from native credentials and privileged actions.

The app is a client of 06. Keep named revisions, placement decisions and completion checks on the Mac. The first trip needs no push service, separate mobile database of record, background offline publishing, public store release or Git credentials.

## Resume point

December 6, 2026 · The owner requested a later app outline. The later PR extension adds code review to the same client. Use the experience of reviewing on mobile Safari in 05 to settle [Q-09](README.md#later-decisions) before finalizing 06. Once the independent client passes 06, expand this outline with the chosen target, installation, rendering, accessibility, interruption and recovery checks.

Demonstrate the trip on an installed phone off the home network, using the same review in Safari and the agent checkout. Include an interrupted post, branch retirement, an expired session and owner resolution. Capture the comparison at normal and enlarged text sizes. Inspect the Git diff for one correctly placed conversation. Record simulator, snapshot and physical-device evidence separately. Implementation has not started.

For the December 6 chat-link addition, check the installed name and tap the actual **Open in Mr Review** link with the app closed, already viewing another review and absent. Check that both supported entry paths land on the same comparison and thread, including after authentication. Record whether the chat client permits a direct scheme tap or needs the browser action. Change a linked draft before pairing and check that both clients flag the change. Test malformed links, rapid successive taps and unavailable Tailscale. Verify that opening alone leaves Git and thread state untouched.
