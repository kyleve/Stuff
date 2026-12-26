# Daylight

Set up a spare iPhone 17 Pro Max in San Francisco, point it at the view and come back to a sunrise and a sunset. Each gives you a sequence of editable Apple ProRAW photos and a short movie made on the phone. **The first milestone is a full day on the mount with the network off.**

In the finished setup, choose **Camera** on the mounted phone and **Viewer** on your everyday iPhone. Open Viewer to check the last capture, play a movie, inspect the stills and choose what to share. A small Mac service holds the originals and can finish an approved Mastodon post even after you close Viewer.

![Proposed system. Both Daylight roles connect to a private Mac service. Only approved exports go to Mastodon. Instagram is a separate manual export.](illustrations/roles.svg)

## Execution order

| Order | Deliverable | What you can verify |
| --- | --- | --- |
| 01 | [Capture and play both events](01-capture.md) | Open the DNGs in an editor and play both movies with no Mac. |
| 02 | [Archive on the Mac](02-archive.md) | Disconnect mid-transfer, reconnect and find every original exactly once. |
| 03 | [Use Viewer and live controls](03-viewer.md) | Review from a second phone. Change a future window only when Camera acknowledges it. |
| 04 | [Keep daytime JPEGs](04-daytime.md) | Browse the light between events without a public feed. |
| 05 | [Approve or export](05-sharing.md) | Approve specific Mastodon posts or save media and copy a caption for Instagram. |

## Planning horizon

