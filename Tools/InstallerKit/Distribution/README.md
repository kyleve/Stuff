# Distribution

Use `./install --app ID` for local installation and `./signing` for setup, maintenance and archive requests.
The [signing dispatcher](Sources/signing_command.rb) sends setup to the registration and grant checks and the remaining operations to Fastlane.

[Distribution planning](Sources/installer_distribution.py) checks requests, selects archives and verifies their identity before publication.
[Archive dependencies](Sources/installer_dependencies.py) read the native graph once per trusted head and compare each signed target with both the previous push and last release.
[Catalog publication](Sources/installer_update_feed.py) merges updates with retries and requests a Pages deployment.
`GitHubUpdateFeed.load_for_deployment()` supplies the authenticated read for [Pages](../../Pages/README.md).

See the [publication contract](../README.md#publication-contract) for the workflow, release metadata and recovery behavior.
