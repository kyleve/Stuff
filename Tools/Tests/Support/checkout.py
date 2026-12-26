"""Read production files in place or copy them into an isolated checkout."""

from pathlib import Path
import shutil

from Tools.repository import FIXTURE_INPUTS, fixture_inputs, repository_root


REPOSITORY = repository_root(__file__)


def _source(relative: str) -> Path:
    source = REPOSITORY / relative
    if source.resolve() != source or not source.is_relative_to(REPOSITORY):
        raise ValueError(f"Unsafe fixture input: {relative}")
    return source


def copy_input(root: Path, relative: str) -> None:
    source = _source(relative)
    destination = root / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)


def _paths(module: str) -> list[str]:
    manifest = Path(module).with_suffix(FIXTURE_INPUTS)
    return fixture_inputs(manifest.read_text(encoding="utf-8"))


def inputs(module: str) -> tuple[Path, ...]:
    """Resolve the files named by this test's adjacent input list."""
    return tuple(map(_source, _paths(module)))


def copy_inputs(module: str, root: Path) -> None:
    """Use the same list as selection, including for files without Python imports."""
    for relative in _paths(module):
        copy_input(root, relative)
