# Signing

[The workflow](Sources/signing_workflow.rb) checks generated host and extension settings, runs Match and prepares the Gym archive.
[Profile validation](Sources/signing_profiles.py) checks the signed identities, team and entitlements and produces export settings.
Use [the signing command](../README.md#automated-signing-setup) for maintenance and archive requests.

For an unsigned check, run `mise exec -- ruby Tools/InstallerKit/Signing/Sources/signing_preflight.rb CONTROLLER GENERATED_SOURCE`.
Both arguments are checkout paths. The command reads registrations and queries Xcode for the generated scheme and build settings.
It does not import signing assets or validate a signed IPA.
