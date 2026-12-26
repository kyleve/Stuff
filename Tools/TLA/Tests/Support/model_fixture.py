"""A complete model for checking discovery and review without running TLC."""

import json
from pathlib import Path


def write_model(root: Path, name: str) -> Path:
    directory = root / "Specifications/Where" / name
    directory.mkdir(parents=True, exist_ok=True)
    module = f"{name}.tla"
    (directory / module).write_text(f"---- MODULE {name} ----\n====\n")
    (directory / "Current.cfg").write_text("SPECIFICATION Spec\n")
    (directory / "manifest.json").write_text(
        json.dumps(
            {
                "source": "tla",
                "module": module,
                "cases": [
                    {"name": "current", "config": "Current.cfg", "expect": "pass"}
                ],
            }
        )
    )
    return directory
