# Move the mini and laptop from 0006 to 0011

**Historical procedure for this specific upgrade.** We replaced the service identity and retired the old laptop grant, so each device needed a new code. For later releases, start with [continuity and recovery](README.md#continuity-and-recovery). Preserve the existing registration whenever supported. The [phase 06 plan](../../../../Plans/2026-12-06-plan-review/06-api.md#upgrade-guidance) describes how a future reset should keep pairing. The commands below still replace it.

Publishing the [iOS app](../App/README.md#install-on-iphone-or-ipad) can happen first. Leave it unpaired. Schedule the switch with the owner so the mini and laptop can move together. Keep the installed service, feed and laptop unchanged during preparation. Match the CLI, service and connected apps by [shared build ID](../API/Sources/MrReviewAPI/ReviewContent.swift), `mr-review-0011`. iOS and Sparkle number their downloads independently.

Keep the [existing checkout and branch](../../../../Plans/2026-12-06-plan-review/05-tailscale.md#installed-service), including unpublished review files. Give 0011 a fresh private home and socket. Keep 0006 stopped and recoverable. Never run both against the live checkout. Leave **Ask now** off.

## Prepare without interrupting review

- Record the tested source commit for all three products. Stage a separate, durable trusted installation on the mini with the [renderer dependencies](../README.md#try-a-local-review). Rehearse against disposable data, a private test home and another loopback port. Leave the paired laptop alone.
- Check the [laptop signing profile](../App/README.md#build-for-the-laptop), retained 0006 app and [Mac publisher](MacUpdates/README.md). Verify the existing feed URL, key and latest number if already in use. Publishing to its live directory switches the feed immediately.
- Read the installed service plist privately. Record the actual tools, checkout, private home, port and socket. Save the Serve routing and check who can reach HTTPS, including shared devices. Keep Funnel off. The [update path](MacUpdates/Hosting.md) works independently and allows downloads without pairing.

## Preserve work with 0006

Run each CLI from its matching trusted installation as the service user. Set `checkout` to the original absolute data path. Match the job’s `MR_REVIEW_HOME` in every terminal. An unset value selects Application Support’s `Mr Review` directory. Define this shortcut in each shell.

```sh
mr() { ./mr-review --checkout "${checkout:?}" "$@"; }
```

1. Confirm `mr status` reports `mr-review-0006`. Save `mr list` and `mr devices` privately. Pause editing and dispatch. On **every** device reconcile pending sends against checkout events, copy unsent text with its destination and quit. Save outstanding batch details and decisions. Stop if any work is unaccounted for.
2. Withdraw only the [Serve root](Tailscale.md#keep-or-remove-the-route). [Unload the service](Supervision.md#pause-update-or-remove), move its plist aside and require stopped status. Keep the update helper and unrelated registrations intact.
3. With `umask 077` and a new protected `$backup` directory outside Git and downloads, run `mr export-drafts > "${backup:?}/drafts.json"`. Check success, parse the JSON and match every version to a review. Preserve readable text privately. The base64 payload is sensitive. There is no automatic import.
4. Back up the entire stopped checkout-specific directory under the private home, including store sidecars. Back up the checkout including untracked work. Verify both copies before erasing local queues with **Connection → Forget Mac**. Run `mr revoke ID` for each old grant. Verify `mr devices` and retain the stopped, revoked registration for rollback. A backup taken before revocation can restore those grants. No service reset is needed.

## Switch the mini, then the clients

1. From the 0011 installation, export a new persistent absolute `MR_REVIEW_HOME` outside the checkout. Use a fresh owner-only [runtime socket directory](Tailscale.md#start-with-a-private-socket). Start `mr serve --tailscale "$host" --socket "$dir/api.sock"` with the recorded port if nondefault. Omit `--acp`. Require **ready**, the exact build and expected plan inventory. Confirm the GitHub account before sharing anything. Every pairing grants owner access.
2. For the Stuff review, verify the intended source, then run these commands. Check the lookup and inspect any read issues.

   ```sh
   mr repository enable kyleve/Stuff
   mr plan register kyleve/Stuff Plans/2026-12-06-plan-review
   mr plan lookup kyleve/Stuff Plans/2026-12-06-plan-review
   mr pull read kyleve/Stuff 687
   ```

3. Point only the private HTTPS root at the new Unix socket. Verify the [anonymous probe](Tailscale.md#prove-the-connection-before-pairing) from both Macs. Require valid TLS, HTTP 401 and the 0011 build header. Stop on a mismatch. A connection failure alone never calls for erasure.
4. Publish the signed Mac update with the next unused higher feed number and notes naming the required service. Verify the served feed and ZIP hash. On the laptop use **Check for Updates…** or verify and replace a manual installation from the ZIP. If incompatible local storage blocks launch, use **Reset Local Data** only after verifying the device copies. Restart.
5. Run `mr pair` privately on the mini. Verify the address and pair the laptop as owner. Repeat with a separate code for the matching phone. Check `mr devices` for exactly the expected grants. Keep codes, credentials and private addresses out of release notes and logs.

## Verify before resuming

Open a fresh plan link cold, a named revision, a figure and a linked PR diff. Check Home and a private draft across devices. Verify one disposable plan comment reaches the checkout exactly once after reconnecting. Leave GitHub submission and agent dispatch untouched. Stop the foreground process. Regenerate, inspect and install the [login job](Supervision.md) with the same new home, checkout and socket. Confirm persistent Serve routing, readiness, relaunch without pairing and an off-LAN refresh. Regenerate shared links and reconcile preserved text manually. Record failures and deferred [phone trials](../../../../Plans/2026-12-06-plan-review/05a-phone.md).

## Roll back on failure

Freeze writes. If the feed changed, suspend its download route until a compatible higher-numbered correction is ready. Copy new device work and reconcile checkout and [GitHub receipts](CodeDelivery.md#recovery) before retrying anything. Withdraw the root route. If 0011 still runs in the foreground, stop it there. If the login job is installed, unload it and move its plist aside. With the 0011 tools and home selected, verify `mr status` reports stopped before exporting. Export plan drafts and preserve its whole home separately, including private code work. Retire new grants and forget those connections after saving work.

Switch every terminal back to the old installation and the recorded `MR_REVIEW_HOME`. Unset it if the original job used the default. Restore the stopped, revoked registration and original plist. Check the protected socket directory and restart the job. Verify grants locally before restoring the root route. Reapply all later revocations if using a backup. If you cannot verify that history, keep the route closed and replace the identity before pairing again. Keep newer checkout edits intact. Stop for reconciliation if 0006 cannot read them. Verify the old build with the same probe using `mr-review-0006`. Manually reinstall the saved laptop app, pair afresh and repeat the read checks. Leave the phone disconnected. Never overwrite a numbered ZIP or copy credentials between homes.
