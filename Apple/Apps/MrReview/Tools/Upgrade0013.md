# Leave 0011 and pair each device once

Use this procedure only for the first switch to the new registration format. Later releases use the [release command](MacUpdates/Release.md) with the existing home. The mini stays the server. Keep its review checkout, branch, plans and uncommitted conversations in place.

## Rehearse locally

From the new trusted checkout run the following with the path to the old executable. This starts disposable loopback services with synthetic data. It exercises the backup check, API mismatch, new pairing, a service reset and a lost device reset response across restart. It leaves the installed job and devices alone.

```sh
swift build --package-path Apple/Apps/MrReview/Tools --disable-automatic-resolution --product mr-review
python3 Apple/Apps/MrReview/Tools/Tests/rehearse_0011.py /absolute/path/to/trusted/0011/mr-review
```

## Stage both downloads

1. Agree on a window. Keep the current apps installed until you have saved their private work. Record the exact 0011 job, checkout, home, port, socket, Serve routes, repositories and selected worktrees. Keep this information outside Git and the download directories. Leave Ask now off unless the owner has separately enabled it.
2. Prepare the new durable, trusted installation as described in the release guide. Use a fresh private home outside the checkout. Prepare a separate private socket. Generate and inspect the [new login plist](Supervision.md#generate-and-inspect-the-job) in a staging directory **before** staging the binary. Pass the original absolute checkout with `--checkout`. Do not load the job yet.
3. Request the normal phone build when authorized. The shared label also publishes other enabled apps. Verify the selected commit on the [Mr Review listing](https://kyleve.github.io/Stuff/apps/mrreview/). Keep that commit available through installation. Run the release preview and then the approved publication step with all three selections. Expect a pause after the private signed ZIP and service binary are prepared. Save the exact arguments. Leave the previous Sparkle feed in place. Do not rebuild this installation between attempts.

## Account for old work

On every device, finish pending sends or reconcile them against the checkout and GitHub. Copy unsent text with destinations, private answers, needed progress and decisions. Quit the apps. Save the old CLI's `clearance inputs` for each registered series, including removed PR references. Inspect the old home’s private `clearance/*.witness` files separately. The inputs report omits these publication records. Finish verification under 0011 or explicitly reconcile each outstanding publication against Git and GitHub there. Preserve the evidence and all candidate URLs, even those absent from the current plan. Record the destination of each draft. Stop if anything is unaccounted for.

Withdraw just the review route, leaving the update route alone. Unload the old login job, move its plist aside and verify stopped status. Keep the old trusted executable. In a private terminal, set `old` and `new` to the trusted installation roots, `checkout` to the original library, `old_home` to the previous MR_REVIEW_HOME parent and `backup` to a new owner-only directory outside all three. Stop on any error.

```sh
set -eu
umask 077
old_command() {
  MR_REVIEW_HOME="$old_home" "$old/MrReview/Tools/.build/debug/mr-review" "$checkout" "$@"
}
old_command export-drafts > "$backup/plan-drafts.json"
ditto "$old_home" "$backup/home"
ditto "$checkout" "$backup/library"
diff -qr "$old_home" "$backup/home"
diff -qr "$checkout" "$backup/library"
MR_REVIEW_HOME="$backup/home" "$new/Apple/Apps/MrReview/Tools/.build/debug/mr-review" "$checkout" audit-0011
```

Keep the original checkout at its path. A linked worktree's Git administration directory lives elsewhere. Preserve its repository and unpushed objects as well. The audit opens the copied registration with saves disabled, verifies the original checkout identity and checks all code journals, including retired registrations. It reports private work counts without printing message bodies. It cannot see unsynced devices. If blocked, return to the old tools, [reconcile delivery](CodeDelivery.md#recovery-after-access-changes) and take a fresh backup. Never assume matching text proves delivery. If the result remains uncertain, keep 0011.

Verify the export, backup and device copies. Obtain the owner's confirmation before losing any data. On each old app use **Forget Mac** only once the private copies are safe. Use `old_command devices` and `old_command revoke ID` for each old grant. Check the list again. A pre-revocation backup must stay offline.

## Switch and check

1. With the service stopped, carry the checkout's private `observed-reviews` directory into the corresponding checkout directory under the **new** home. Both use the same checkout directory name under their respective parents. Preserve its owner-only permissions. Verify the copy. Stop on any conflict. Keep the old clearance reports as evidence, then run fresh checks under the new registration. Never copy the old registration, grants or a prior approval into the new home.
2. Install the inspected plist and [start the job](Supervision.md#install-and-verify). From the new trusted root use `./mr-review installed status` and `./mr-review installed list`. Expect API 0013 and the original library. Restore only previously approved repository and plan associations. For Stuff use the commands below. Compare `clearance inputs` with the saved obligations and witness URLs before any sign-off. Include any missing reviews explicitly in fresh checks. Keep uncertain obligations open.

   ```sh
   ./mr-review installed repository enable kyleve/Stuff
   ./mr-review installed plan register kyleve/Stuff Plans/2026-12-06-plan-review
   ./mr-review installed plan lookup kyleve/Stuff Plans/2026-12-06-plan-review
   ./mr-review installed clearance inputs Plans/2026-12-06-plan-review
   ```
3. Point the private Serve root at the new socket. Verify the [anonymous probe](Tailscale.md#prove-the-connection-before-pairing) and preserve unrelated routes. Replace any personal wrapper pinned to 0011 with a shortcut to `./mr-review installed` from a trusted installation. Generate new links for changed registrations.
4. Resume the same release. At the paired read prompt install the verified phone download, connect Tailscale and use `./mr-review installed pair` privately. Open a real plan and PR, quit and reopen. Only after success resume with `--confirm-read` to advertise the Mac update. On the laptop take the Sparkle update, request a separate code and repeat the checks.

If staging or preservation fails, keep the original home and service. If the switch fails, hold the feed and fix the failed step before resuming. Keep the route closed during any rollback. Retain current revocations, unresolved deliveries and work accepted since the switch. When continuity is uncertain, retire the affected trust, reconcile work and pair again. A backup alone cannot prove that a previous grant is still valid.
