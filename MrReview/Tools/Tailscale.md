# Review on a laptop while the Mac mini hosts the checkout

The mini runs the service and, optionally, Codex. Only the laptop needs the [signed Catalyst app](../App/README.md). Install matching builds. If you already use an older reader, [preserve your drafts first](README.md#continuity-and-recovery).

Every paired installation can act as the owner on **all current and future reviews** in this library. Keep the mini, its account and its Tailscale name under your control. The service trusts the operator and software running as that user. Keep administration on the mini, locally or over SSH. Treat pairing output as private.

## Before exposing anything

1. On the mini, finish [local setup](../README.md#try-a-local-review). Run commands from a trusted installation. To read another checkout, insert `--checkout /absolute/path` before **every** subcommand. Keep service state and tools outside untrusted checkouts.
2. Connect both Macs to the same tailnet. Restrict the mini’s TCP port 443 to the owner in [Tailscale policy](https://tailscale.com/docs/features/access-control). Check the effective policy, including broader rules, shared devices and any default allow rule. Verify another identity cannot connect. Pairing adds independent device revocation.
3. Enable MagicDNS and [HTTPS](https://tailscale.com/docs/how-to/set-up-https-certificates) only after reviewing the name. Issuing a certificate can publish the mini’s full DNS name in public certificate logs. Review content stays private. Use the exact lowercase machine name ending in `.ts.net`. Never enable Funnel.
4. Check the existing routes. Reserve this machine’s HTTPS origin on port 443 for Mr Review. Stop if something else owns it or Funnel is enabled there. Do not reset unrelated routes.

On the mini, set these variables in each serving terminal. Substitute the real DNS name. If the CLI is on PATH, use `ts=tailscale`.

```sh
ts=/Applications/Tailscale.app/Contents/MacOS/Tailscale
host=mini.example.ts.net
"$ts" serve status
```

## Start with a private socket

Serve terminates HTTPS and forwards HTTP and WebSocket upgrades to a dedicated Unix socket. A service crash leaves no free TCP port for another process to claim. Keep every parent of the socket protected from replacement as long as the route exists. Only the local command channel can issue codes.

**On the Mac App Store build, use the runtime directory below.** In our trial with Tailscale 1.104.5, HTTPS worked but the sandbox denied access to a socket under the user’s home directory. The laptop would see HTTP 502 even though the mini reported ready. The same test passed under `/private/var/run`.

Set `dir` in each terminal on the mini. If the directory already exists, verify you own it and its mode is 700. Only run the second line when creating a new directory. Check again after reboot because macOS can remove runtime directories. Run Mr Review and Serve as yourself.

```sh
dir="/private/var/run/mr-review-$(id -u)"
sudo mkdir -m 700 "$dir" && sudo chown "$(id -u):$(id -g)" "$dir"
```

If your Tailscale installation can reach a protected home directory, another option is `dir="$HOME/.mr-review-serve"` with `mkdir -m 700 "$dir"` on first use. In either case the complete socket path must fit in 103 UTF-8 bytes. Use a physical absolute path outside the checkout, without symlinks, shared writable parents or additional access grants.

Keep this directory dedicated to the service. A normal restart can recover the socket it recorded. If the socket is busy or unrecognized, stop forwarding, verify which process owns it and choose a fresh protected directory. Never change ownership of an unexpected path. Keep the account and directory stable even when the service is stopped.

```sh
./mr-review serve --tailscale "$host" --socket "$dir/api.sock"
```

Wait for readiness. Local pinned HTTPS stays on loopback. Use `--port` to choose another free local port. Add `--acp` only after checking [who can ask Codex questions](Codex.md). Leave it out to keep review and batch collection available without remote questions.

In a second terminal with the same variables, start a **foreground** [Serve route](https://tailscale.com/docs/reference/tailscale-cli/serve). Check the displayed destination. Decline unexpected changes.

```sh
"$ts" serve --https=443 "unix:$dir/api.sock"
```

## Prove the connection before pairing

Run this on the mini first, then on the laptop. Substitute the mini’s DNS name on both machines. This separates forwarding problems on the mini from laptop connectivity. The first TLS handshake can take longer while Serve obtains the certificate. This probe carries no credential.

```sh
curl -i -H 'X-Mr-Review-Build: mr-review-0011' https://mini.example.ts.net/api/sync
```

Expect **401** with the matching Mr Review build header. That proves the request reached the authentication check. A certificate failure, redirect, proxy error, different build or missing header needs investigation before entering a code. Never skip TLS verification. Check `./mr-review status`, the exact DNS name, the socket directory, Serve status and Tailscale policy. Serve must forward the original host and HTTPS scheme and use the Unix backend’s `localhost` authority. Older releases may lack Unix forwarding. If the installed extension cannot reach the socket, stop sharing and use loopback while investigating.

1. On the mini run `./mr-review pair`. Enter the returned address and six digits in the laptop app. Give this installation a name and choose **Pair as Owner**. The app checks normal HTTPS trust, including hostname, even on the first exchange. Serve can renew the certificate for that name. The local alternative, `pair --local`, requires the mini’s exact loopback certificate fingerprint.
2. Open a plan from the library. Try a link from `./mr-review link Plans/YYYY-MM-DD-topic/README.md`. Check both a named revision and an unpublished edit. Post a test comment in a disposable plan and confirm one file change on the mini. Sleep and reopen the laptop. REST refresh should catch up even if a WebSocket hint was lost.
3. Check `./mr-review devices` on the mini. Test [individual revocation](README.md) on a spare pairing. The other device should still work. Check the app reconnects over Tailscale away from the home LAN. A working local reader alone cannot establish this.

## Keep or remove the route

Ctrl-C stops foreground Serve. Verify with `"$ts" serve status`. For unattended operation, first verify the foreground trial. Then stop that route and opt into a persistent one with the same target.

```sh
"$ts" serve --bg --https=443 "unix:$dir/api.sock"
"$ts" serve status
```

For automatic service startup at login, [install the per-user LaunchAgent](Supervision.md). Serve and the Swift process have independent lifetimes. A persistent route can survive logout, a crash or removal of the app. Before changing paths, reassigning the hostname or removing the service, revoke affected installations and forget their saved connections. Confirm the root route still belongs to Mr Review, then remove just that path. The [Mac update feed](MacUpdates/Hosting.md#remove-the-helper) can stay available on its own path while you replace the service.

```sh
"$ts" serve --https=443 --set-path=/ off
"$ts" serve status
```

Verify other routes survived. Stop the Swift process and restart with plain `./mr-review serve` to keep local pairing available. Removing a route alone does not revoke a credential. An unknown credential can mean the same hostname now points at a different checkout. Restore the original registration before retrying. The app keeps offline work unless the original service confirms revocation. A reset discards that confirmation, so clear old devices separately. Never reuse the DNS name for another service while clients still trust it.
