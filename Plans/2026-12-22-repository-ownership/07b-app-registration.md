# 07b · Register a fourth app

**Status** · `complete` · Depends on [07](07-app-requests.md) and [07a](07a-app-ownership.md).

A contributor adding a conventional app should be able to declare its targets, supply its identity and register for distribution without editing shared code. Prove that with a temporary fourth product. [US-01–03, US-05, R-13–15](README.md#requirements) and [X-01–05](README.md#not-required-and-explicitly-avoided) apply.

## Keep authorization on main

On December 22 the owner approved simplifying the [distribution registry](../../.github/installer-apps.json) and [signing descriptors](https://github.com/kyleve/Stuff/blob/9ecbb93ff745058c5b45d60bb8b118105c04e0aa/.github/installer-signing-apps.json) into one trusted record per stable ID. Infer the host directory, product paths, default scheme and configuration and signed bundle paths where validated. Preserve explicit identities, signed target lists, profile settings, artwork overrides, audience exceptions and enablement. Skip absent branch-only apps. Fail visibly if a required app is missing. Validate against actual generated settings. A directory never authorizes signing.

Use target resources to discover icons and common install and archive behavior. Keep existing entry points. Audit missing registrations and ownership without treating internal developer apps as distributable.

## Verification and recovery

Rehearse staged compatibility with the previous controller, historical registrations and branch-only sources before removing the old format. Compare generated settings, IPA validation, preview, artwork, channel identity and setup dry runs for existing apps and the temporary app. No production signing for fixtures.

The trusted registration on main decides whether the source can be absent. For example, a missing Where host is an error. An optional Mr Review registration allows main to omit the app. A PR containing that host must still have an enabled registration and a matching request before the controller can publish it.

## Steps

1. At `9ecbb93ff`, two files describe every signed app. Make the [app registry](../../.github/installer-apps.json) authoritative. Share validation and derivation between Python and Ruby. Keep the trusted controller separate from the source being signed. Exercise the deployed two-file controller and proposed single-file controller against the same generated workspace. Require the full current registration before setup changes signing state. Document when older branches must refresh.
2. Extend the temporary fixture to include a conventional fourth app with a stable ID, host and test. Prove that it can be found, targeted, scoped, signed in a fake environment and displayed without any production credentials or bespoke routing. Reject duplicate identities, path escapes, missing required hosts and invalid signing settings. Preserve the site’s ability to read historical artwork.
3. Have `./icons` locate the app catalog from the target’s resources. Keep product-specific branding and development audiences explicit. Reuse common installation and archive commands under the existing launchers. Check public command help, dry runs and failures with fake devices and tools. Compare old and new derived product paths and signing settings for the three registrations.

From the root run `python3 -m Tools.Testing.tool_tests --group InstallerKit --group Icons`, the command fixtures, `./ide --no-open` and `mise exec -- ruby Tools/InstallerKit/signing_preflight.rb CONTROLLER SOURCE` with each trusted controller. Permission to sign still comes only from main’s registration and enablement. If the comparison fails, keep the previous reader until the discrepancy is resolved. Roll back registration and readers together, leaving published channels untouched.

## Outcome

[#814](https://github.com/kyleve/Stuff/pull/814) consolidated the three registrations in `2df619603`. In `a5831fa97`, [device installation](../../install) and [artwork discovery](../../Tools/Icons/Sources/app_catalog.py) started reading that registration and the app’s declared resources. Where retains its audience overrides and both launchers. Mr Review uses the default host directory after [#813](https://github.com/kyleve/Stuff/pull/813). Throw retains its explicit path until its sources move. Both remain optional on main.

The original and proposed registrations produced identical signed bundle paths, bundle identifiers, required metadata, schemes, configurations, targets and profile settings. With the regenerated workspace, the original controller on `0303266cd`, the new preflight against that controller and the proposed controller all accepted Where, WhereWidgets and WhereShareExtension. A server-only Mr Review directory cannot authorize a build. Historical site data remains readable without current signing fields.

The temporary fourth app exercised inferred defaults, scoped requests, Git source checks, archive, IPA validation and site presentation. The real workflow used fake Match, Gym, Xcode and security commands. Device tests used simulated devices. The asset fixtures covered one catalog, ambiguous catalogs and multiple Icon Composer packages. The independent reader check found its three packages. No production signing, device installation, live publication or label application occurred.

## Resume point

Delivered in [#814](https://github.com/kyleve/Stuff/pull/814) under the [07a–c revision](README.md#review-and-delivery). Refresh older setup branches after the trusted registration lands. The next app follows the [registration guide](../../Tools/InstallerKit/README.md) and supplies its targets, identity and profiles. No shared workflow edits are needed.
