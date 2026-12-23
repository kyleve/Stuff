"""Copy production files into a fixture at their repository paths."""

from pathlib import Path
import shutil

from Tools.repository import FIXTURE_INPUTS, fixture_inputs, repository_root


REPOSITORY = repository_root(__file__)


def copy_input(root: Path, relative: str) -> None:
    source = REPOSITORY / relative
    if source.resolve() != source or not source.is_relative_to(REPOSITORY):
        raise ValueError(f"Unsafe fixture input: {relative}")
    destination = root / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)


def copy_inputs(module: str, root: Path) -> None:
    """Use the same list as selection, including for files without Python imports."""
    manifest = Path(module).with_suffix(FIXTURE_INPUTS)
    for path in fixture_inputs(manifest.read_text(encoding="utf-8")):
        copy_input(root, path)
