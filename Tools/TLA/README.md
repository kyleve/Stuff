# TLA+ checking

Use `./tla-check --list` to validate and list [specifications](../../Specifications/Where/README.md). Run `./tla-check -- NAME` to check one concern or `./tla-check` for all of them. The first run downloads the pinned tools.

[Manifest](Manifest/README.md) validates inputs before setup. The [runner](Sources/tla_check.py) copies the concern into an isolated run directory, translates PlusCal there and checks each expected outcome. Each run keeps a summary and logs under `.build/tla/runs/`.
