# Ship a Mac update

The mini publishes an Apple Development build for registered Apple silicon Macs on a private tailnet. The first time, download the numbered ZIP from the publisher, verify its SHA-256, quit Mr Review and replace the app in Applications. Keep the existing pairing. Launch the replacement from Applications and choose **Mr Review → Check for Updates…**. Sparkle can check periodically with permission. You choose when to install.

Only the packaged Mac app contains [Sparkle](https://sparkle-project.org/documentation/programmatic-setup/). Catalyst loads a small AppKit bundle from the signed app. Ordinary Xcode runs and iOS builds keep their existing behavior. The app trusts the feed address and public key embedded when it was signed. Changing the paired review server cannot redirect updates.

## Prepare a publisher once

Follow the [laptop signing guide](../../App/README.md#build-for-the-laptop). Keep the same signing team, bundle ID and Keychain groups. The development profile must cover each destination. These private builds are unnotarized. Use Developer ID and notarization before general distribution.

On the trusted build Mac, install the [official Sparkle release](https://github.com/sparkle-project/Sparkle/releases/tag/2.10.1) outside the checkout. Stop if verification fails.

```sh
set -e
umask 077
root="$HOME/Library/Application Support/MrReviewUpdates"
sdk="$root/Sparkle-2.10.1"
mkdir -p "$sdk"
archive=$(mktemp)
curl -fLsS https://github.com/sparkle-project/Sparkle/releases/download/2.10.1/Sparkle-2.10.1.tar.xz -o "$archive"
echo "1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27  $archive" | shasum -a 256 -c -
tar xf "$archive" -C "$sdk"
"$sdk/bin/generate_keys" --account com.stuff.mrreview
```

Keep a secure backup of the signing key in your password manager. Losing it or changing the feed address can require another manual install. Never put the key in Git or the downloads directory. Keychain may ask to allow Sparkle’s signing tools to access this item.

## Publish each release

From the root of the trusted source checkout, regenerate the project and run the publisher. Substitute the team, mini hostname, next integer and plain-text notes. Publish deliberately when the matching service is ready. A PR push alone publishes nothing.

```sh
./ide --no-open
python3 MrReview/Tools/MacUpdates/publish.py --team YOUR_TEAM_ID \
  --url https://mini.example.ts.net/mr-review-updates/ \
  --build 2 --notes 'Adds review shortcuts. Works with service mr-review-0006.'
```

The number orders Mac downloads independently of the shared API build ID. The command builds Debug Catalyst, adds Sparkle and its complete license to the packaged credits, signs the app and verifies the original entitlements. Sparkle signs both the full archive and a single-release feed with embedded notes. The publisher verifies both signatures, installs the immutable ZIP and replaces the feed last. Keep older ZIPs available for downloads already in progress. To correct a bad release, publish a higher number. If the first publication crashes before writing any feed, move the confirmed unpublished ZIP aside and retry. If an established feed goes missing, restore its signed copy first. Never overwrite an existing numbered download.

For the first release, [configure private hosting](Hosting.md) for the output directory. After every release, read the feed over Tailscale, download the printed ZIP and compare its hash with the local file. Give first-time installers both the link and the hash. Test **Check for Updates…** from an older installed copy, install, reopen a paired plan and check again. A Mac update leaves the mini’s service, checkout and phone app alone.

Run `./test MrReviewHostTests` for publication and HTTP regression tests. They use fixtures without a real signing key. Exercise the signed path on a provisioned Mac whenever changing Sparkle, signing or packaging.
