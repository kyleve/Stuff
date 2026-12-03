# Where region welcomes and Settings

Imagine tracking days in New York and taking a trip to Toronto.
You might like a welcome to Ontario without adding a province to your yearly totals.
Even if you only want greetings in places you track, Where needs to notice the stop in Ontario.
Otherwise, when you get home, the last place it remembers is still New York.

The old card checked the current tracked region when Where opened.
That missed the trip above and gave the app little evidence that the traveler had actually stopped.
[PR #624](https://github.com/kyleve/Stuff/pull/624) gave the card and an optional background notification a common starting point.
Where first confirms a stop, remembers it on this device, then applies the traveler's choice of regions to the greeting.

## What the traveler sees

Start with a confirmed stop in tracked New York.
Ontario is outside the tracked list.
The table assumes the traveler opens Where at each stop and the device can verify the location.
The last column shows which background arrivals can also trigger a local alert if the traveler opts in and grants permission.

| Settings → Regions → Region welcome cards | Card in Ontario | Card back in New York | Eligible background alerts |
| --- | --- | --- | --- |
| All regions | Ontario | New York | Both stops |
| My regions | None | New York | New York only |
| None | None | None | Neither |

With Where open, the card gives the welcome.
With Where in the background, an alert can arrive first.
The traveler can still see the card on reopening there.
If the traveler goes straight home, a newly confirmed New York stop replaces the unseen Ontario card.

## Planning checkpoint

The owner requested planning, review and implementation on November 29, 2026 for [STU-354](https://linear.app/kve/issue/STU-354/add-region-welcome-choices-and-arrival-notifications-in-where-settings).
All three steps are complete.
GitHub merged [#624](https://github.com/kyleve/Stuff/pull/624) as [`1de847312`](https://github.com/kyleve/Stuff/commit/1de847312be56e9f513e2e6076fd76cc21806e60).
The step records identify the original branch commits and the checks that ran before the squash merge.

The December 2 documentation review compared that merge with the code and tests at `e7f6b738b`.

**The timing of real alerts remains unverified.** The owner reserved a trip to check when iOS wakes the app and delivers an alert.
No implementation step waits on that check.

## Execution order and horizon

1. [Separate Alerts and Data resolution](01-settings-navigation.md) gave notification choices and manual scans distinct destinations. This step could ship independently.
2. [Recognize stops and show welcome cards](02-region-welcome-cards.md) added the Regions picker and the shared record of a confirmed stop. It could also stand alone.
3. [Send arrival notifications](03-arrival-notifications.md) needed both the Alerts page and a way to identify one particular arrival. Its final design followed the first two implementations.

## User stories

| ID | What the traveler wants |
| --- | --- |
| US-01 | Choose where I get a welcome without changing the places I count days in. |
| US-02 | Hear about a stop while Where is in the background, see the card when I open it there and stay undisturbed when I fly over. |
| US-03 | Find regional preferences, alerts, data quality tools, storage and privacy by browsing Settings or searching for a control. |

## Requirements

| ID | Agreed behavior | Story | Step |
| --- | --- | --- | --- |
| R-01 | Move the picker and DEBUG reset into Regions. Prefer a saved choice. Upgrade explicit Off to None and default everyone else to All regions. | US-01, US-03 | [02](02-region-welcome-cards.md) |
| R-02 | Apply the trip table to both greetings. All regions covers confidently identifiable places in the bundled catalog. Unknown locations stay quiet. | US-01, US-02 | [02](02-region-welcome-cards.md), [03](03-arrival-notifications.md) |
| R-03 | Without history, establish the first stop quietly. Require positive evidence of a changed stop. Show its card while active or on the next verified opening there. | US-01, US-02 | [02](02-region-welcome-cards.md), [03](03-arrival-notifications.md) |
| R-04 | Start Arrival notifications Off in Alerts. Allow one local request per eligible background arrival. Keep its card available and suppress a duplicate foreground banner. | US-02, US-03 | [03](03-arrival-notifications.md) |
| R-05 | Follow Alerts with Data resolution. Move the drift threshold and manual scan there. Keep Issue alerts with notifications. | US-03 | [01](01-settings-navigation.md) |
| R-06 | Place Data and Privacy & Diagnostics just above Explore Features. Keep search, guides, accessibility, snapshots and Flyover in sync with each move. | US-03 | [01](01-settings-navigation.md), [02](02-region-welcome-cards.md), [03](03-arrival-notifications.md) |

## Scope boundaries

- **X-01.** A greeting belongs to this installation. Looking up Ontario leaves tracked membership, journal attribution, totals, manual assertions, Elsewhere reports, widgets and the backup format alone.
- **X-02.** Use authorized local observations, the bounded foreground lookup and at most one extra request to check an ongoing visit. Imports, replay, other devices and historical reviews cannot announce arrivals. This work added no continuous tracking, geofences, remote push or delivery deadline.
- **X-03.** Preserve recording consent, existing reminders and scans, Settings save and cancel behavior, and the card's appearance. One switch controls arrival notifications. The card wording changed so a welcome outside the tracked list makes no claim about day totals.

## Research and design decisions

At the [planning baseline](https://github.com/kyleve/Stuff/tree/a5586913417e58da246dd9b8033096735a9cb7c8/Where), the foreground lookup already checked permission, fix quality and distance from a border.
The reporting code already knew how to name places outside tracked geometry.
Combining those capabilities let Where recognize Toronto without changing how reports credit a day.
[RegionKit documents the available geometry](../../Where/RegionKit/README.md#per-region-geometry).

The harder question was whether the traveler had stopped.
The flight analyzer can classify a slow drive as travel on the ground.
Reusing that conclusion would welcome people driving through.
The implementation borrows only its stationary tests and checks intermediate motion.
It also preserves the distinction between a live visit beginning and ending, using Apple's [arrival date](https://developer.apple.com/documentation/corelocation/clvisit/arrivaldate) and [departure date](https://developer.apple.com/documentation/corelocation/clvisit/departuredate).
Either route needs a fresh confirming observation.

The original foreground model remembered the last region when the traveler dismissed the card.
A background alert could arrive before a scene even existed, so the recording service became the owner of the stop.
It remembers the arrival, card dismissal and notification attempt separately.
That also gives the app a way to reject a late dismissal from a previous trip.

## Questions and resolutions

The owner settled Q-01 through Q-04 on November 29.
Q-05 came from refining delivery against the implemented stop record that day.
All five decisions are incorporated and none blocks a step.

| ID | Status | Decision and effect |
| --- | --- | --- |
| Q-01 | closed | Existing On expands to All regions, including when On was implicit. Preserve explicit Off on upgrade (R-01). |
| Q-02 | closed | Receiving an alert leaves the matching card available on next open (R-03, R-04). |
| Q-03 | closed | Both greetings require evidence of a stop. One fix, a repeated fix or time passing in silence cannot establish one (R-03). |
| Q-04 | closed | My regions remembers an untracked stop quietly so returning home counts as a new arrival (R-02). |
| Q-05 | closed | Record the attempt before asking iOS to deliver. An interruption can cost one alert. Retrying could duplicate it (R-04). |

## Plan review and delivery

The [original implementation notes](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-29-region-welcomes) give the commands and intermediate results for the checks run on each part of the welcome flow.

The November 29 review covered dependencies, all six requirements, exclusions and checks at `a55869134`.
The reviewed plan was `c9ba19e51`.
The first two steps were ready.
Review clarified how to save the picker when membership fails to load, reject slow travel and request a second fix without holding up ingestion.
It also tied saved stops to the installation and the current version of its data.

The final notification design waited for the shared arrival ID.
Review then checked what happens if permission, app activity or the switch changes during delivery.
The [notification record](03-arrival-notifications.md) includes the combined test runs and the later fixes in the merged PR.

Since the merge, [#636](https://github.com/kyleve/Stuff/pull/636) added flight banner duration to Data resolution.
[#573](https://github.com/kyleve/Stuff/pull/573) strengthened how recording identifies the device behind a fix.
The December 2 review found the trip table and independent delivery rules unchanged at `e7f6b738b`.
The review checked the stop diagram against the source and rendered it locally with Mermaid.
