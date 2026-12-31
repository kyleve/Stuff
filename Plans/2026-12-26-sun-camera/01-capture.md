# 01 — Bring home a sunrise and a sunset

- **Status** ready
- **Depends on** None
- **Shared context** [Daylight](README.md) · [Camera choices](README.md#camera-and-movie) · [Operating limits](README.md#operating-limits)

## Summary

Leave the mounted iPhone 17 Pro Max awake for one day to test two hour-long windows, one around sunrise and one around sunset.

1. **Frame once and leave the phone running.** Use the rear main lens at 1× in landscape. Set focus and brightness compensation in preview. Exposure keeps adapting as the light changes.
2. **Take a ProRAW photo every minute from 30 minutes before to 30 minutes after each event.** That’s 61 photos including both endpoints. Aim for 48 MP, report the delivered resolution and show gaps. Daytime shots come later.
3. **Play a ten-second timelapse after each window.** The powered, unlocked phone makes each movie and keeps its originals locally. Daylight stays in the foreground. [Compare playback and storage](README.md#camera-and-movie).

## One day on the mount

For the [December example](README.md#san-francisco-reference-days), the first shutter is due at 06:51, sunrise at 07:21 and the last shutter at 07:51. The phone shows how many frames reached disk. Once it can account for every planned shot, it makes the movie. Tap the result to play, inspect a still or export its untouched DNG to an editor. The next window starts at 16:24.

First launch offers **Set up as Camera**. Grant Camera permission, check the landscape framing, focus on a distant detail and adjust exposure compensation. A test shot confirms the delivered dimensions and size. It stays separate from scheduled captures. Before **Start**, show the next two windows and available space. Explain that [device backups](README.md#operating-limits) may include unsent originals even without Photos access. A full 48 MP day could add about 9 GB. A new install never arms itself.

While armed, replace the live view with a dark status screen and prevent idle sleep. Show the next due time, last successful capture, event count, remaining space and any reason capture is paused. **Stop** cancels future shutters and restores the idle policy. Record the armed choice separately from the current ability to capture. If the screen locks or Daylight leaves the foreground, capture can stop. Reopen the app manually after a reboot or termination. On return, recheck the saved setup and permissions. Resume an armed run at the next eligible slot. A stopped camera stays stopped.

This milestone is usable without the Mac. The Camera setup survives the [arrival of Viewer](03-viewer.md). Until Viewer can pair, offer only Camera setup. Do not expose a nonfunctional mode.

## Review focus

- [What counts as saved](#what-counts-as-saved) Can a crash after the shutter leave the only DNG hidden, or mark a JPEG as success?
- [The mounted trial](#the-mounted-trial) Would an image with the wrong orientation, a missing last shot or an unreadable DNG pass?

## Steps

Work from the checkout root. Keep each verified step in its own commit. The paths below are proposed additions unless linked to existing files.

### 1. Install a private Camera build

Use `Apple/Apps/Daylight/` for the app family. Add a thin `App/` host named `Daylight` to [Apps/Project.swift](../../Apps/Project.swift) with a shared device scheme, iPhone destination, portrait and both landscape orientations, Camera usage text and a distinct development identifier `com.stuff.daylight.development`. An old `com.stuff.daylight` install must remain untouched. Use landscape for Camera framing and retain portrait for the future Viewer. Follow RegionViewer for an icon-free first build.

- Put the camera, schedule, local recording and movie code in `DaylightCore` and the observable screen models, views and preview bridge in `DaylightUI`. Declare both libraries in [Package.swift](../../Package.swift) as their first behavior lands. The host creates one running session and injects its services. Supply clocks, a shutter and file destinations at composition. Verify real camera and encoder behavior separately from injected failures.
- Add `DaylightTests` in the app project to check the actual bundle, permissions text, attribution and initial disarmed state without touching hardware. [Tests/Project.swift](../../Tests/Project.swift) hosts `DaylightCoreTests`, `DaylightUITests` and `DaylightUISnapshotTests` on StuffTestHost. Use literal `//Apple/Apps/Daylight/…` roots and direct dependencies. Register ordinary tests in [TestSuites.swift](../../Tuist/ProjectDescriptionHelpers/TestSuites.swift), the app under `hostsAndApps` and the image suite under `snapshotTests` in [Workspace.swift](../../Workspace.swift). Keep app-only tests out of the grouped library bundle.
- Add the [family and module docs](../../.agents/references/repository-docs.md), source, test and resource trees with their owners. Register the app’s `attribution-sources.json` in [attribution](../../attribution), generate and bundle the report. Declare local disk-space display and write checks in the privacy manifest for their [specific reasons](README.md#operating-limits). No Photos, microphone or location permission is needed.
- Add `./Apple/Apps/Daylight/install` with `--device`, `--dry-run` and `--no-launch`. Reuse [exact physical-device selection](../../Tools/Environments/device_selection.rb). Keep scheme, product, identifier and install directory specific to Daylight. [Where’s installer](../../Apple/Apps/Where/install) selects Where audiences. Never redirect it to Daylight. Follow the [command contract](../../Tools/AGENTS.md) and add command tests in `Apple/Apps/Daylight/Tools/Tests/Commands/`. Use local development signing, without adding a distribution job.

Start with `App/Sources/DaylightApp.swift` and a working setup screen. Keep target registration and the first behavior and tests in the same step. Run [build, command and phone checks](#acceptance-and-verification) for each new target as it lands. Follow [building-ui](../../.agents/skills/building-ui/SKILL.md) for subsequent screens, including localized copy, accessible labels, production-shaped previews and focused image checks. Keep the live preview replaceable only at the camera boundary. Use [classified logging](../../Apple/Shared/Periscope/AGENTS.md) for outcomes, excluding content, private paths and credentials.

### 2. Qualify the camera before waiting for dawn

The phone’s advertised sensor resolution is an upper bound. A different camera, active format or capture configuration can change what the app receives. Use the same photo pipeline for preview qualification and scheduled shots.

A 12 MP result on the default format alone tells us little about the best available result. Use the physical rear wide-angle camera at 1× with flash and lens switching off. Compare [photo dimensions by format](https://developer.apple.com/documentation/avfoundation/avcapturedevice/format/supportedmaxphotodimensions). With input and photo output connected, check and enable Apple ProRAW. Try the largest compatible configuration first. Set the maximum on both output and request. Disable deferred delivery. The app needs the actual file in its own storage.

Ask for ProRAW and a compatible JPEG from one exposure. If pairing fails or delivers a smaller DNG, compare a ProRAW-only test at the same settings during setup. Keep the highest proven ProRAW size. When necessary, render the JPEG from that DNG on the phone. A scheduled shot never takes a second exposure for a companion. If no ProRAW configuration works, explain why setup cannot finish.

Save the chosen values. Revalidate them on each session start. Every shutter needs [fresh photo settings](https://developer.apple.com/documentation/avfoundation/avcapturephotooutput/capturephoto(with:delegate:)) and a supported format passing `isAppleProRAWPixelFormat`. A DNG extension alone could mean Bayer RAW. Check the full image dimensions and support unchanged file export without Photos access.

Map the tap through the displayed preview’s rotation and crop, allow focus to settle, then lock. Save the focus selection and bias. Restore the locked setting when supported or reacquire at the chosen point with a visible warning if it fails. Use continuous automatic exposure with the selected bias. Test both landscape rotations through preview, DNG and companion. Repeat with the completed movie in step 4. Preserve the full camera field in the movie.

Keep camera session configuration and shutter operations on one serial executor away from the main actor. Open early enough to stabilize before the first due time, using a measured warm-up margin. Release the camera outside preview and capture windows. Keep monitoring system pressure and interruptions. Avoid simultaneous requests. A concurrent test shot must yield to a scheduled run.

Implement the [local save and recovery rules](#what-counts-as-saved) for test shots here. A manual shot has its own identity outside any scheduled window.

**Device check.** Verify two consecutive shots at the chosen settings. Record the OS, formats compared, requested and delivered dimensions, file sizes, startup and write times, focus and orientation. Open an exported DNG as RAW in an editor. A lower genuine ProRAW maximum can qualify when the comparison explains it. Resolve unexplained shortfalls, missing files or unreadable images before the full trial.

### 3. Run by the San Francisco clock

Compute the [two local events](README.md#san-francisco-reference-days) offline. Use a Gregorian calendar in `America/Los_Angeles`, a documented city reference point and a fresh local day interval, even after UTC midnight. Find the ascending and descending crossings of the standard solar altitude within that interval. Round the center once to the nearest minute. Walk whole-minute offsets −30 through +30 from it. Never calculate the next target by adding a minute to the previous completion.

The scheduler emits a frozen event plan with its local date, kind, absolute targets and camera setup. Give the installation, event and each slot stable typed identities. Persist before starting. Recompute unstarted work after significant clock changes and at local midnight. A second visit to a date must find its existing event. Use that saved plan for scheduling, progress and movie order.

One coordinator owns arming, active scene, interruptions and admission to the camera. Recheck intent, run identity, eligibility and the slot immediately before shutter submission, after any wait. Propose submitting from the scheduled instant through 15 seconds later. After that, record a miss and wait for the next absolute target.

On stop or interruption, close admission first. Drain an already submitted request into its own slot. Its callbacks cannot start new work, stop a successor or rearm. If the session fails before completion, mark that attempt uncertain, release the failed session and reconcile files. Start another run only after ownership ends. Late callbacks can preserve bytes for their own attempt, never alter the active run.

### What counts as saved

A JPEG can arrive before the DNG, and the process can end between writing bytes and updating the event. Save each shutter’s resources independently as they arrive. Bind callbacks to the request ID and distinguish the RAW and processed results. The [final callback](https://developer.apple.com/documentation/avfoundation/avcapturephotocapturedelegate/photooutput(_:didfinishcapturefor:error:)) can arrive while the DNG is still saving. Wait for delivery to end or for the failed session to be retired. In either case, settle the attempt only after every admitted write has finished or failed. Record outstanding writes before starting asynchronous work.

Keep target, submission and exposure times separate. Correlate the [photo timestamp](https://developer.apple.com/documentation/avfoundation/avcapturephoto/timestamp) with the session clock and wall time. Report any offset, or mark timing unknown if the clock mapping fails. Callback arrival time measures a different event.

- Use nonpurgeable Application Support for versioned per-event records and immutable files per slot. Record the attempt before submitting the shutter. Stage on the same volume, validate and rename each file, then atomically update its record through the single writer. Merge results by attempt so a stale snapshot cannot erase a recovered file. A file write and a record update are separate operations.
- On restart, inspect unfinished attempts and files. Recover a valid identified DNG even if the companion failed. Regenerate the preview from that original. A companion alone, corrupt data or an uncertain shutter leaves a visible gap. Retain recoverable bytes and never fire again for an attempted slot. Preserve unknown versions and damaged records for recovery.
- Show recorded, missed and failed counts. Report explicit pressure, permission and storage failures. Budget with actual file sizes and space for another write and the movie. On exhaustion suspend new shutters and surface the reason. Never evict an unverified original. Separate disposable thumbnails from working media.

### 4. Make the movie on the phone

On every return to the foreground, reconcile **all unfinished events**, even yesterday’s, whether or not the phone is armed. While stopped, let elapsed slots expire with a reason. Never reopen an attempted slot. If the owner stops at 07:45 and returns tomorrow, yesterday’s partial movie still gets made.

Close the event after the last slot has an outcome and the writer has settled the submitted requests. Freeze the ordered input list for this render. A recovered DNG changes the input revision. Rebuild from the corrected list and save the result as current only if its revision still matches. A late completion cannot replace a newer movie.

For each valid original, use its rendered companion from the same exposure. Derive a missing companion from the DNG. Bound memory by processing one image at a time.

Propose a silent H.264 MP4, 30 fps, full landscape composition with no stretch or unapproved crop. Fit the picture into a 1920 × 1080 canvas. Use AVAssetWriter with a pixel-buffer receiver, honor backpressure and give each retained photo five frame times. A complete default event is 305 frames or 10.17 seconds. No invented intermediate images. Check the decoded last frame and duration before promoting a temporary output.

For two or more usable frames, play the available sequence in order and label gaps with the missing count. With fewer, offer the surviving photo if present and explain why there is no movie. An interrupted render is retryable from its inputs. Give capture priority over rendering. Never discard a DNG when a movie fails.

## Acceptance and verification

Run from the repository root with [the pinned tools](../../.mise.toml) and [Xcode](../../.xcode-version). Commands referencing new targets or the installer run after those additions. Follow [target registration](../../.agents/references/targets.md), [test design](../../.agents/references/test-design.md) and [running-tests](../../.agents/skills/running-tests/SKILL.md).

| Check | How to verify | Passing evidence |
| --- | --- | --- |
| Build and isolate the app | `./ide --no-open`, `mise exec -- tuist inspect dependencies --only implicit`, `./test --explain Apple/Apps/Daylight/App/Sources/DaylightApp.swift`, `python3 -m unittest Tools.Architecture.Tests.test_direct_imports`, `./test --all` | App links, app source reaches DaylightTests, direct imports and the other hosts stay green. |
| Device command | `python3 -m Tools.Testing.tool_tests --group Daylight --group Environments`, `./shellcheck`, `./attribution --check`, `./sync-agents --check` | Missing or ambiguous devices fail. Dry-run and help have no build or install effects. Fakes see only the selected phone and new product. Generated reports and instructions agree. |
| Time and interruptions | `./test DaylightCoreTests` with the four independent dates, injected times, blocked shutter callbacks and temporary storage | Both centers within one minute of each reference. Exactly 61 unique targets per event, correct local date through UTC midnight, no repeats after a clock rollback. A delayed wake, stop, background and rapid restart cannot create catch-up shots. |
| Files and movie | Same suite, forcing both callback orders, failed writes, termination between writes, missing companion, cancellation and restart. Encode and decode numbered full and partial fixtures. Exercise one or zero survivors. | No phantom success or duplicate exposure. Valid DNGs survive each fault. Check order, orientation, first and last images, duration within one frame, honest partial counts, retry and no movie when fewer than two frames survive. |
| Phone experience | `./test DaylightTests DaylightUITests`, then follow [snapshot guidance](../../.agents/skills/running-tests/references/snapshots.md) and assert `./test --snapshots --only DaylightUISnapshotTests --record never`. Run `./swiftformat --lint`, `./sf-symbols --lint`, `./xcstrings --lint`. | Exercise setup, start, stop, denial, interrupted and partial states. Inspect status and recovery at large type. On device check VoiceOver order, screen policy restoration and real playback. |

In DaylightCoreTests, hold the last DNG write through the final callback and Stop. No 60-frame result may be declared complete. Recover a late frame, finish an older render last and check the corrected movie wins. Stop mid-window and reopen the next day. Verify the prior partial movie appears without a new shutter while disarmed.

### The mounted trial

1. Confirm iOS 27.1 or later on the spare iPhone 17 Pro Max, [pairing, Developer Mode and signing](README.md#operating-limits), power and sufficient space. Configure the team with `./ide --team-id <TEAM_ID> --no-open` if needed. Run `./Apple/Apps/Daylight/install --device "<exact device>" --dry-run`. Match the resolved identity before repeating without `--dry-run`. Launch once online. Keep identifiers out of tracked evidence.
2. Pass the [camera check](#2-qualify-the-camera-before-waiting-for-dawn). Test lock and return, stop and reopen, camera denial and recovery outside the clean run. Check that the owner sees any gap and that a stopped phone remains stopped.
3. Disconnect the network and leave Daylight armed before the first window through the end of the second. Require 61 distinct ProRAW files per window and two playable movies made on the phone. Decode all 122 originals, check delivered dimensions against the qualified configuration and verify every submission fell within its slot’s grace period.
4. Export first, center and last originals from both events to a RAW editor. Inspect changing exposure, focus, crop, reflections, sudden color shifts and flicker. Verify that the footage is usable with the owner.
5. Record counts, timing error range, dimensions, total bytes, temperature-related interruptions, render times and playback duration. Share aggregate evidence only. Any shortfall keeps the full-day criterion open. Preserve the failed run, isolate the cause and repeat the affected checks before advancing.

## Recovery

Restore idle behavior on stop and backgrounding. Reopen manually after termination or reboot. Reconcile interrupted attempts across dates before admitting new shutters. Release pressure or free unrelated space, retry rendering, or export originals before repair. Never prescribe reinstalling over the only copy. If the requested phone, signing or full solar window is unavailable, record that gap and resume at the missing trial.

## User stories and requirements

[US-01 and US-02](README.md#user-stories) · [R-01 through R-04](README.md#requirements) cover setup, capture, local recovery and playback. The mounted trial and failure checks above must pass before claiming success.

## Not required and explicitly avoided

[Scope limits](README.md#scope-limits) apply throughout. No server dependency, social login, public upload, scheduled daytime shots or automatic cleanup in this build. No silent switch to a processed format. Check with networking off and inspect the saved resources and app entitlements.

## Decisions and revisions

The [owner’s priorities](README.md#shared-decisions) put the mounted trial first. The grace interval and movie canvas are proposed starting values. Revisit them with the measured timing and framing evidence. The independent first build uses a distinct bundle ID to protect any former Daylight installation.

## Progress

- [ ] Install and qualify the camera.
- [ ] Verify scheduled capture, interruption recovery and playback.
- [ ] Complete the mounted trial, reassess, review and publish.

## Execution record

No app changes or device checks yet.

## Resume point

After implementation is requested, confirm the target OS and signing setup. Start at step 1.

## Outcome

Awaiting implementation and evidence from the mounted phone.
