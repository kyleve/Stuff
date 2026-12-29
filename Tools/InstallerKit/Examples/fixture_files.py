"""Files available to the installer snapshot generator, including npm workspace metadata."""

import os
from pathlib import Path
import tempfile


# This is both the producer's read boundary and the native graph's input.
# The other npm workspaces supply package metadata, never their source trees.
INPUTS = (
    ".mise.toml",
    "package.json",
    "package-lock.json",
    "pyproject.toml",
    "uv.lock",
    "Tools/InstallerKit",
    "Tools/Web",
    "Tools/repository.py",
    "Tools/json_objects.py",
    "Web/InstallerKit",
)


def fixture_inputs(files):
    for name in files:
        parts = name.split("/")
        if (
            len(parts) == 3 and parts[0] == "Web" and parts[2] == "package.json"
        ) or any(name == path or name.startswith(path + "/") for path in INPUTS):
            yield name


def write_fixture(output, content):
    """Only replace a prior fixture once the complete new file is ready."""
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temporary:
        staged = Path(temporary) / output.name
        staged.write_bytes(content)
        os.replace(staged, output)
