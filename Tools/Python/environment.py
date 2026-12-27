"""Verify a prepared checkout without starting an installer or writing caches."""

from pathlib import Path
import sys

from Tools.repository import repository_root


def environment(root):
    directory = root / "Tools/Python/.venv"
    if directory.resolve() != directory:
        raise ValueError(f"Expected an unlinked checkout environment at {directory}")
    return directory


def verify(root):
    # Only the prepared interpreter needs TOML and third-party modules.
    import tomllib
    import yaml

    def read(path):
        with path.open("rb") as stream:
            return tomllib.load(stream)

    project = root / "Tools/Python"
    expected = read(root / ".mise.toml")["tools"]["python"]
    if Path(sys.prefix) != environment(root) or sys.version_info[:3] != tuple(
        map(int, expected.split("."))
    ):
        raise ValueError(f"Expected checkout Python {expected}")
    pins = read(project / "uv.lock")["package"]
    dependencies = read(project / "pyproject.toml")["project"]["dependencies"]
    if (
        not Path(yaml.__file__).resolve().is_relative_to(sys.prefix)
        or f"pyyaml=={yaml.__version__}" not in dependencies
        or [p["version"] for p in pins if p["name"] == "pyyaml"] != [yaml.__version__]
    ):
        raise ValueError("Expected the locked PyYAML in the checkout environment")
    # An intact version string alone does not prove the reader works.
    sample = "key: &value true\ncopy: *value"
    if yaml.load(sample, Loader=yaml.SafeLoader) != {
        "key": True,
        "copy": True,
    } or not any(
        isinstance(event, yaml.AliasEvent)
        for event in yaml.parse(sample, Loader=yaml.SafeLoader)
    ):
        raise ValueError("PyYAML failed to read a sample document")


if __name__ == "__main__":
    verify(repository_root(__file__))
