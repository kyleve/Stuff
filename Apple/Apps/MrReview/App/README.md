# Mr Review app

The same SwiftUI app runs on iPhone, iPad and Mac Catalyst. The laptop needs the signed app, macOS 27 or later and Tailscale. The mini owns the checkout, service and agent. See [service setup](../README.md) for private access.

## Open Settings

On a paired Mac, choose **Mr Review → Settings…** or press ⌘, to open a separate window. Choose it again to bring that window forward. The review stays open in its own window. On iPhone and iPad, tap the gear on Home or All reviews.

To check window restoration, quit with two readers and Settings open, then relaunch with window restoration enabled. Each reader should open independently. Press ⌘, twice and check that the same Settings window comes forward. [Window identity](../MrReviewUI/Sources/ReviewSceneContent.swift) keeps links routable even when macOS supplies no saved window value.

## Choose an icon

Dapper is the default. Choose **Settings → Appearance → App Icon** or open **More options** on the pairing screen for Original and Editor. The Light and Dark control previews each design. The system controls its appearance. Each installation keeps its own choice.

When macOS doesn’t offer alternate app icons, choose **Dock Icon** instead. Mr Review restores that choice each time it runs and follows the Mac’s appearance. Finder and the closed app keep Dapper. Select Dapper to restore the system icon.

## Install on iPhone or iPad

For the first install on a registered device, open [Mr Review on the install site](https://kyleve.github.io/Stuff/apps/mrreview/) in Safari. Choose the build you want and tap **Install**. If your installed version still opens the website for updates, get the new build there once.

For later updates, open **Settings → App Updates** in Mr Review. Check the installed channel or choose **Other Builds** to browse active PRs and retained builds. Select a build and tap its install button to bring up the iOS confirmation. You can also reach **App Updates** from the pairing screen’s **More options** menu and during launch recovery, even without a connection to the mini.

Connect Tailscale before pairing. Check the service and app use the same Mr Review API version. The Mac and phone can have different download numbers. For the switch from 0011, follow the [coordinated upgrade guide](../Tools/Upgrade0013.md). The install site is public. Keep the private service address and pairing codes off the site.

For publication, follow the [InstallerKit setup](../../../../Tools/InstallerKit/README.md#automated-signing-setup) from the trusted controller on main. Use app ID `mrreview`. The `installable` label also publishes other enabled apps on the same PR. Only the iOS development build uses the distribution profile and installer metadata. Mac updates continue through Sparkle.

## Install updates on Mac

For regular use, install a [private Mac release](../Tools/MacUpdates/README.md) once and use **Mr Review → Check for Updates…** while connected to Tailscale. If the menu item is missing in an older build, open **Connection → About Mr Review → Check for Updates…**. Replace an older manual build in Applications and keep its pairing. Ordinary Catalyst builds compile and embed the updater. Only a published build has a trusted feed and shows the update command. iOS omits the plug-in entirely.

## Build for the laptop

Use a trusted development Mac. Install the [repository tools](../../../../README.md), sign in to the development team and use an Apple Development identity. Its Mac Catalyst development profile must allow `com.stuff.mrreview`, the app’s own Keychain group and the **laptop’s provisioning UDID**. A successful build on the mini alone tells you nothing about laptop coverage.

From the checkout root, substitute your team ID. The commands use an existing profile and write the app and transfer archive outside Git.

```sh
./ide --no-open
build=$(mktemp -d)
xcodebuild -workspace StuffApps.xcworkspace -scheme MrReview -configuration Debug \
  -destination 'platform=macOS,variant=Mac Catalyst,arch=arm64' \
  -derivedDataPath "$build" DEVELOPMENT_TEAM=YOUR_TEAM_ID build
app="$build/Build/Products/Debug-maccatalyst/MrReview.app"
codesign --verify --deep --strict "$app"
ditto -c -k --sequesterRsrc --keepParent "$app" "$build/MrReview.zip"
echo "$build/MrReview.zip"
```

Transfer the ZIP privately, expand it on the laptop and check the exact device before installing. In the directory containing the expanded app, run the following commands. The last command should print the laptop’s provisioning UDID. If it finds no match, register that device on the development team, refresh the build Mac’s Catalyst profile and rebuild.

```sh
codesign --verify --deep --strict MrReview.app
udid=$(system_profiler SPHardwareDataType -json | plutil -extract SPHardwareDataType.0.provisioning_UDID raw -o - -)
security cms -D -i MrReview.app/Contents/embedded.provisionprofile | \
  plutil -extract ProvisionedDevices xml1 -o - - | grep -Fi "$udid"
```

Move the app into Applications. On updates, first save unsynced work, quit the old app and replace it in place. If the API changes, coordinate with the mini and phone. Keep using the installed 0011 set until the owner schedules the [first switch](../Tools/Upgrade0013.md). That switch needs one final pairing. Preserve unsent work and choose **Forget Mac** in the old app before replacing it. Retire the old grant on the mini. Quit and reopen if prompted. Pair with the fresh installation. Later compatible releases keep the credential.

## Connect and check the installation

Run `./mr-review pair` on the mini. Compare the address in the app with the terminal, name the laptop and enter the six-digit code. **Pair as Owner** gives this installation full access to current and future reviews. Open a plan, quit and relaunch to verify that Keychain restoration works. Test a review link with the app closed, then open another plan in a second window.

For same-machine development, use `./mr-review pair --local` and copy the whole address including its certificate fingerprint. The iOS simulator shares the Mac’s loopback interface and has its own Keychain. A physical phone needs the private network route. CI can compile Catalyst with `CODE_SIGNING_ALLOWED=NO`.

## Recovery and inspection

Each scene owns its destination. Aggregate scene activity drives one regular [session](../MrReviewCore/README.md) through the [reader launch plan](../MrReviewUI/README.md). Open **Settings → Connection → Forget Mac** to remove the pairing. This removes the local credential, cached reads, drafts and unsent work. Use `./mr-review devices` and `./mr-review revoke ID` on the mini to retire the device. If the pairing reply was lost or Keychain failed, revoke any unused entry before requesting another code.

In Debug, choose **Settings → Data & Recovery → Inspect on Next Launch**, quit and reopen to inspect a disposable summary of queued work or a synthetic service store. The Debug runtime checks earlier erase requests before opening either store. With the matching owner pairing it projects IDs, destinations, state and capture time into memory. No body, credential or live recovery path goes to Inspector. Erasing that copy or quitting leaves the original queue intact. No inspection copy survives a crash. The service fixture never attaches to a running installation. Use Inspector’s regular launch action to return. For an ordinary reset, copy anything important from **Settings → Saved Text**. Choose **Settings → Data & Recovery → Reset Review Data** and restart. Pairing remains in Keychain. Inspect **Settings → Saved Text → Recovered text** and the original destinations before sending again. Pending work never transfers automatically across a reset.

If the store cannot open, first retry with the device unlocked. Back up unreadable work or use the previous app to copy it. The launch failure reset explicitly discards even unreadable private data and keeps a valid pairing. **Forget Mac** also erases the credential. Neither changes the checkout.

Run `./test MrReviewTests` for app metadata and packaged credits. Exercise two windows in the installed Catalyst app. The shared test host has a single scene.
