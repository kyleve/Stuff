# Host Mac updates on the mini

Use this with an existing [private Tailscale route](../Tailscale.md). Sparkle can reach the feed while the review service is down or expects a newer app. The mini’s App Store edition of Tailscale [can proxy a local server](https://tailscale.com/docs/reference/examples/serve) but cannot serve a directory directly.

**Anyone who can reach this HTTPS route can download the builds without pairing.** Development archives can include registered device IDs. Check tailnet access, device sharing and existing Serve routes first. Keep Funnel off. Use this setup only on a trusted single-user Mac. Other local processes can read the downloads and could claim the loopback port if the helper stops. Verify the first install’s archive hash against the publisher over a trusted channel. Keep the signing key and review data outside the downloads directory.

## Try the helper

From a stable, trusted installation on the mini, select the same output directory used to publish builds. Keep the directory in place. Publish each complete numbered ZIP before replacing the feed atomically. The helper opens each file on request, so a new release needs no restart.

```sh
umask 077
public="$HOME/Library/Application Support/MrReviewUpdates/public"
mkdir -p "$public"
python3 -I Apple/Apps/MrReview/Tools/MacUpdates/serve.py "$public"
```

After publishing, check `curl -fsSI http://127.0.0.1:8791/appcast.xml` in another terminal. Only GET and HEAD for `appcast.xml` and numbered archives such as `MrReview-2.zip` are available. A missing feed returns 404. Stop the foreground process with Ctrl-C. If port 8791 is taken, choose a free port with `--port` and substitute it throughout.

## Start at login

Use the same terminal variables. Stop on any error. Inspect the generated paths and check that the label and destination are unused. The job runs as the logged-in user and needs the trusted script and Python interpreter to stay in place.

```sh
domain="gui/$(id -u)"
label=com.stuff.mrreview.updates
file="$HOME/Library/LaunchAgents/$label.plist"
stage=$(mktemp -d)
python3 -I Apple/Apps/MrReview/Tools/MacUpdates/serve.py "$public" --launch-agent > "$stage/job.plist"
plutil -lint "$stage/job.plist"
plutil -p "$stage/job.plist"
mkdir -p "$HOME/Library/LaunchAgents"
test ! -e "$file" && install -m 600 "$stage/job.plist" "$file" && launchctl bootstrap "$domain" "$file"
launchctl print "$domain/$label"
curl -fsSI http://127.0.0.1:8791/appcast.xml
```

## Add the download path

Use the mini’s actual HTTPS name. Confirm the path is free, then add just this mount. Leave the existing review socket at the root. Verify both routes in Serve status. Check the feed and one ZIP from the laptop with Tailscale connected. Open a plan to verify review access still works.

```sh
ts=/Applications/Tailscale.app/Contents/MacOS/Tailscale
host=mini.example.ts.net
"$ts" serve status
"$ts" serve --bg --https=443 --set-path=/mr-review-updates http://127.0.0.1:8791
"$ts" serve status
curl -fsSI "https://$host/mr-review-updates/appcast.xml"
```

## Remove the helper

Withdraw the download path first. Verify that the root review route remains. Unload the job and move its plist out of LaunchAgents to prevent restart at login. This leaves published builds in place.

```sh
"$ts" serve --bg --https=443 --set-path=/mr-review-updates off
"$ts" serve status
launchctl bootout "$domain/$label"
mv "$file" "$(mktemp -d)/job.plist"
```
