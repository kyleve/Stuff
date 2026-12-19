# Mr Review Server

Open **Mr Review Server** from your home Applications folder on the Mac mini. Look for Dapper on a blue server in the Dock or the two stacked bays with glasses and a moustache in the menu bar. The window and menu bar item manage a separate background process. Quit the manager whenever you like. The server continues until you sign out or turn it off. After a restart, sign in to macOS to bring the service back.

- **Overview** shows the connected library, the configured Tailscale address and GitHub checks. Socket readiness is a local check. Verify the full route by opening a review on a paired device.
- **Pair Device** shows a five-minute owner code. Issuing another code invalidates the old one. Anyone who pairs has full library access. Share the code only by entering it into your own reader.
- **Devices** lists current grants. Check the name, last seen time and short identifier before revoking a device.
- **Library** shows the checkout and repository checks. Use the [installed CLI](../README.md) to change sources.
- **Settings** (⌘,) has **Start server at login**. Turning it on starts the helper immediately. Turning it off stops the helper after confirmation. A disabled background item may need approval in System Settings. **Restart** briefly interrupts clients and keeps pairing.
- **Activity** shows this manager session. It excludes content, addresses and pairing codes.

## Install on the serving Mac

The installer adopts an existing, running [login service](../Supervision.md) or upgrades an installed Server app at the same API version. For an API change, follow the [coordinated release](../MacUpdates/Release.md#upgrade-the-signed-server-api) instead. Use a clean, separate trusted checkout with the regular [renderer setup](../../README.md#try-a-local-review), the pinned developer tools and one Apple Development signing identity. Quit any existing **Server** manager before an update. The reader may stay open.

```sh
./mr-review server-app --trial
./mr-review server-app --install
./mr-review release --service --commit "$(git rev-parse HEAD)" --publish
```

The standalone trial is optional. Installation repeats it before stopping the current server. A unique temporary login item serves a synthetic checkout on loopback. The trial renders a diagram and Swift sample, pins the HTTPS certificate, pairs a disposable device, reads the plan, restarts, checks the same grant and revokes it.

Installation checks the current API and owner, stops the previous job, waits for its lock, and verifies a private backup. It moves the old job aside before registering the new one through Service Management. It compares plan IDs, device grants and the certificate and checks a real library read. The release command verifies the signed commit, registered job and owner process. A compatible service-only install leaves the reader downloads alone.

Keep the app at `~/Applications/Mr Review Server.app`. Its signed configuration contains local paths and the private host name. Never distribute this per-machine build. It bundles the Swift helper, renderer scripts and JavaScript packages. It still needs the configured external tools, Chromium, GitHub login and Tailscale Serve. Leave the [socket directory job](../Supervision.md) and the reader’s Sparkle host in place.

For a shell shortcut, use this body in your personal `mr-review` script. It follows the installed binary and private home across updates.

    #!/bin/sh
    set -eu
    umask 077
    exec "$HOME/Applications/Mr Review Server.app/Contents/MacOS/MrReviewServer" --installed "$@"

## Recover an interrupted switch

If a coordinated upgrade has advanced the registration to a new API, keep the replacement in place and resume that release. The old app cannot read the advanced registration. Never edit the API stamp or restore a previous copy of the private data to force a downgrade.

For a compatible update, keep the printed private recovery folder under `~/Library/Application Support/MrReviewUpdates`. A failed first read normally restores the previous executable against the current registration. Do not copy old data over live work, as that could undo revocations. If interrupted by power loss, verify which job is active and check the owner lock before restarting either job. Use only one.

If the new app has registered, turn off **Start server at login** and wait for the server to exit. Move the failed app aside. Return either `previous.plist` to the [legacy login location](../Supervision.md) or `previous.bundle` to the Server app path and enable its login item. Keep the existing registration and current data. Verify `./mr-review installed status`, a plan read and a remote reader connection. A missing or damaged registration requires separate [trust recovery](../README.md#continuity-and-recovery).

## Development

The native SwiftUI app uses LifecycleKit and SFSafeSymbols. The SwiftPM helper is built independently to keep the standalone and client package graphs separate. The packaging step supplies the signed agent manifest and executable. Running an unpackaged Xcode target cannot administer a library. The raw manager never opens SwiftData. Its status, pairing and revocation commands use the existing private socket. The operator UI currently uses English literals like the other local tools.