[01](01-capture.md) is the first executable plan. The owner wants a real full day first. It measures sustained capture, maximum available RAW resolution, framing, heat, movie pacing and bytes per event. Those observations determine storage and transfer choices. Expand [02](02-archive.md#evidence-for-refinement) next. Later outlines keep their own refinement triggers. Sharing needs Viewer and can proceed even if daytime capture is off.

## Review focus

- [The mounted trial](01-capture.md#the-mounted-trial) Can a missed exposure, smaller image or unplayable movie hide behind a successful simulator run?
- [When to delete](02-archive.md#what-a-receipt-means) Would losing an acknowledgment or receiving a different file’s acknowledgment ever destroy the only copy?
- [Pause while disconnecting](03-viewer.md#what-happens-when-pause-crosses-a-disconnect) Can the owner distinguish an offline camera from one that applied a change but lost the reply?
- [The approval boundary](05-sharing.md#the-approval-boundary) What prevents a later edit or account change from altering an approved post?

## Shared decisions

These are the owner’s choices from 2026-12-26. [Questions and resolutions](#questions-and-resolutions) records their effect on each delivery. Technical proposals and remaining measurements follow separately.

### Camera and movie

Build a fresh personal app named **Daylight**. Keep Camera powered, unlocked and in the foreground. Frame a landscape shot on the main 1× camera. Set focus and brightness compensation before arming. Let exposure adapt as the scene changes.

Start 30 minutes before each solar event and finish 30 minutes after it. Including the center and both endpoints gives **61 shots per event**, one a minute. Request the highest available Apple ProRAW resolution, aiming for 48 MP. Preserve each DNG for editing and use a processed rendition from that exposure for playback and sharing.

![Illustrative comparison for 61 photos. Holding each for five frames makes a 10.17-second movie instead of 2.03 seconds. Monthly ProRAW alone is about 91.5 GB at 12 MP or 274.5 GB at 48 MP.](illustrations/one-minute.svg)

Five video frames per photo at 30 fps gives roughly ten seconds. The motion will step six times per second. This choice keeps the one-minute cadence and avoids synthetic frames.

[Apple’s approximate file sizes](https://support.apple.com/en-us/119916) give 122 × 75 MB ≈ **9.15 GB per day** at 48 MP, or 3.05 GB at 12 MP. At the higher estimate a week offline needs about 64 GB and a year on the Mac about 3.34 TB **before** previews, rendered stills, daytime images, movies and spare space. Measure actual storage in 01 before choosing a disk or advertising outage capacity.

### Two device roles

The initial phone-hosted webpage is superseded. Install the same iOS app on both devices. Persist one role per setup. A native Viewer talks to the Mac’s small HTTP API over private HTTPS. Viewer displays the review inbox and camera health when opened. The owner chose this over a separate browser interface and notifications.

### Archive and access

The Mac archives full-resolution files over Tailscale. Camera keeps originals until transfer is verified, then removes them promptly and keeps only recent small previews. If the Mac is unavailable, capture continues while storage permits. Edit from the Mac archive using sidecars or working copies to preserve the verified originals. Plan space and an independent backup before relying on it as the only copy.

### Live controls

Viewer can pause or resume a reachable Camera. Adjust sunrise and sunset separately, including enabled state, time before, time after and interval. Change the daytime cadence independently. Apply schedule edits to future windows. The owner rejected deferred commands. Report a failed connection and allow retry. If the reply vanishes in flight, reconcile first.

### Daytime and sharing

Save JPEGs every 30 minutes between the two windows. Keep them private and separate from the event inbox.

Select one or more camera-rendered stills or the movie, edit the caption, choose accounts and see separate posts when necessary. Only Mastodon gets automatic delivery after explicit approval. The owner narrowed the original Instagram request to a media export and copyable caption. Design the integration so a second provider can be considered without reworking capture or approval.

## User stories

| ID | As the owner I want to… |
| --- | --- |
| US-01 | Set the shot once and trust the camera to follow San Francisco daylight. |
| US-02 | Edit real originals and watch each event without a desktop render. |
| US-03 | Leave the mount alone during outages and find the photos on my Mac later. |
| US-04 | Check and control the camera from my everyday iPhone. |
| US-05 | Look back through daytime light without publishing it. |
| US-06 | Decide exactly which pictures, words and accounts to share. |

## Requirements

| ID | Observable result | Story | Plan |
| --- | --- | --- | --- |
| R-01 | Private install, explicit per-device setup, separate Camera and Viewer capabilities. | US-01, US-04 | [01](01-capture.md), [03](03-viewer.md) |
| R-02 | Landscape preview, test shot, focus, exposure compensation and an honest armed or interrupted state. | US-01 | [01](01-capture.md) |
| R-03 | Offline local solar schedule, minute cadence, highest available ProRAW. Count unavailable frames without catch-up bursts. | US-01, US-02 | [01](01-capture.md) |
| R-04 | Recover intact originals after interruption and play a separate roughly ten-second movie per complete default event. Show gaps. | US-02 | [01](01-capture.md), [02](02-archive.md) |
| R-05 | Retry private Mac archival safely. Remove only the verified matching originals promptly. Bound preview storage. | US-03 | [02](02-archive.md) |
| R-06 | Authenticated, role-limited tailnet API. Camera and Viewer can disconnect independently. | US-03, US-04 | [02](02-archive.md), [03](03-viewer.md) |
| R-07 | Native review inbox, archive, dated health and transfer status on opening Viewer. | US-04 | [03](03-viewer.md) |
| R-08 | Live pause, resume and future-window controls, including daytime interval. Reject offline changes. | US-04 | [03](03-viewer.md), [04](04-daytime.md) |
| R-09 | Capture, archive and browse half-hourly daytime JPEGs separately. | US-05 | [04](04-daytime.md) |
| R-10 | Select media, caption and destinations. Approve the exact proposed posts before any social upload. | US-06 | [05](05-sharing.md) |
| R-11 | Sign into Mastodon, send approved posts automatically and recover each result independently. Isolate provider rules. | US-06 | [05](05-sharing.md) |
| R-12 | Export the rendered media and copy a caption for manual Instagram posting. | US-06 | [05](05-sharing.md) |

## Scope limits

| ID | Boundary | Why |
| --- | --- | --- |
| X-01 | No App Store release, previous Daylight migration or dependency on an unmerged app. | Personal installation, fresh start. |
| X-02 | No background camera promises, phone server, separate browser UI, push alerts or queued control changes. | Foreground limitation and owner’s revised workflow. |
| X-03 | Never report JPEG-only as RAW, remove an unverified original, or make the archive public. | Protect irreplaceable captures. |
| X-04 | No public webcam or daytime publishing. | [STU-414](https://linear.app/kve/issue/STU-414/explore-publishing-approved-daylight-stills-to-a-webcam-site) is exploratory. |
| X-05 | No unattended selection, automatic Instagram, other live provider, public staging or in-app RAW editor. | Owner approves every automatic submission. [STU-415](https://linear.app/kve/issue/STU-415/assess-a-second-automated-publishing-provider-for-daylight) records the possible later provider. |

## Planning checkpoint

- 2026-12-26 · [`3e223343a`](https://github.com/kyleve/Stuff/commit/3e223343afbcef56e9cabac7b5902b62820598c4) · initial planning only. [STU-413](https://linear.app/kve/issue/STU-413/build-daylight-for-private-sunrise-and-sunset-capture-and-approved) records the owner’s request and links to this series.
- Published in [PR #831](https://github.com/kyleve/Stuff/pull/831) after [both review passes](#plan-review). The owner’s [product decisions](#questions-and-resolutions) are integrated. Only 01 is ready. [Q-17](#q-17), [Q-18](#q-18) and [Q-19](#q-19) belong to outlines 02–05.
- Await a separate implementation request. Then check the [planning PR](#review-and-delivery) for feedback and start at [01’s resume point](01-capture.md#resume-point).

## Discovery and evidence

### What exists in Stuff

At `3e223343a`, [the app project](../../Apps/Project.swift), [package](../../Package.swift) and [workspace](../../Workspace.swift) have no Daylight target or shared camera pipeline. [PR #312](https://github.com/kyleve/Stuff/pull/312) closed unmerged. Its [five-minute schedule](https://github.com/kyleve/Stuff/blob/71ad15b23b39b81103be9ddd39574cdb9247057f/Daylight/DaylightCore/Sources/CaptureSettings.swift#L28-L32) and [automatic highlight selection](https://github.com/kyleve/Stuff/blob/71ad15b23b39b81103be9ddd39574cdb9247057f/Daylight/DaylightCore/Sources/CaptureEngine.swift#L150-L161) conflict with this request.

An independent architecture review traced two changes. A daytime capture should add a time rule and an output choice without duplicating camera ownership. A new social service should consume already approved exports without ever finding RAW file paths. Keep one scheduler and one camera, and put provider differences behind the Mac’s approval boundary. There is no existing published format or second user of this code that warrants migrating the old branch or building a shared framework first.

Use the existing target and test graph. Reuse [physical-device selection](../../Tools/Environments/device_selection.rb) while keeping Daylight’s product identity separate from [Where’s audiences](../../Apple/Apps/Where/install). Register literal paths with actual test consumers or [test selection](../../Tools/Testing/test_selection.py) can widen to every bundle. [JournalKit](../../Apple/Shared/JournalKit/README.md#durability-model) rotates older records, so an event catalog and permanent delivery receipts need their own durable storage.

### Operating limits

The current checkout pins [Xcode 27.2](../../.xcode-version) and [Tuist 4.200.5](../../.mise.toml). The [project](../../Tuist/ProjectDescriptionHelpers/ProjectSettings.swift) and package target iOS 27.1 or later. Check the phone’s OS, pair it with the Mac, enable [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) and verify development signing. Launch online before the offline trial because [certificate verification](https://developer.apple.com/help/account/provisioning-profiles/provisioning-profile-updates) may require first-launch connectivity. Check provisioning expiry before unattended use.

[Background camera interruptions](https://developer.apple.com/documentation/avfoundation/avcapturesession/interruptionreason/videodevicenotavailableinbackground) and [idle timer behavior](https://developer.apple.com/documentation/uikit/uiapplication/isidletimerdisabled) make a dedicated, foreground phone essential. Manual reopening is necessary after a restart. Keep the mount out of heat buildup and confirm thermal behavior on a real run. Do not infer a functioning camera from Mac availability.

[Apple’s RAW capture guide](https://developer.apple.com/documentation/avfoundation/capturing-photos-in-raw-and-apple-proraw-formats) and the iOS 27.2 SDK’s `AVCapturePhotoOutput.h` distinguish ProRAW support from a particular request’s delivered dimensions. The local headers confirm that processing callbacks can arrive in either order and that a 24 MP request at 5712 × 4284 depends on deferred delivery. Use directly delivered ProRAW files in the trial. [PixelBufferReceiver](https://developer.apple.com/documentation/avfoundation/avassetwriterinput/pixelbufferreceiver) supports time-stamped movie input. The actual phone must demonstrate maximum resolution, sustained capture and playback quality.

[Disk capacity](https://developer.apple.com/documentation/foundation/urlresourcekey/volumeavailablecapacityforimportantusagekey) has [specific privacy reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype). Use `85F4.1` for display on Camera and `E174.1` when deciding whether to attempt a write. A tailnet connection may cross the internet. Keep those readings and derived estimates on Camera. Viewer can show Daylight’s own queued media bytes and archived counts.

[Device backups](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup) may include untransferred originals even without Photos access. Explain the potential size and privacy implications. Preserve backup eligibility for irreplaceable originals and exclude regenerable caches. A backup is never an archive receipt.

### San Francisco reference days

Use fixed public city-center coordinates 37.7749° N, 122.4194° W. The plan uses the [U.S. Naval Observatory definition](https://aa.usno.navy.mil/faq/RST_defs) of sunrise and sunset. The center crosses 50 arcminutes below an ideal horizon. Hills, fog and the view from a window can shift visible light. Adjustable windows accommodate that difference.

These [USNO one-day results](https://aa.usno.navy.mil/data/api) were retrieved on 2026-12-26 using standard offset −8 with US daylight saving enabled. Use the event’s local time designation, especially on clock-change days. Each date links to the exact inputs. Differences are the planning calculation minus the published minute in seconds, rounded.

| Date | Local zone | Sunrise | Sunset | Difference, rise / set |
| --- | --- | --- | --- | --- |
| [2026-03-08](https://aa.usno.navy.mil/api/rstt/oneday?date=2026-03-08&coords=37.7749,-122.4194&tz=-8&dst=true) | PDT | 07:31 | 19:10 | −8 s / +24 s |
| [2026-06-21](https://aa.usno.navy.mil/api/rstt/oneday?date=2026-06-21&coords=37.7749,-122.4194&tz=-8&dst=true) | PDT | 05:48 | 20:35 | +5 s / +2 s |
| [2026-11-01](https://aa.usno.navy.mil/api/rstt/oneday?date=2026-11-01&coords=37.7749,-122.4194&tz=-8&dst=true) | PST | 06:35 | 17:11 | +13 s / −14 s |
| [2026-12-21](https://aa.usno.navy.mil/api/rstt/oneday?date=2026-12-21&coords=37.7749,-122.4194&tz=-8&dst=true) | PST | 07:21 | 16:54 | +27 s / +20 s |

For a numerical cross-check, approximate UT1 and terrestrial time by UTC, evaluate the published [solar coordinates](https://aa.usno.navy.mil/faq/sun_approx), [sidereal time](https://aa.usno.navy.mil/faq/GAST) and [altitude](https://aa.usno.navy.mil/faq/alt_az), and bisect each crossing to subsecond precision. All eight rounded to the reference minute. This supports an offline calculation. Test the eventual Swift implementation against the published times independently.

### A Mac service that coexists with Mr Review

[Mr Review’s Mac guide at `ea28baa6a`](https://github.com/kyleve/Stuff/blob/ea28baa6a4766543058999c40d0eb2d6e7082703/Apple/Apps/MrReview/Tools/Tailscale.md) reserves its HTTPS origin on port 443 and documents a private socket and pairing. That is precedent on [open PR #742](https://github.com/kyleve/Stuff/pull/742), outside this checkout.

Propose a distinct [Serve HTTPS port](https://tailscale.com/docs/reference/tailscale-cli/serve), a dedicated protected local endpoint and independent, revocable device credentials with different privileges. Restrict the [tailnet rules](https://tailscale.com/docs/features/tailscale-serve), check existing routes, and verify both an allowed and a denied client. Avoid LAN exposure and Funnel. Never reset another route. [02](02-archive.md) must verify the installed client and actual connection before relying on this proposal.

### Sharing services

[Mastodon OAuth](https://docs.joinmastodon.org/spec/oauth/) supports authorization-code sign-in and, on 4.3+, PKCE. Check the selected [instance’s capabilities](https://docs.joinmastodon.org/entities/Instance/). [Uploading attachments](https://docs.joinmastodon.org/methods/media/) can be asynchronous. [Status creation](https://docs.joinmastodon.org/methods/statuses/) retains idempotency keys for up to one hour. Never assume durable duplicate protection from that window.

[Instagram Login](https://developers.facebook.com/documentation/instagram-platform/instagram-api-with-instagram-login) targets professional accounts and [publishing stills](https://developers.facebook.com/documentation/instagram-platform/content-publishing) requires externally fetchable JPEGs. Manual export keeps the service private. A potential future provider must be evaluated on its own requirements.

### Ordering checks

The [archive handoff model](ArchiveHandoff/README.md) compares two failing designs with the proposed receipt rule. The checked design preserved copies at the tested bounds. It assumes a recoverable Mac commit. A real crash test must establish that assumption.

No existing [Where specification](../../Specifications/Where) covers Daylight. The local camera has one admission point and one outstanding request. Use deterministic interruption tests for [01](01-capture.md). Before refining live controls and sharing, reassess command loss, stale approvals and retry ambiguity against the [protocol skill](../../.agents/skills/tla-verify-protocol/SKILL.md). Keep unsettled ordering decisions in [Q-18](#q-18) and [Q-19](#q-19).

## Questions and resolutions

The owner answered Q-01 through Q-16 directly on 2026-12-26. All sixteen are **closed** after integration and [review](#plan-review) on the same date. The remaining three are **deferred** to later outlines. None blocks the local trial.

| ID | Decision resolved | Integration and affected work |
| --- | --- | --- |
| Q-01 | Can the phone remain awake? | [Foreground, connected to power](#camera-and-movie) · R-02 |
| Q-02 | What should work first? | [One full local day](#planning-horizon) · [01](01-capture.md) |
| Q-03 | What carries over from the old PR? | [Name only](#what-exists-in-stuff) · X-01 |
| Q-04 | Which cadence, format and movie pace? | [One-minute maximum-resolution ProRAW and ten seconds](#camera-and-movie) · R-03, R-04 |
| Q-05 | Where are editing originals kept? | [Mac over Tailscale](#archive-and-access) · R-05 |
| Q-06 | What does approval select? | [Stills or movie, caption, accounts, separate posts](05-sharing.md#what-the-owner-approves) · R-10 |
| Q-07 | Where do I review? | [The Mac serves the archive. Review in Viewer on the everyday iPhone.](#two-device-roles) · R-06 |
| Q-08 | Which controls belong on the mount? | [Landscape, main 1×, focus and compensation](01-capture.md#one-day-on-the-mount) · R-02 |
| Q-09 | Which daytime schedule? | [Private half-hourly JPEGs](04-daytime.md) · R-09, X-04 |
| Q-10 | How long should the phone keep originals? | [Prompt removal after verification](02-archive.md#what-a-receipt-means) · R-05 |
| Q-11 | What does Viewer expose? | [Native inbox, archive, health and controls](03-viewer.md#a-return-visit) · R-01, R-07 |
| Q-12 | Can changes wait for reconnection? | [Reject offline changes](#live-controls) · R-08 |
| Q-13 | Which social accounts are automated? | [Mastodon only, allow future providers](05-sharing.md#where-provider-differences-belong) · R-11, X-05 |
| Q-14 | Which settings can change? | [Per-event controls and daytime interval](03-viewer.md#which-windows-change) · R-08 |
| Q-15 | How should Instagram work? | [Manual file and caption export](05-sharing.md#what-the-owner-approves) · R-12 |
| Q-16 | When should the owner be alerted? | [Inbox and status on open](#two-device-roles) · R-07, X-02 |

### Q-17

**Deferred · R-05 and R-06.** What storage commit and private route can the actual Mac support? On 2026-12-26 the [model](ArchiveHandoff/README.md) isolated the required receipt order. Disk, capacity and Tailscale behavior remain untested. After the mounted run, [02](02-archive.md#evidence-for-refinement) needs a target volume, its commit guarantees and a compatible private route. Verify actual transfers and restarts once the service exists.

### Q-18

**Deferred · R-07 through R-09.** How will a live session reject late commands and define valid schedule edits? The 2026-12-26 answers settle live-only behavior. After 02, [03](03-viewer.md#evidence-for-refinement) must check disconnects against the real connection, replay held messages after reconnect, and verify only current requests can change Camera. Set interval limits from measured throughput. [04](04-daytime.md#evidence-for-refinement) needs those rules for its boundary cases.

### Q-19

**Deferred · R-10 through R-12.** Which Mastodon login, media and recovery paths work on the owner’s server? Only documentation has been checked as of 2026-12-26. After 03, [05](05-sharing.md#evidence-for-refinement) must verify account discovery, redirects, exact preview binding, limits and lost replies with representative media and controlled tests. A live submission requires separate owner approval.

## Plan review

2026-12-26 · Source `3e223343a`. Review of all pages, with executable detail in 01.

A fresh reader initially inferred continuous shooting, indefinite offline capacity, a live feed and blanket approval. The summaries now name two windows, finite space, archived pictures and approval per post. Added concrete disabled-sunrise, Pause and lost-reply examples. The reader rechecked the revised pages and could follow each alone. The trial now names the exact iPhone and the register distinguishes the Mac service from the Viewer interface. Setup now also flags the backup implications before Start.

Separate technical and state reviewers traced 01 through interrupted and delayed writes, recovery across dates, corrected movies and maximum-resolution qualification. They checked all later outlines for ordering and scope. The revised plan waits for admitted writes, compares ProRAW configurations, keeps disk readings local and separates archive keys from content checks. It also addresses delayed Pause and disconnection during publication. Both reviewers rechecked the changes and found no remaining blocker for 01. The daytime check for unintended posts applies only when 05 is present.

Checked local links, anchors, requirement mappings, dependencies and the [handoff model](ArchiveHandoff/README.md). Inspected both illustrations at 360 and 1024 pixels wide and checked the 61 marks and bar proportions against their inputs. Compared four [reference days](#san-francisco-reference-days) with an offline calculation. These checks concern the proposal. Hardware, service and account tests await implementation.

## Review and delivery

[Planning PR #831](https://github.com/kyleve/Stuff/pull/831) introduces **Daylight on a dedicated iPhone** · `f92cb4d6-3a15-4d78-b813-17a9553aa5e0` · phases 01–05. Keep implementation in the same PR while open. Link back to it after merge and record the revision used for each delivery.

At [`94749264c`](https://github.com/kyleve/Stuff/commit/94749264c14d773d93599c18a07c3fca7f5157de) the [reproducible handoff check](ArchiveHandoff/README.md#repeat-the-check) reproduced both failures, all three successful bounded searches and the recovery witness. `./sync-agents --check` and `git diff --check origin/main...HEAD` passed. `./test --dry-run --base origin/main --head HEAD` classified all 16 files as documentation and selected no iOS bundles. No native tests ran.

## Outcome

The first implementation milestone is the [offline mounted trial](01-capture.md#the-mounted-trial). No app, server, installation, account login or public post was part of this planning work.
