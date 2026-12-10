# Ship from the mini

Run `./mr-review release` in a clean, trusted Stuff checkout at the exact commit to ship. Keep the checkout the mini reads, including unpublished plans and comments, separate. The release command reads the standard [login job](../Supervision.md) to find that library and the installed API. It never changes the PR label, resets data, prompts a remote device to install software or edits the review library.

## Pick the smallest update

| Change | Selection | What you need |
| --- | --- | --- |
| Mac app, unchanged API | `--mac` | Existing [Sparkle signing setup](README.md) and [private hosting](Hosting.md). Supply the team, URL, next Mac build number and notes. |
| iPhone app, unchanged API | `--phone` | The existing public [PR download](https://kyleve.github.io/Stuff/apps/mrreview/). |
| Service fix, unchanged API | `--service` | A durable new trusted installation. Verify one paired read after the switch. |
| New API | All three | Prepare both downloads. Schedule the switch, verify the phone, then offer the Mac update. |

For example, to fix just the Mac toolbar, fill in the existing team and URL. Preview with the exact options you intend to publish.

```sh
sha=$(git rev-parse HEAD)
set -- --commit "$sha" --mac --team YOURTEAMID \
  --url https://mini.example.ts.net/mr-review-updates/ \
  --build 5 --notes 'Fixes the Mac toolbar.'
./mr-review release "$@"
```

The preview checks local inputs. It builds nothing, contacts no service and writes no release files. When ready, use `./mr-review release "$@" --publish`. Repeat the **same arguments** after an interruption. It rechecks the source, artifacts, installed service and selected destinations. On success check the update on the laptop. A Mac-only run leaves the login job, phone listing and PR alone.

## Switch the service

1. Prepare a **separate, durable** trusted checkout at the selected commit. Install [renderer dependencies](../../README.md#try-a-local-review) and provision signing if shipping the Mac app. Keep both the current installation and this one available. The new job will run directly from this path. Never advance, rebuild or clean an installation while its job is active.
2. Preserve private work and verify the recovery copy before switching. For the **first upgrade from 0011**, read [the transition procedure](../Upgrade0013.md) before changing either device. The release command stages artifacts, then stops for that manual audit, fresh home, registration and pairing. It expects the new job to serve the same checkout with the staged binary. Resume the release after installing the new job. Never patch a private home’s API marker by hand.
3. For a service-only fix, start with `set -- --commit "$sha" --service`. For a new API, append `--service --phone` to the Mac options above. Preview again. When the owner is ready for the switch, run with `--publish`.
4. On later releases the command builds the new executable, saves the old plist privately, stops the old job, waits for its lock, advances a compatible registration if needed, installs the replacement job and starts it. The checkout, private home, routes and access settings stay in place. A failed compatibility check stops the switch. Investigate with the matching tools. No data reset is automatic.
5. **Verify a real read.** The command pauses with a nonzero exit while it waits for you. Check `./mr-review installed status` and open a private review from an updated device. Use the phone for an API change. If the service is still starting, resume without confirmation first. Once the command requests a paired read and that read succeeds, run `./mr-review release "$@" --publish --confirm-read`. The confirmation applies to that installed job, home and certificate. If any changes, stop and reconcile the switch. Only a confirmed switch can advance the coordinated Sparkle feed.
6. Check the laptop update, quit and reopen. The report shows device observations from authenticated requests. A last-seen version can be stale. An unknown device version needs an actual connection to check.

Use `./mr-review installed COMMAND` for local operations after the switch. This runs the CLI selected by the login plist with its checkout and private home. For example, `./mr-review installed devices` reports grants. If your old shell shortcut hardcodes an earlier binary or private home, replace its invocation once with `exec /absolute/path/to/trusted/Stuff/mr-review installed "$@"`. Keep that trusted launcher available. The release command leaves custom scripts alone.

## Get a phone download

Use #714's ordinary `installable` label only when the owner requests public downloads. It can publish Where too and rebuild on later pushes. Leave the PR at the chosen commit during the switch. If already labeled, retry the existing distribution workflow on main for PR 714. Wait for App Install Site to deploy. Removing the label or closing the PR retires the manifests. Keep the listing active until the required installs are done.

The release command checks the active PR entry, exact source commit, run and attempt, the public installation manifest and the downloaded IPA against GitHub’s size and digest. A retry must match the saved digest. A failed build can leave the previous successful listing visible. If verification fails, correct the publication or select another release before switching. The check cannot prove that a phone is provisioned or that an installation succeeded. Open the listing in Safari on a registered iPhone.

## Recover a paused release

The default publisher directory is `~/Library/Application Support/MrReviewUpdates`. Keep the private `releases` records outside the served `public` directory. Save the printed record path. It contains the selection, checked artifact hashes, phone identity when requested, and switch progress. The staged archive is available by its exact private URL before Sparkle advertises it. Verify and retain older numbered ZIPs. Fix a shipped mistake with a higher build number.

- **Failed before the switch.** Inspect the record and actual destinations. A retry reuses verified signed bytes. If the public ZIP differs or a signature fails, stop and investigate. Never overwrite a numbered download.
- **Job stopped or interrupted.** Inspect the installed plist, the private `previous.plist` when present, service status and current API. Retry the same command. It can finish a replacement after shutdown, API advancement or plist installation. Correct a missing socket directory or login dependency before retrying. Keep access closed if trust or storage is uncertain.
- **Phone listing moved during the switch.** Hold the Mac feed. Recover the expected phone release and verify its identity before continuing. If the original release cannot be completed, treat the switch as an interrupted deployment. Reconcile the installed API, archived files and paired reads with the owner. Preserve the entire record. Only after recovery, with no publisher running, move the private `pending-switch` marker beside the abandoned record and preview a new selection. Leaving a switch pending prevents accidentally publishing another selection over it.
- **Feed changed but verification failed.** Check Tailscale hosting. Repeat the same command to verify the already published bytes. The old feed may still be cached on a device.
- **Rollback.** Restore an earlier executable only against a compatible current registration. Keep current revocations, delivery holds and store identities. A data restore needs separate [recovery](../README.md#continuity-and-recovery) and a fresh store identity before admitting writes. An old backup cannot establish current trust. Never start both services against the library.
