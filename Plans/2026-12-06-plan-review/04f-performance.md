# 04f — Open reviews without waiting for a refresh

- **Status** executing
- **Depends on** the implemented [reader](04a-pr-reader.md) through [Home](04e-inbox.md). Their installed trials stay open.
- **Next** [Prepare updates](06-api.md), then measure the installed experience in [the phone trial](05a-phone.md).
- **Decision** December 9, 2026. The owner reported that clicks work but content takes seconds to arrive. They requested this phase and its implementation. It delivers [R-39](README.md#requirements).

## Summary

Waiting for every file and discussion to refresh can delay the first page of a review.

1. **Start reading the saved comparison while the mini checks for changes.** Show how recently it was verified and recheck the target before sending anything.
2. **Open a new PR as soon as its first page is ready.** Keep missing pages visible as gaps until they arrive.

## Measure the wait to start reading

In the [matched service runs](#first-visit-results), the first change in a neighboring PR arrived in 140 ms, down from 1.22 s. Neither timing includes Tailscale or rendering. On each installed device, measure both the wait to start reading and the wait to confirm the latest content.

## Review focus

- [Shorten the first visit](#shorten-the-first-visit). Can you start reading while another PR downloads, and what should happen if access changes during that download?
- [Reopen a PR](#reopen-a-pr). If GitHub takes ten seconds, what can you read now? What must wait?
- [Lose access mid-refresh](#keep-the-right-version). Can a late response bring back a retired review?
- [Measure the result](#measure-the-result). Separate the first useful screen from the time to verify the latest head.

## Reopen a PR

You were reading file three of #696. Open it again on the laptop. Return to the saved comparison immediately and show when it was checked. If the author pushed, offer the new comparison. Keep your place, drafts and comments attached to the version you read. Recheck the target before sending anything. A saved view alone can never prove clearance.

For a first visit, the mini can usually prepare the comparison as soon as it discovers the PR. Return the summary, file list and enough information to begin reading. Show the first useful page while the remaining files load. If the mini is still fetching, show what is known, allow navigation away and share that work with a second reader. Never report missing pages as a complete review.

![Git and GitHub feed background work. The mini serves prepared data. Each device reads locally and refreshes only what changed. Writes verify the live target.](illustrations/prepared-reads.svg)

### What travels to each device?

| When | Content | If the connection drops |
| --- | --- | --- |
| When a device becomes active | Home, enabled sources, review summaries and outstanding actions | Show the last authorized values with their freshness visible. |
| While reading | The current comparison, nearby files, rules and discussion | Keep reading the saved version. Explain any gaps. |
| On demand | Older versions, distant files and full images | Show an explicit unavailable state and retry when reachable. |
| When the owner edits | Save drafts, queue eligible operations and keep their original IDs | Preserve the existing [delivery and recovery rules](SYNC.md#when-a-save-is-interrupted). Submission still requires confirmation. |

Keep a bounded device cache. SwiftData owns structured state. Large immutable payloads can use its external disk storage or private files. Eviction can cost a download. It must never discard the only copy of a draft, an uncertain delivery or a review decision.

## Shorten the first visit

The exploratory runs below motivated the changes. Use the separate [matched runs](#first-visit-results) to judge the result.

Open [#696](https://github.com/kyleve/Stuff/pull/696) just after enabling Stuff. The mini has to learn which commits to compare and get their history. In three fresh libraries the median wait through the first text change was **6.63 seconds**. Roughly 1.35 seconds went to discovering PRs and 5.06 seconds to fetching Git history. The first patch itself took about 59 ms. That experiment deliberately started empty. A restart, a new device and an ordinary new PR all keep the mini’s private Git history. The owner chose to pay for the initial download once. Leave setup unchanged and do not import local checkouts.

The more common case is a new PR whose history overlaps a review you already opened. In our test we opened #709 first, then #696. The median for #696 was still **967 ms**. We saw a requested review wait behind an unrelated download and then contact GitHub for commits already on disk. Once discovery had prepared the comparison, one first visit took **61 ms**, almost all of it reading the first patch. These are local HTTPS measurements on [#709](https://github.com/kyleve/Stuff/pull/709), using the [same five files and setup](#what-the-mini-measured). They exclude device rendering. Time these cases separately.

| When | What the mini should do | How to tell it worked |
| --- | --- | --- |
| Opening a new comparison | Use the exact base and head that GitHub identified. If the mini already has usable objects for both, skip the transfer. Fetch missing history normally. | Count transfers. Try a missing object and a moved head. Never substitute a local branch tip or silently serve an incomplete comparison as current. |
| Opening B while discovery works on A | Start with the requested PR when learning the list. Allow one requested comparison alongside one background comparison. Share matching Git work even if the description changes. Show the correct description for each version. Keep temporary Git references separate. | Stall A and read B. Also request A twice. Check that one capture serves both readers. Disable the repository during capture and verify late results cannot restore access. |
| Discovering a comparison | Prepare the first eligible text patch with the reader’s usual context in the existing bounded cache. Leave images and other files on demand. | The first ordinary read can reuse the patch. A failed warm-up leaves the summary usable and allows a retry. |

When opening a listed PR triggers discovery in an empty store, start one shared download for that PR. If another download was already underway, let the two overlap so the reader can proceed. Keep the existing limits on saved patches and retry failed reads on demand. GitHub still decides access and which commits belong to the PR. Keep the existing app, HTTP contract and checks before acting.

## Build in order

1. **Take indexing out of navigation.** Reconcile checkout changes in bounded background work. Read shared inputs once where possible, publish coherent versions and derive Home from prepared facts. Reuse the service’s existing private state. Preserve a deliberate way to refresh from disk. A slow scan must leave unrelated reads responsive.
2. **Prepare open PRs.** Discover changes without a connected window. Coalesce matching work, prioritize requested reviews and bound concurrent Git and GitHub work. Reuse exact comparisons and immutable objects. Refresh mutable stack, discussion and access information independently. Preserve the last usable result through an outage and identify stale or incomplete information.
3. **Make common reads cheap over HTTP.** Give Home, listings, comparisons and files addressable GETs alongside existing plan reads. Keep explicit commands for writes. Validate private representations with ETags. Check build and authorization even on a 304. Reuse connections, compress useful responses, bound decoded bytes and cancel obsolete work. Avoid serial requests before the first file. Combine data when it saves a trip without delaying useful content.
4. **Refresh only what changed.** Use versioned invalidation for related resources. A WebSocket hint wakes the client. REST supplies the authoritative changes and recovers missed hints after disconnect. A small periodic check covers lost notifications. A restart or unknown version requires reconciliation. Coalesce overlapping requests. Respect local pending work, reminders, authorization expiry and deliberate refresh even when remote versions stay still.
5. **Read locally first.** Restore scoped Home and recent comparisons on launch. Revalidate in the background. Fetch missing data progressively, prefetch a bounded amount near the viewport and share duplicate reads. Keep scenes independent. Measure both devices before accepting the interaction targets.

Keep the current Swift service, native apps, REST, sockets and private Tailscale deployment. Git remains authoritative for plan records and GitHub for posted code review. The mini maintains the views needed for reading. Devices select what to retain. Avoid a second general database replication protocol.

## Keep the right version

A comparison identifies exact commits. Its patch can be reused. The latest pointer, access, rule choices, progress and threads can change independently. Include every input that changes a representation in its identity or validator, including pagination. Never apply current rules, drafts or validation to the wrong comparison. Reuse a recent GitHub access check only within its existing short lifetime. A timeout never extends it. Retirement invalidates in-flight checks even when the same repository returns. Scope every saved response to its paired installation and registration. A different device or source cannot reuse its authorization.

Check access before disclosing even a title, hint or validator. On confirmed loss of access, hide affected saved content and reject late results. Preserve recovery text under existing rules. A timeout alone leaves the last authorized offline copy intact. Recheck authority and the selected version after suspended work and immediately before effects. A stale background completion must never replace a newer result. Keep writes, review submission and sign-off authoritative even if reads are stale.

Exercise the race between background completion, invalidation and retirement with a bounded model and deterministic tests. Verify that the mini checks the selected source and the app checks the current pairing before accepting a late result. Test replacement under the same address, reordered completions, dropped hints, duplicate requests, cancellation, restart and shutdown. Check that a failed refresh cannot strand the next one. Re-run the real paired HTTPS and WebSocket tests. Keep credentials and private content out of timing logs.

## Measure the result

Use the shipped 0011 source and the candidate on the same mini, isolated storage, a copy of the 30-plan library and the same five-file PR #696. Keep the live installation untouched. Record the exact comparison, trial counts, first and repeated timings, bytes and upstream work. Separate GitHub variability from local work. Report slow cases as well as typical times. Use deterministic work counts and synchronization barriers in CI. Treat wall time as evidence on named hardware.

| Probe | Initial local HTTPS observation on 0011 | Desired behavior |
| --- | --- | --- |
| Open #696 by number | 8.09 s first, 4.65 s median across two repeats | Prepared reopen avoids reconstructing the same comparison. |
| Open the saved comparison | 5 ms median in three reads with recent authorization | Keep immutable reads cheap. |
| List sources while Home loads | 4 ms idle, 1.16 s during Home, medians of three | No wait behind a library scan. |
| Refresh without changes | Full scans and dependent requests recur | A small version check suffices when no work is due. |

Measure tap to useful content separately on a laptop and phone. Aim below 100 ms for saved Home and PRs, immediate movement between loaded files and below 500 ms for the first useful content of a newly prepared PR on a healthy connection. Record cold misses and time to freshness separately. Try a large stack, a multi-page diff, a plan with figures, two windows and an offline return. While refreshing, type a draft and scroll. Check memory, disk limits, energy and request counts. Count visible Home rows or a confirmed empty inbox. For code, count the summary and a readable first or requested change. Record unavailable files separately.

## Progress and resume

The first round is ready for review against [revision fourteen in #702](https://github.com/kyleve/Stuff/pull/702). The [first visit results](#first-visit-results) cover the follow-up above #709. The live mini and released apps still use 0011. Keep acceptance open until the owner has reviewed the changes and tried both devices.

### What to review in the stack

| Change | What to check |
| --- | --- |
| [Private HTTP reads](https://github.com/kyleve/Stuff/pull/703) | Common reads have GET addresses. An authenticated 304 can reuse the exact body and continuation in the pairing’s bounded memory cache. Large JSON can travel compressed. Commands and oversized selectors stay in POST bodies. |
| [Plan index](https://github.com/kyleve/Stuff/pull/704) | Background scans publish verified Home facts. A deliberate refresh still checks disk. A delayed alert check revisits the plan after GitHub returns. |
| [Prepare open comparisons](https://github.com/kyleve/Stuff/pull/705) | Discovery runs without an open reader. One speculative Git transfer runs at a time. Concurrent requests share work. A damaged current comparison can be rebuilt. An explicit old link must still identify exactly those bytes. |
| [Selective refresh](https://github.com/kyleve/Stuff/pull/706) | The socket wakes the app. REST versions sampled before reading recover missed changes. A 15-second foreground poll also checks pending delivery. A full check each minute catches due reminders, expired access and failed window reads. An unchanged poll usually skips Home, whose check time changes on each read. |
| [Share text patches](https://github.com/kyleve/Stuff/pull/707) | Two devices or a rule read can reuse the same successful patch after checking access and the pinned manifest. The mini keeps up to 64 entries and 16 MiB of encoded content. A later request retries a failed read. |
| [Read saved content](https://github.com/kyleve/Stuff/pull/708) | Show saved Home and comparisons while checking for changes. Keep windows independent. Offer a newer comparison without moving the reader. Show a read-only preview while later pages load. Fetch text alongside rules and prefetch at most one nearby text patch per reader. Images stay on demand. |

The first response already includes the summary and a page of files. Keep patch bytes separate so a large first file cannot hold up that response or force a download on a jump elsewhere. The app reuses the existing bounded SwiftData store. Unsent work has its own retention rules.

### What the mini measured

![Local HTTPS timings for the same five-file comparison. Reopening through the first patch fell from 5.02 seconds to 8 milliseconds. The first uncached open still took seconds.](illustrations/read-times.svg)

| Request | Shipped 0011 | Candidate 0012 |
| --- | ---: | ---: |
| First open by number, one trial | 8.95 s | 7.28 s |
| First text patch immediately afterwards | 58 ms | 127 ms |
| Reopen by number | 4,966 ms | 4.5 ms |
| Reopen through first text patch | 5,022 ms (4,876–5,046) | 8.2 ms (7.8–9.2) |
| Read the pinned comparison | 4.3 ms | 3.9 ms |
| Read Home | 3,669 ms (3,198–5,933) | 14.9 ms (14.8–16.3) |
| List sources while idle | 2.9 ms | 2.8 ms |
| List sources 25 ms after starting Home | 3,174 ms (3.6–3,637) | 3.8 ms (3.6–3.9) |

Each repeated row gives the median of three. Home on 0012 had already finished by the time the second request started. A separate deterministic test holds the scan open and verifies that other reads can finish.

For the matched run, use debug services at `ea9d7879c` and `7c8c6f092` on the same Apple M5 Pro running macOS 27. Give each a fresh private home and an isolated copy of the same 30-plan checkout. Pair over pinned loopback HTTPS, enable Stuff and immediately open [#696](https://github.com/kyleve/Stuff/pull/696). Both returned five files at base `1e6772f6b60b2cf58e79b8e5b5800e580376dc80` and head `ea9d7879ca7acb5104795fb380a7bf85dcc908aa`. Fetch the first file with three lines of context. Repeat the pair of reads three times. Then read the pin, idle sources and overlapping Home and sources three times each. Each request includes a new TLS connection and full transfer. Use the original POST calls on 0011 and ordinary GETs with gzip on 0012. The pin probe uses POST on both. These measurements exclude app rendering and Tailscale.

The summary and patch together transferred 27,109 body bytes on 0011 and 8,833 on 0012. A matching version check and a matching comparison each returned 304 with zero body bytes. Counting `gh` launches during each repeated open showed eight on 0011 and zero on 0012. Background work can overlap the measurement. A blocked-transfer test separately checks sharing. Cold timings vary with GitHub, machine load and which work discovery has started. An earlier candidate took 9.33 seconds on first open. A fresh miss can still be slow.

### First visit results

Open #709, then jump straight to #696. The median wait for the first change fell from **1.22 s to 140 ms**. Both versions already had the commits. The old service fetched #696 again in all three trials. The new one skipped that transfer every time. In all three new trials, the first file arrived while #710 was downloading.

![First visits through the first text patch. Existing history and background preparation both help. An empty review store still takes seconds.](illustrations/first-visit.svg)

| Starting point for #696 | Before | After |
| --- | ---: | ---: |
| Just opened #709 | 1.22 s (1.16 s–1.40 s) | 140 ms (137 ms–217 ms) |
| Discovery finished preparing #696 | 56.5 ms (56.1 ms–57.2 ms) | 9.9 ms (9.8 ms–10.1 ms) |
| Empty store, open #696 directly | 5.96 s (5.77 s–7.62 s) | 5.97 s (5.19 s–7.79 s) |

Preparation costs time before you click. From requesting the PR list until #696 was ready, the median changed from 11.81 s to 7.64 s. Discovery reached the same 13 comparisons with one Git fetch instead of thirteen.

The first patch request after preparation went from 50.7 ms to 4.0 ms. A reader arriving sooner can load the file independently. If both finish, the cache keeps one copy. Failed patches and patches above the size limit stay out of the cache.

An empty store still needs history and a current GitHub listing. With the change, #696 was the first transfer in all three direct trials. The previous service sometimes started #710 first. A later PR could fetch additional commits. Each new run left one large pack of about 76 MB and a much smaller one. These few runs cannot isolate a change in download speed from network variation. Two unrelated downloads can overlap if discovery is already running.

**How we measured.** Compare debug services at `c42262816` and `671af04d5` with #710 at the top of the stack. Use the machine, pinned loopback requests, five files and exact commits [above](#what-the-mini-measured). Start each trial with a fresh private home and enable Stuff. Either open #709 first, request the list and wait for discovery to finish #696, or open #696 immediately. Time the open of #696 through receipt of its first text patch with three lines of context. Report the median and range of three successful trials per case. Temporary timing probes counted fetch starts and background completions. We sampled readiness every 50 ms. We repeated two trials after correcting the harness. One raced service startup and one asked for repositories instead of the PR list. These measurements exclude the installed apps.

**Implementation and checks.** [Revision fifteen](https://github.com/kyleve/Stuff/pull/710) governs [Git reuse](https://github.com/kyleve/Stuff/pull/711) and [scheduling and patch preparation](https://github.com/kyleve/Stuff/pull/712). Independent review caught an interrupted initialization case. A regression test now starts with only Git’s HEAD file. The full affected run at `671af04d5` used `mise exec -- ./test --base codex/mr-review-cold-plan`. Architecture, 11 API, 68 document and 130 service tests passed along with the paired process and transport checks. No app bundle was selected.

The app’s Home publication protocol is unchanged. The mini still checks the selected comparison and access after waiting. Separate temporary Git references isolate concurrent fetches. [Git tests](https://github.com/kyleve/Stuff/blob/671af04d523e9efbdbc8d7b9e5bb11dc2e07f317/MrReview/Tools/Tests/MrReviewServiceCoreTests/PullGitTests.swift) overlap real ref updates and cancel one capture. [Preparation tests](https://github.com/kyleve/Stuff/blob/671af04d523e9efbdbc8d7b9e5bb11dc2e07f317/MrReview/Tools/Tests/MrReviewServiceCoreTests/PullPreparationTests.swift) hold a transfer open, read another PR, retire access during work and restore the first patch after restart. These tests exercise the actual suspension points. No new protocol model was needed.

### Verification and next trial

- `mise exec -- ./test --base codex/mr-review-upgrade-guidance` passed at `4b97c48ad`. It ran 11 API, 68 document and 122 service tests, the paired HTTPS, WebSocket and process checks, 132 simulator tests and four snapshot tests. The last change at `13f514e5f` lets a saved comparison retry verification in place. All 94 tests passed again with `./test MrReviewUITests`. Built the unsigned Debug Mac Catalyst app after regenerating the workspace. No build was installed.
- The [Home publication model](../../Apple/Apps/MrReview/Tools/Specifications/InboxPublication/README.md) exhausted 926 and 4,427 distinct states with two and three reads. Removing the final identity check exposed a retired page. The reachability run exercised rejection after replacement and retry. This covers publication after the app observes invalidation. Separate tests cover persisted ordering across relaunch and the mini rejecting old work after source retirement.
- Independent review found several timing bugs. The tests now cover cancellation before a request starts, delayed alert verification, stale stack results, retry after patch failure, recovery after a missed hint, direct discussion changes, and overlapping pinned and latest reads. The simulator snapshots use synthetic content. They cover the [interrupted Home message](https://github.com/kyleve/Stuff/pull/708#discussion_r4865029630) and a [partial comparison](https://github.com/kyleve/Stuff/pull/708#discussion_r4865029901).

**Next trial.** Schedule a coordinated upgrade before measuring the installed laptop and phone against the targets above. Keep 0011 running until then. The [plan review](https://linear.app/kve/issue/STU-368) and [PR review](https://linear.app/kve/issue/STU-369) work remain open. The measured 0012 candidate rejects the 0011 private home. Follow [06](06-api.md#upgrade-guidance) for the next release. Preserve the original home and unsent work, pair once and repeat the timings on the actual release. Never edit the installation stamp. Try a deep jump while rules are arriving, two windows, reconnect after expiry, a real push, offline drafts and a cold unprepared PR. Record tap-to-readable and time-to-current separately, including memory, energy and storage observations. Resolve review feedback before acceptance.
