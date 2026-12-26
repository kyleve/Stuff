# Model selection and manifests

[affected_models](Sources/tla_selection.py) compares complete concerns in a checkout or pinned tree. [parse_manifest](Sources/tla_manifest.py) validates the decoded case definitions shared by selection and execution. `validate_models` also checks filenames, file modes and the presence of each selected module and config.

Use `./tla-check --list` to inspect the local inventory without launching TLC.
