# Ship a Mac update

The [reader PR](https://github.com/kyleve/Stuff/pull/714) adds the Sparkle dependency and Catalyst plug-in described here. On this branch the release tests use a disposable installation.

Use the [release command](Release.md) for regular updates on the mini. It stages a signed download, verifies it through the private route and checks the installed library when the service changes alongside the app. Follow the one-time signing instructions below first.

The mini publishes an Apple Development build for registered Apple silicon Macs on a private tailnet. The first time, download the numbered ZIP from the publisher, verify its SHA-256, quit Mr Review and replace the app in Applications. Keep the existing pairing. Launch the replacement from Applications and choose **Mr Review → Check for Updates…**. Sparkle can check periodically with permission. You choose when to install.

[Tuist’s Swift package manifest](../../../../../Tuist/Package.swift) declares Sparkle. Its [lockfile](../../../../../Tuist/Package.resolved) pins the release. The [app project](../../../../../Apps/Project.swift) builds an AppKit plug-in for Catalyst and embeds Sparkle inside it. CI loads the plug-in from the built app and checks the commands the host calls. iOS omits the entire plug-in. The plug-in also applies alternate Dock icons on Macs where UIKit can’t change the app icon. It waits for an update subscription before starting Sparkle, so the Dock picker also works in local builds without a feed.

Only published builds enable updates. The signed app supplies the feed address and public key. Changing the paired review server cannot redirect updates. The first download is development-signed and unnotarized. If Gatekeeper blocks it, verify the archive hash with the publisher before using [Apple’s per-app approval](https://support.apple.com/guide/mac-help/mh40617/mac).

## Profile a shipped build

Sparkle and InstallerKit both distribute optimized Debug builds, like Where. They pass `SWIFT_OPTIMIZATION_LEVEL=-O` and `GCC_OPTIMIZATION_LEVEL=s` when building the app and dependencies. Debug features and development signing stay enabled. Ordinary Xcode Debug builds keep their normal settings.

For new Mac builds the publisher keeps the app and updater plug-in dSYMs on the mini in `~/Library/Application Support/MrReviewUpdates/Symbols/<build>/<image UUID>/`, outside the downloads directory. It checks the arm64 UUID of each signed executable before staging the ZIP. A retry can produce a different binary under the same build number. Match the image UUID from the spindump or crash report with `xcrun dwarfdump --uuid PATH_TO_DSYM`. Keep this directory when clearing DerivedData.

## Prepare a publisher once

Follow the [laptop signing guide](../../App/README.md#build-for-the-laptop). Keep the same signing team, bundle ID and Keychain groups. The development profile must cover each destination. Use Developer ID and notarization before general distribution.

From a trusted checkout, generate the workspace. SwiftPM verifies the Sparkle archive and supplies both the framework and its matching signing tools. On a new channel, create a dedicated Keychain item once. For an existing channel, keep the original key.

```sh
./ide --no-open
Tuist/.build/artifacts/sparkle/Sparkle/bin/generate_keys --account com.stuff.mrreview
```

When upgrading Sparkle, update the package requirement, regenerate, run `./attribution` and commit the lockfile and plug-in report. The publisher checks the tool and embedded framework versions against the lockfile.

Keep a secure backup of the signing key in your password manager. Losing it or changing the feed address can require another manual install. Never put the key in Git or the downloads directory. Keychain may ask to allow Sparkle’s signing tools to access this item.

## Bootstrap a standalone Mac feed

The standalone publisher activates the feed immediately. Reserve it for initial hosting setup outside a coordinated release. From the root of the trusted source checkout, run the publisher. Substitute the team, mini hostname, next integer and plain-text notes. Publish deliberately when the matching service is ready. A PR push alone publishes nothing.

```sh
python3 Apple/Apps/MrReview/Tools/MacUpdates/publish.py --team YOUR_TEAM_ID \
  --url https://mini.example.ts.net/mr-review-updates/ \
  --build 2 --notes 'Adds review shortcuts. Works with service mr-review-0006.'
```

The number orders Mac downloads independently of the API version. The command regenerates the workspace, builds optimized Debug Catalyst, sets the feed and signing key, signs the app and verifies the original entitlements. The plug-in carries its own generated credits. Sparkle signs both the full archive and a single-release feed with embedded notes. The publisher verifies both signatures, installs the immutable ZIP and replaces the feed last. Keep older ZIPs available for downloads already in progress. To correct a bad release, publish a higher number. If the first publication crashes before writing any feed, move the confirmed unpublished ZIP aside and retry. If an established feed goes missing, restore its signed copy first. Never overwrite an existing numbered download.

For the first release, [configure private hosting](Hosting.md) for the output directory. After every release, read the feed over Tailscale, download the printed ZIP and compare its hash with the local file. Give first-time installers both the link and the hash. Test **Check for Updates…** from an older installed copy, install, reopen a paired plan and check again. A Mac update leaves the mini’s service, checkout and phone app alone.

Run `mise exec -- ruby Apple/Apps/MrReview/Tools/host_tests.rb` for publication and HTTP regression tests. They use fixtures without a real signing key. Exercise the signed path on a provisioned Mac whenever changing Sparkle, signing or packaging.
