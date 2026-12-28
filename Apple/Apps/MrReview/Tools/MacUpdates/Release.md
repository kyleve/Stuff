# Ship from the mini

On a mini running [Mr Review Server](../ServerApp/README.md), run `./mr-review server-app --install` first for a compatible service change. Then use the usual `release --service` preview and publication at the same commit. The release tool verifies the signed app, running helper and library. Only the legacy installation follows the manual job switch below. Keep API upgrades separate from same-version app updates.

Run `./mr-review release` in a clean, trusted Stuff checkout at the exact commit to ship. Keep the checkout the mini reads, including unpublished plans and comments, separate. The release command reads the standard [login job](../Supervision.md) to find that library and the installed API. It never changes the PR label, resets data, prompts a remote device to install software or edits the review library.

## Pick the smallest update

| Change | Selection | What you need |
| --- | --- | --- |
| Mac app, unchanged API | `--mac` | Existing [Sparkle signing setup](README.md) and [private hosting](Hosting.md). Supply the team, URL, next Mac build number and notes. |
| iPhone app, unchanged API | `--phone` | The existing public [InstallerKit download](https://kyleve.github.io/Stuff/apps/mrreview/). |
| Service fix, unchanged API | `--service` | A durable new trusted installation. The command checks readiness and reads the library after the switch. |
| New API | All three | Prepare both downloads. Verify both downloads and the new service before offering the Mac update. |

For example, to fix just the Mac toolbar, fill in the existing team and URL. Preview with the exact options you intend to publish.

```sh
sha=$(git rev-parse HEAD)
set -- --commit "$sha" --mac --team YOURTEAMID \
  --url https://mini.example.ts.net/mr-review-updates/ \
  --build 5 --notes 'Fixes the Mac toolbar.'
./mr-review release "$@"
```

The preview checks local inputs. It builds nothing, contacts no service and writes no release files. When ready, use `./mr-review release "$@" --publish`. Repeat the **same arguments** after an interruption. It rechecks the source, artifacts, installed service and selected destinations. On success check the update on the laptop. A Mac-only run leaves the login job, phone listing and PR alone.

## Upgrade the signed server API

Leave the old server running at its own API. Quit the manager window and app on the mini. Save pending work and quit the readers before switching. Keep both old and new downloads available. With the Mac options above set to the new commit, build and notes, run the following from the trusted checkout.

```sh
set -- "$@" --service --phone
# For an open preview, also append --phone-channel pr-N to the selection.
./mr-review release "$@"
./mr-review release "$@" --publish
```

This is the only release step needed for a signed API upgrade. The command verifies the selected phone build, stages the Mac archive, runs a disposable server trial and checks the live server at the old API. It backs up the stopped library before installing the signed helper. That helper checks compatibility and advances the registration while holding its owner lock. The command compares plan IDs, paired devices and the certificate, reads the new library and checks both downloads again before offering the update. Verify a paired read after installing the matching apps.

The [server installer](../ServerApp/README.md#recover-an-interrupted-switch) keeps the three newest verified server backups across compatible installs and completed upgrades. It rotates them only after the pending switch clears. Release records and published archives remain in place.

Repeat the exact same command after an interruption. The release record pins the old and replacement installations. Its private directory holds the verified backup. If the bundle was exchanged but the old API stamp is still in place, the retry restores and checks the previous signed bundle before contacting the download sites. If compatibility fails before the registration changes, the old job can restart. After the stamp advances, recovery proceeds with the new helper only. Leave the current private home intact, including any recent revocations. If a power loss left the application path empty between renames, inspect the printed recovery folder and return the original signed bundle to that path while the registration still has its old stamp. If the registration or device list changed, investigate the mismatch before resuming. Never restore a stale registration to satisfy a comparison.

## Switch the legacy login job

**Before the first UUID-aware update**, every Mac registered by a version that used numeric disk IDs must [recover the volume](#recover-a-numeric-disk-registration) before any ordinary `--service` switch. Do this even if the service still works and the Mac has never rebooted. An ordinary switch can stop the old service and leave its replacement unable to recognize the registration.

1. Prepare a **separate, durable** trusted checkout at the selected commit. Install [renderer dependencies](../../README.md#try-a-local-review) and provision signing if shipping the Mac app. Keep both the current installation and this one available. The new job will run directly from this path. Never advance, rebuild or clean an installation while its job is active.
2. Preserve private work and verify the recovery copy before switching. For the **first upgrade from 0011**, read [the transition procedure](../Upgrade0013.md) before changing either device. The release command stages artifacts, then stops for that manual audit, fresh home, registration and pairing. It expects the new job to serve the same checkout with the staged binary. Resume the release after installing the new job. Never patch a private home’s API marker by hand.
3. For a service-only fix, start with `set -- --commit "$sha" --service`. For a new API, append `--service --phone` to the Mac options above. Preview again. Run with `--publish` after the checks pass.
4. On later releases the command builds the new executable, saves the old plist privately, stops the old job, waits for its lock, advances a compatible registration if needed, installs the replacement job and starts it. The checkout, private home, routes and access settings stay in place. A failed compatibility check stops the switch. Investigate with the matching tools. No data reset is automatic.
5. The command checks the replacement job, registration and API, lists its library through the local control socket, and reads a plan when one is available. A failed check leaves the previous Sparkle feed in place. Correct the failure and repeat the same command. Testing from a paired device also exercises its network connection and credentials and can happen after publication.
6. Check the laptop update, quit and reopen. The report shows device observations from authenticated requests. A last-seen version can be stale. An unknown device version needs an actual connection to check.

Use `./mr-review installed COMMAND` for local operations after the switch. This runs the CLI selected by the login plist with its checkout and private home. For example, `./mr-review installed devices` reports grants. If your old shell shortcut hardcodes an earlier binary or private home, replace its invocation once with `exec /absolute/path/to/trusted/Stuff/mr-review installed "$@"`. Keep that trusted launcher available. The release command leaves custom scripts alone.

## Recover a numeric disk registration

Older installations recorded the disk’s device number alongside each directory’s inode. macOS can assign a different number after reboot. The old registration contains no volume UUID. This recovery maps **one APFS volume** to its original number. Stop if a registered checkout or Git administration directory spans other volumes.

1. Verify that the original checkout, Git administration directory and private registration remain on the original disk. Confirm the volume UUID and check the path, branch and directory inodes against trusted records. If the old service still works, verify its library and record the checkout’s device number before stopping it. Otherwise use the first decimal field in the original `serve-…` receipt **only** if the configured socket was on that same volume. A device number alone cannot identify a disk. Stop if the evidence is uncertain.
2. [Unload the login job](../Supervision.md) and confirm no process owns the service lock. Preserve the original plist and a private copy of the entire stopped installation home, including the registration, snapshots and socket receipts. Compare the copy against the original before proceeding.
3. From a new trusted installation at the same API, set `volume` to the uppercase APFS volume UUID and `device` to the old positive decimal number. Preview and then publish. Supplying this option confirms the backup and identity checks.

```sh
set -- --commit "$(git rev-parse HEAD)" --service --recover-volume "$volume:$device"
./mr-review release "$@"
./mr-review release "$@" --publish
```

The replacement binary must recognize the stopped registration at the current API before the login job changes. The job retains `MR_REVIEW_LEGACY_VOLUME` for later updates. Use `./mr-review installed` so the CLI receives the same mapping. Retry interruptions with the same selection. Once it succeeds, use ordinary releases again. Keep the original registration and pairing intact.

## Get a phone download

Use `--phone` for the exact commit published from main. For a PR build, add `--phone-channel pr-N` with the PR number, for example `--phone --phone-channel pr-714`. The selected channel belongs to the release record. A missing or retired listing stops verification even if another channel has the same source.

A PR preview needs the `installable` label, which can also publish Where. Wait for App Install Site and keep that PR open at the selected commit through the switch. Closing it retires its listing. After merge, use the new main commit and its main listing.

The release command checks the active channel entry, exact source commit, run and attempt, the public installation manifest and the downloaded IPA against GitHub’s size and digest. A retry must match the saved digest. A failed build can leave the previous successful listing visible. If verification fails, correct the publication or select another release before switching. The check cannot prove that a phone is provisioned or that an installation succeeded. Open the listing in Safari on a registered iPhone.

## Recover a paused release

The default publisher directory is `~/Library/Application Support/MrReviewUpdates`. Keep the private `releases` records outside the served `public` directory. Save the printed record path. It contains the selection, checked artifact hashes, phone identity when requested, and switch progress. The staged archive is available by its exact private URL before Sparkle advertises it. Verify and retain older numbered ZIPs. Fix a shipped mistake with a higher build number.

- **Failed before the switch.** Inspect the record and actual destinations. A retry reuses verified signed bytes. If the public ZIP differs or a signature fails, stop and investigate. Never overwrite a numbered download.
- **Job stopped or interrupted.** Inspect the installed plist, the private `previous.plist` when present, service status and current API. Retry the same command. It can finish a replacement after shutdown, API advancement or plist installation. Correct a missing socket directory or login dependency before retrying. Keep access closed if trust or storage is uncertain.
- **Phone listing moved during the switch.** Hold the Mac feed. Recover the expected phone release and verify its identity before continuing. If the original release cannot be completed, treat the switch as an interrupted deployment. Reconcile the installed API, archived files and paired reads with the owner. Preserve the entire record. Only after recovery, with no publisher running, move the private `pending-switch` marker beside the abandoned record and preview a new selection. Leaving a switch pending prevents accidentally publishing another selection over it.
- **Feed changed but verification failed.** Check Tailscale hosting. Repeat the same command to verify the already published bytes. The old feed may still be cached on a device.
- **Rollback.** Restore an earlier executable only against a compatible current registration. Keep current revocations, delivery holds and store identities. A data restore needs separate [recovery](../README.md#continuity-and-recovery) and a fresh store identity before admitting writes. An old backup cannot establish current trust. Never start both services against the library.
