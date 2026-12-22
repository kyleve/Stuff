# 07b · Register a fourth app

**Status** · `outline` · Depends on [07](07-app-requests.md) and [07a](07a-app-ownership.md).

A contributor adding a conventional app should be able to declare its targets, supply its identity and register for distribution without editing shared code. Prove that with a temporary fourth product. [US-01–03, US-05, R-13–15](README.md#requirements) and [X-01–05](README.md#not-required-and-explicitly-avoided) apply.

## Keep authorization on main

On December 22 the owner approved simplifying the [distribution registry](../../.github/installer-apps.json) and [signing descriptors](../../.github/installer-signing-apps.json) into one trusted record per stable ID. Infer the host directory, product paths, default scheme and configuration and signed bundle paths where validated. Preserve explicit identities, signed target lists, profile settings, artwork overrides, audience exceptions and enablement. Skip absent branch-only apps. Fail visibly if a required app is missing. Validate against actual generated settings. A directory never authorizes signing.

Use target resources to discover icons and common install and archive behavior. Keep existing entry points. Audit missing registrations and ownership without treating internal developer apps as distributable.

## Refinement trigger and resume point

After 07a, inventory Python, Ruby, website and live controller readers. Rehearse staged compatibility with the previous controller, historical registrations and branch-only sources before removing the old format. Compare generated settings, IPA validation, preview, artwork, channel identity and setup dry runs for existing apps and the temporary app. No production signing for fixtures.
