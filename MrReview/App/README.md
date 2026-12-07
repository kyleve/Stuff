# Mr Review app

Open the generated **MrReview** scheme in the Stuff workspace. See [local setup](../README.md) for the service, pairing and review links. The iOS simulator shares the Mac loopback interface. A physical phone cannot use that address to reach the Mac.

The same SwiftUI app runs on iPhone, iPad and Mac Catalyst. The workspace sets a Catalyst minimum of 27.0 for this app and its linked libraries so the always-on Mac can run it. The usual iOS deployment target still applies.

Without a signing team, use an iOS simulator. CI can compile Catalyst with `CODE_SIGNING_ALLOWED=NO`. To run Catalyst and save a pairing, run `./ide --no-open --team-id YOUR_TEAM_ID` and build with an Apple Development identity and a Mac Catalyst development profile for `com.stuff.mrreview`. Select the actual development Mac in Xcode. The profile must include that Mac and allow the app’s own Keychain group. A generic Mac build can sign successfully and still fail to launch if the device is absent from the profile. The iOS simulator uses its own Keychain.

Each scene owns its destination. Aggregate scene activity drives one regular [session](../MrReviewCore/README.md) through the [reader launch plan](../MrReviewUI/README.md). Use Connection to forget a Mac. This removes the local credential, cached reads, drafts and unsent work. Revoke a grant independently on the service.

In Debug, choose **Inspect on Next Launch**, quit and reopen to inspect a disposable summary of queued work or a synthetic service store. The Debug runtime checks earlier erase requests before opening either store. With the matching owner pairing it projects IDs, destinations, state and capture time into memory. No body, credential or live recovery path goes to Inspector. Erasing that copy or quitting leaves the original queue intact. No inspection copy survives a crash. The service fixture never attaches to a running installation. Use Inspector’s regular launch action to return. For a broken private format, confirm **Reset Local Data** and restart. The checkout survives.

Run `./test MrReviewTests` for app metadata and packaged credits. Exercise two windows in the installed Catalyst app. The shared test host has a single scene.
