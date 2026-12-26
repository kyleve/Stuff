# 04 — Keep a private daytime record

- **Status** outline
- **Depends on** [03 — Viewer and live schedule](03-viewer.md)
- **Shared context** [Daylight](README.md) · [Daytime decision](README.md#daytime-and-sharing)

## Summary

There can be hours of interesting light between the two movies.

1. **Save an ordinary JPEG every 30 minutes between event windows.** Use the same framing and verified transfer as the event camera.
2. **Browse the day without creating a stream of approval requests.** Viewer shows the stills separately and can change the daytime interval while Camera is reachable.
3. **Keep the view private.** This delivery has no webcam site or public feed.

## A winter day

On the [December reference day](README.md#san-francisco-reference-days), the morning window ends at 07:51 and the evening one begins at 16:24. A proposed clock-aligned schedule gives 17 stills, from 08:00 through 16:00 inclusive. The June example gives 28 from 06:30 through 20:00. These are illustrative counts for the default settings.

Use one schedule and one camera. Propose local clock multiples strictly between window boundaries. When an event is disabled, keep its solar time as the daylight boundary on that side. For example, disabling the December sunrise moves the morning boundary from 07:51 to 07:21, so the first JPEG moves from 08:00 to 07:30. A scheduled event always has priority. Skip a colliding or late daytime request, including after a lock or camera interruption. A network outage alone has no effect on the shutter. Never request a second shutter just to get a daytime image.

Show these images as a dated strip in Viewer. Keep separate identities for daytime stills so they cannot enter a solar movie or automatically become a post. Move JPEGs through the same verified Mac handoff. Retain only recent small previews on Camera after verification.

## Evidence for refinement

After [03](03-viewer.md), confirm the interval options and how a daytime edit affects the next window as part of [Q-18](README.md#q-18). Reuse measured camera warm-up and energy costs. Decide whether repeated short camera starts stay reliable on the mount.

Verify both reference counts, exact boundary collisions, disabled events, a late wake, clock changes and interval edits. Run a real day and open the JPEGs from the Mac. Compare the event sequences with daytime capture off and on. The default 61-frame windows and their movies must remain intact. Check the inbox and network destinations for unintended effects. If [05](05-sharing.md) is present, verify that no post was queued.

## Requirements and limits

[US-04 and US-05](README.md#user-stories) · [R-08 and R-09](README.md#requirements) · [Scope limits](README.md#scope-limits). No daytime RAW requirement. Any webcam publication needs a new decision under [STU-414](https://linear.app/kve/issue/STU-414/explore-publishing-approved-daylight-stills-to-a-webcam-site).

## Decisions and revisions

The owner chose a 30-minute JPEG cadence on 2026-12-26. This resolves the original 15–30 minute range. Clock alignment and the disabled-event rule are proposals to check in Viewer.

## Resume point

No implementation. Refine after 03 using the accepted schedule semantics and the exposure and thermal evidence from 01.
