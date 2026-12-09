# Run Mr Review when you log in to the mini

First complete a foreground read and write with [local review](README.md) or [private laptop review](Tailscale.md). The per-user LaunchAgent below starts the same service with the same registration. It needs a logged-in graphical user on the mini. Locking the screen leaves that session running. Logging out ends it. After a reboot, unlock the disk if necessary and sign in again. No app window needs to stay open.

## Generate and inspect the job

Use a stable **trusted installation** pinned to the same build as the app. Keep it available at login, including its build directory, Node dependencies, Chromium and any Codex tools. The job runs the built executable directly. It never builds a data checkout or runs shell startup scripts. Stop the job before changing that installation.

Use the same terminal environment and options that worked in the foreground. The generator keeps the directories supplying Node and gh, standard macOS tool directories, selected storage paths and optional agent paths. Check them before installation. Exclude temporary directories, untrusted checkouts and shell shims that depend on an interactive login. With mise, prefer the actual pinned executable directories. Use the same private home for later commands. If using a separate data checkout, insert `--checkout /absolute/path` before each subcommand, including `launch-agent`.

Stop the foreground process with Ctrl-C. In a shell on the mini, generate a private file. The example uses the variables from [Tailscale setup](Tailscale.md). Omit both remote flags for local use. Include your usual `--port` and `--acp` options if needed.

```sh
umask 077
domain="gui/$(id -u)"
label=com.stuff.mrreview.service
file="$HOME/Library/LaunchAgents/$label.plist"
stage=$(mktemp -d)
mise exec -- ./mr-review launch-agent --tailscale "$host" --socket "$dir/api.sock" > "$stage/job.plist"
plutil -lint "$stage/job.plist"
plutil -p "$stage/job.plist"
```

Stop on any error. Inspect the checkout, program, port, paths and environment privately. Never add tokens, codes or conversation IDs. Sign in to GitHub and Codex as this user if those features are enabled. Check the account they select without interactive shell credentials. A locked Keychain, expired login or missing renderer can break an individual operation even while the library is available.

## Install and verify

This recipe manages one job per user. Check that neither its label nor the destination file already belongs to another job. Install only the reviewed file as your own user. Keep the shell variables above for the remaining commands.

```sh
mkdir -p "$HOME/Library/LaunchAgents"
test ! -e "$file" && install -m 600 "$stage/job.plist" "$file" && launchctl bootstrap "$domain" "$file"
launchctl print "$domain/$label"
./mr-review status
```

A loaded job can still be starting, stopped or recovering. Wait for **ready** with the expected build and checkout inventory. **Degraded** means the last scan failed. Check the selected checkout, branch, permissions and storage, then retry. Verify an actual figure, comment and, if enabled, agent answer. Test again with the screen locked. Check Tailscale separately from another device. The job never creates or removes a Serve route.

After an unsuccessful exit, launchd retries with a 60-second throttle. Inspect the last exit and process state locally. For repeated failures, unload the job below and run the identical foreground command to see the diagnostic. Check the port, exact build, private home and socket directory. A runtime directory under `/private/var/run` may need recreation after reboot. Restore it using the [private socket procedure](Tailscale.md#start-with-a-private-socket) before restarting. A locked or expired credential calls for unlocking or signing in again. Keep the registration intact.

## Pause, update or remove

```sh
launchctl bootout "$domain/$label"
./mr-review status
```

Wait for **stopped** before exporting drafts or running other exclusive commands. Bootout requests shutdown and disables restart in this session. A plist left in LaunchAgents can run again at the next login. For a temporary pause, resume with `launchctl bootstrap "$domain" "$file"` and verify readiness and a real read.

For an update or removal, move your unloaded plist out of LaunchAgents. Keep it private. Regenerate and inspect it when paths, environment or options change. Follow [matching-build recovery](README.md#continuity-and-recovery) before replacing incompatible builds. To stop sharing, also [withdraw the Serve route](Tailscale.md#keep-or-remove-the-route) and retire affected devices. Removing the job leaves the checkout, pairing records and service data intact.
