# 03 — Review the archive and control a reachable camera

- **Status** outline
- **Depends on** [02 — Mac archive](02-archive.md)
- **Shared context** [Daylight](README.md) · [Device choices](README.md#two-device-roles)

## Summary

The owner needs to see the latest archived picture and a timestamped camera report from another iPhone, even if the mounted phone is offline.

1. **Choose Camera or Viewer once per installation.** Viewer opens the Mac archive through the native Daylight app over Tailscale.
2. **Catch up in an inbox.** Play a sequence, scrub the stills, see gaps and check the camera’s last report. No push notifications or browser page.
3. **Change a live camera only.** Pause or resume it, or edit upcoming event windows. A failed connection never leaves a command waiting for tomorrow.

## A return visit

Setup pairs each installation for one role. Camera keeps its role across the upgrade from [01](01-capture.md). Viewer neither opens the camera nor prevents idle sleep. Propose an explicit reset to change roles, with separate pairing and no removal of pending originals. A corrupted role record must never silently arm a camera or grant approval rights.

Viewer opens to a chronological inbox grouped by San Francisco date and event. Show an actual representative frame, the movie, saved and expected counts and any reason a result is incomplete. Browse earlier days and mark an event reviewed or skip it without deleting it. [Sharing](05-sharing.md) adds explicit post approval. Opening a result has no publication effect.

The Mac serves archived previews independently of Camera. There is no live video stream. Show last contact, last successful photo, next window, applied settings, actual capture or write failures, outstanding transfers and archive size. Count bytes from Daylight’s own media records. Keep [disk-capacity readings](README.md#operating-limits) and estimates based on them local to Camera. Label stale information with its timestamp. Distinguish **Mac unavailable** from **Camera offline**. Without the Mac, offer reconnection and no remote actions. Do not claim the camera stopped.

## What happens when Pause crosses a disconnect?

At 07:10 during the December sunrise, **Pause** stops further exposures as soon as Camera applies it. Turning off sunrise in the schedule instead leaves this window running through 07:51 and disables the next sunrise.

Only a current, authenticated Camera connection can carry a change. The Mac forwards a request within that connection. Camera owns the saved schedule and effective state. A heartbeat is evidence of recent contact, insufficient to confirm a command.

| Observation | What Viewer says and does |
| --- | --- |
| No live session, or positively rejected before application | Unavailable or rejected. Offer retry. Nothing is queued. |
| Camera accepted Pause | Block new shutters, settle an already admitted shot and report the actual state. Resume takes future slots only. |
| Delivery may have happened but the reply vanished | Show **Couldn’t confirm**. Confirm the specific request’s outcome or establish that it can no longer apply. Reload actual state before offering retry. Never resubmit on reconnect. |
| A reply belongs to a previous connection or earlier edit | Keep the newer value. Reload the current schedule and show any conflict. |

A readback of “running” can race a delayed Pause. Use explicit desired values and bind each to a live session, its expiry, a settings revision and a request identity. Have Camera check those conditions at application. If an outcome is unknown, settle that request or invalidate its authority at Camera before accepting a conflicting edit. A timeout in Viewer alone cannot cancel an instruction already in flight.

Propose saving Pause before acknowledging it. It survives a relaunch. Keep a remotely paused Camera awake and connected while armed so Resume can reach it. Local **Stop** disarms the phone and restores idle sleep. Remote Resume cannot override a local stop, unlock a phone or launch a terminated app.

## Which windows change?

For sunrise and sunset separately edit enablement, minutes before and after, and capture interval. Show the resulting local range, shot count, expected duration and approximate media size based on previous files before applying. Reuse the camera’s scheduling rules for preview and validation. Reject invalid or overlapping windows with an explanation. Keep the plan for a window already under way. Do not create a second event by moving its start into the past. [04](04-daytime.md) adds the separate daytime interval.

## Evidence for refinement

After a restart-safe [Mac handoff](02-archive.md), use the real paired connection to resolve [Q-18](README.md#q-18). Specify the live channel, acceptable settings bounds, stale threshold and behavior of concurrent local actions. Extend the schedule model to interval grids around the center and make the endpoint rule visible.

**After implementation**, exercise setup and relaunch on two phones. Revoke each role independently. Inspect network payloads and logs to ensure no disk-capacity values or derived warnings leave Camera. With Camera asleep, play an archived movie and prove a failed Pause cannot fire on reconnect. Disconnect before transmission and after application, deliver an old reply after a newer edit, and interrupt a shot during Pause. Hold Pause until after a readback of “running”, lose Viewer alone, then release the command. Confirm no retired instruction applies and an acknowledged Pause survives relaunch. Check the actual shutter records. Edit mid-sunrise, then verify the next eligible event uses the new settings. Check large text and VoiceOver, including warnings and recovery.

## Requirements and limits

[US-01, US-03 and US-04](README.md#user-stories) · [R-01, R-06, R-07 and R-08](README.md#requirements) · [Scope limits](README.md#scope-limits). Remote live video, remote lens changes and a second web client are outside this phase.

## Decisions and revisions

On 2026-12-26 the owner replaced the phone webpage with a [native Viewer](README.md#two-device-roles) and chose [live-only changes](README.md#live-controls). No offline instruction survives a disconnect.

## Resume point

No implementation. Refine the interaction and acknowledgment rules after 02. Recheck [Q-18](README.md#q-18) before selecting a transport.
