"""Install one verified set under the regions command's exclusive lock."""

import json
from pathlib import Path
import shutil
import sys
import tempfile

from . import release_format as fmt
from .release_format import require


def _targets(root, *, adopting):
    paths = {
        f"resources/{name}": root / "Sources/Resources" / name
        for name in fmt.BUNDLE_FILES
    }
    if adopting:
        paths["release"] = root / "Tools/source/release"
    return paths


def _check_destinations(root, targets):
    device = root.stat().st_dev
    for target in targets.values():
        for parent in target.parents:
            if parent == root:
                break
            fmt.directory(parent)
        require(
            target.parent.stat().st_dev == device,
            f"Different target filesystem: {target}",
        )
        if fmt.present(target):
            if target.name == "regions.json":
                fmt.regular(target)
            else:
                fmt.directory(target)
            require(
                target.stat().st_dev == device, f"Different target filesystem: {target}"
            )
            # A backup must never move a linked tree or a special file.
            fmt.digest(target)


def _prepare(root, candidate=None):
    from . import bundle

    targets = _targets(root, adopting=candidate is not None)
    _check_destinations(root, targets)
    journal = root / fmt.JOURNAL
    with tempfile.TemporaryDirectory(prefix=".region-stage-", dir=root) as work:
        stage = Path(work) / "install"
        stage.mkdir()
        release = root / "Tools/source/release"
        if candidate is not None:
            # A reviewer can edit the external candidate during adoption. Only
            # validate, build and install the exact bytes we copied here.
            fmt.directory(candidate)
            release = stage / "release"
            release.mkdir()
            for name in fmt.RELEASE_FILES:
                shutil.copyfile(fmt.regular(candidate / name), release / name)
        resources = stage / "resources"
        bundle.build(root, release, resources)
        if candidate is not None:
            try:
                bundle.compare(resources, candidate / "resources")
            except ValueError as error:
                raise ValueError(
                    f"{error}. Run ./regions north-america replay with the candidate lock and review a fresh candidate."
                ) from error
        inventory = {name: fmt.digest(stage / name) for name in targets}
        (stage / "inventory.json").write_text(json.dumps(inventory))
        require(
            not fmt.present(journal),
            f"Pending installation at {journal}. Run ./regions recover first.",
        )
        stage.rename(journal)


def generate(root):
    _prepare(root)
    recover(root)


def adopt(root, candidate):
    _prepare(root, candidate)
    recover(root)


def _saved_set(root, journal):
    fmt.directory(journal)
    manifest = journal / "inventory.json"
    inventory = fmt.read_json(manifest)
    release = journal / "release"
    targets = _targets(root, adopting=fmt.present(release))
    require(
        isinstance(inventory, dict) and inventory.keys() == targets.keys(),
        f"Invalid install inventory at {manifest}",
    )
    # Retirement removes the whole directory. Never discard an unrecognized
    # entry with it. Only interrupted attempts have disposable contents.
    for path in journal.iterdir():
        if path.name.startswith("apply-"):
            fmt.directory(path)
        else:
            require(
                path.name in ("resources", "release", "inventory.json"),
                f"Unexpected journal entry at {path}",
            )
    resources = fmt.directory(journal / "resources")
    for path in resources.iterdir():
        require(path.name in fmt.BUNDLE_FILES, f"Unexpected journal entry at {path}")
    fmt.directory(resources / "Regions")
    fmt.regular(resources / "regions.json")
    if "release" in targets:
        entries = {path.name for path in fmt.directory(release).iterdir()}
        require(entries == set(fmt.RELEASE_FILES), f"Incomplete release at {release}")
        for name in fmt.RELEASE_FILES:
            fmt.regular(release / name)
    for name in targets:
        require(
            fmt.digest(journal / name) == inventory[name],
            f"Damaged saved target {journal / name}",
        )
    _check_destinations(root, targets)
    return targets, inventory


def _replace(attempt, targets, inventory):
    # All incoming copies, including the last one, are ready before the first
    # rename. Each completed rename can be undone by reversing that move.
    moves = []
    try:
        for name, target in targets.items():
            incoming = attempt / target.name
            if fmt.present(target):
                backup = attempt / f"old-{target.name}"
                target.rename(backup)
                moves.append((target, backup))
            incoming.rename(target)
            moves.append((incoming, target))
        for name, target in targets.items():
            require(
                fmt.digest(target) == inventory[name],
                f"Incomplete installation at {target}",
            )
    except Exception as error:
        failures = []
        for original, moved in reversed(moves):
            try:
                moved.rename(original)
            except OSError as rollback:
                failures.append(f"{moved} to {original}: {rollback}")
        if failures:
            details = ", ".join(failures)
            raise RuntimeError(
                f"Installation failed ({error}). Rollback failed ({details}). Backups retained at {attempt}"
            ) from error
        raise


def recover(root):
    """Always start over from saved files. Prior attempts are never inputs."""
    journal = root / fmt.JOURNAL
    try:
        targets, inventory = _saved_set(root, journal)
        attempt = Path(tempfile.mkdtemp(prefix="apply-", dir=journal))
        for name, target in targets.items():
            saved = journal / name
            incoming = attempt / target.name
            if saved.is_dir():
                shutil.copytree(saved, incoming)
            else:
                shutil.copyfile(saved, incoming)
        _replace(attempt, targets, inventory)
        # This rename retires all attempts together. Until then, recovery can
        # repeat the same installation even if every target already matches.
        completed = Path(tempfile.mkdtemp(prefix=".region-installed-", dir=root))
        journal.rename(completed)
    except (ValueError, OSError, RuntimeError) as error:
        raise RuntimeError(
            f"{error}. Saved install at {journal}. Run ./regions recover after resolving the error."
        ) from error
    try:
        shutil.rmtree(completed)
    except OSError as error:
        print(
            f"Release installed. Remove completed installation {completed}: {error}",
            file=sys.stderr,
        )
