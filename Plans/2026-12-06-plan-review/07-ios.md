# 07 — Review plans in an iOS app

- **Status** outline
- **Depends on** [06 — Shared review API](06-api.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

On the train, open the offline guide plan on your iPhone. Jump to the agent's reply, compare the two diagrams and read why the failure path changed. Resolve the thread or ask a follow-up without losing your place. Back at the Mac, the same conversation is waiting in the checkout.

This delivers [US-06](README.md#user-stories) and [R-11](README.md#requirements). Preserve the review and publication rules in R-03–10 and [X-01–04](README.md#not-required-and-explicitly-avoided). A native iPhone client is the proposed first target. Decide the device scope and installation route in [Q-09](README.md#later-decisions).

## The first useful trip through the app

1. Connect to the configured Mac mini over Tailscale and establish a revocable owner session. Explain whether the service is unreachable, authorization expired or the API needs a newer app. Keep credentials in device-protected storage.
2. Open an exposed review and resume a page or thread. Show the branch and whether the reader is following the draft or a named revision. Step through history, toggle changes and inspect a figure at a readable scale.
3. Select a passage or figure, post a question and return to the open list. Include detached discussions. Offer the same requested-batch handoff as the browser. Reading feedback never starts an agent run.
4. Refresh on return. Follow a reply to the exact change, reply, reattach, resolve or reopen. Distinguish what is saved on the Mac from what has reached Git. Clearly mark stale views.
5. Lose connectivity during submission or background the app. Retain the unsent text and target, reconcile the original operation on return and ask for a new placement if necessary. Never apply a late result to a different open review.

If the app retains private pages or unsent text, scope them to the owner and checkout and exclude them from cloud backup and sync. Decide how long they survive interruption. On sign-out or detected revocation, clear protected caches and prevent replay under a new session. Warn about unsent text before voluntary sign-out. Test revocation on reconnect and document what remains accessible while offline.

## Design choices to test

Use the existing [app project](../../Apps/Project.swift) and [target and distribution guidance](../../.agents/references/targets.md) when choosing a target, tests and a private device install. Follow [UI conventions](../../.agents/skills/building-ui/SKILL.md). A SwiftUI shell can own navigation and discussion. Compare native document rendering with reusing the isolated web renderer for diagrams, diffs and selection. Judge both with the same long plan, overlapping highlights, Dynamic Type and VoiceOver. Keep untrusted page content isolated from native credentials and privileged actions.

The app is a client of 06. Keep named revisions, placement decisions and completion checks on the Mac. The first trip needs no push service, separate mobile database of record, background offline publishing, public store release or Git credentials.

## Resume point

December 6, 2026 · The owner requested a later app outline. Use the experience of reviewing on mobile Safari in 05 to settle [Q-09](README.md#later-decisions) before finalizing 06. Once the independent client passes 06, expand this outline with the chosen target, installation, rendering, accessibility, interruption and recovery checks.

Demonstrate the trip on an installed phone off the home network, using the same review in Safari and the agent checkout. Include an interrupted post, branch retirement, an expired session and owner resolution. Capture the comparison at normal and enlarged text sizes. Inspect the Git diff for one correctly placed conversation. Record simulator, snapshot and physical-device evidence separately. Implementation has not started.
