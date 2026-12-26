# Shared tools

[FileTransaction](FileTransaction/README.md) coordinates Ruby filesystem replacements. [CircleCI](CircleCI/README.md) supplies the HTTP client and pipeline checks. These modules have different callers but share one test group.

Run `python3 -m Tools.Testing.tool_tests --group Shared` for both modules and the repository-level tests in [Tools/Tests](../Tests).
