# 04f — Open reviews without waiting for a refresh

- **Status** executing
- **Depends on** the implemented [reader](04a-pr-reader.md) through [Home](04e-inbox.md). Their installed trials stay open.
- **Next** [Try the phone](05a-phone.md). [Phase 06](06-api.md) still owns pairing preservation.
- **Decision** December 9, 2026. The owner reported that clicks work but content takes seconds to arrive. They requested this phase and its implementation. It delivers [R-39](README.md#requirements).

## Review focus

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

Implementation is authorized. Record each delivered slice, the before and after results and remaining device trials here. Keep acceptance open until both device evidence and owner review are available. Coordinate any installed upgrade separately. The 0011 pairing reset behavior remains in force.
