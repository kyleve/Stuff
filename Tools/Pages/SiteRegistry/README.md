# Pages site registry

[publication_sites](Sources/sites.py) maps workspace names to their public directories using parsed package metadata. Pass `read_entry` to verify that each declared build entry point exists in the selected tree. See [site registration](../README.md#add-a-site) for the allowed commands and reserved mounts.

For validation, `validate_scripts` checks the workspace commands, `browser_projects` checks ordered Playwright projects, and `validation_files` supplies the configuration files the web worker uses. These readers accept manifest data without executing site code.
