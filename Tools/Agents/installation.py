"""Fetch one revision and publish one validated skill with its checkout metadata."""

from contextlib import contextmanager
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

from Tools.Agents import compatibility
from Tools.Agents.skills import (
    IGNORE,
    MANIFEST,
    SKILLS,
    InvalidSkill,
    entries,
    validate_name,
    validate_external_paths,
)
from Tools.file_transaction import Remove, Replace, apply


@contextmanager
def checkout(repository, revision):
    with TemporaryDirectory() as directory:
        source = Path(directory)

        def git(*args):
            return subprocess.run(
                ["git", "-c", "core.hooksPath=/dev/null", *args],
                cwd=source,
                capture_output=True,
                text=True,
                check=True,
            ).stdout.strip()

        try:
            git("init", "-q")
            git(
                "fetch",
                "--quiet",
                "--depth",
                "1",
                f"https://github.com/{repository}.git",
                revision,
            )
            git("checkout", "-q", "--detach", "FETCH_HEAD")
            sha = git("rev-parse", "HEAD")
        except subprocess.CalledProcessError as error:
            raise ValueError(
                f"Failed to fetch {repository}@{revision}: {error.stderr.strip()}"
            ) from error
        yield source, sha


def select(source, repository, name):
    choices = sorted(
        path.name
        for path in source.iterdir()
        if not path.is_symlink() and (path / "SKILL.md").is_file()
    )
    if name is not None:
        if name not in choices:
            raise ValueError(
                f"Skill '{name}' not found in {repository}. Available: {', '.join(choices)}"
            )
        return name
    if not choices:
        raise ValueError(f"No skills found in {repository}")
    if len(choices) > 1:
        raise ValueError(
            f"Multiple skills in {repository}: {', '.join(choices)}\n"
            f"Specify one: ./sync-agents --add https://github.com/{repository} <name>"
        )
    validate_name(choices[0])
    return choices[0]


def copy_package(source, pin, candidate):
    for component in pin["path"].split("/"):
        source = source / component
        if source.is_symlink() or not source.is_dir():
            raise InvalidSkill(f"expected an unlinked skill directory: {source}")
    directories = []
    for path in entries(source, pin.get("exclude", ())):
        target = candidate / path.relative_to(source)
        if path.is_dir():
            target.mkdir()
            directories.append((path, target))
        else:
            shutil.copy2(path, target)
    for path, target in reversed(directories):
        shutil.copymode(path, target)


def ignore_change(root, pins, stage):
    target = root / IGNORE
    if not pins:
        return Remove(target) if target.exists() else None
    content = "# External skills — fetched via ./sync-agents --install\n"
    content += "".join(f"/{name}/\n" for name in sorted(pins))
    if target.exists() and target.read_bytes() == content.encode():
        return None
    staged = stage / IGNORE.name
    staged.write_text(content, encoding="utf-8")
    return Replace(target, staged)


class Installer:
    def __init__(self, root, pins):
        self.root = root
        self.pins = pins
        self.changed = set()

    def check_ownership(self, name):
        validate_external_paths(self.root, [name])
        if name not in self.pins and (self.root / SKILLS / name).exists():
            raise ValueError(f"{name}: refusing to replace a repo-owned skill")

    def add(self, repository, name):
        with checkout(repository, "HEAD") as (source, sha):
            name = select(source, repository, name)
            self.check_ownership(name)
            self._install(source, name, {"path": name, "repo": repository, "ref": sha})
            print(f"Added {name} from {repository}@{sha[:8]}")

    def refresh(self, *, update):
        from Tools.Agents.metadata import validate_installation

        if not self.pins:
            print(
                "No external skills to update."
                if update
                else "No external skills in manifest."
            )
        for name, pin in self.pins.items():
            destination = self.root / SKILLS / name
            valid = False
            if destination.exists():
                try:
                    validate_installation(destination, name, pin)
                    valid = True
                except InvalidSkill:
                    pass
            if valid and not update:
                continue
            repository = pin["repo"]
            revision = "HEAD" if update else pin["ref"]
            with checkout(repository, revision) as (source, sha):
                if valid and sha == pin["ref"]:
                    print(f"{name} already at {sha[:8]}")
                    continue
                if update:
                    self._install(source, name, {**pin, "ref": sha})
                    print(f"Updated {name} from {repository}@{sha[:8]}")
                else:
                    self._install(source, name, pin)
                    print(f"Installed {name} from {repository}@{revision}")

    def _install(self, source, name, pin):
        from Tools.Agents.metadata import validate_installation

        destination = self.root / SKILLS / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        with TemporaryDirectory(
            prefix=".skill-stage-", dir=destination.parent
        ) as stage:
            stage = Path(stage)
            candidate = stage / name
            try:
                copy_package(source, pin, candidate)
                validate_installation(candidate, name, pin)
            except InvalidSkill as error:
                raise InvalidSkill(
                    f"Cannot install {name} from {pin['repo']}@{pin['ref']}: {error}"
                ) from error
            pins = {**self.pins, name: pin}
            changes = [Replace(destination, candidate)]
            if pins != self.pins:
                manifest = stage / MANIFEST.name
                manifest.write_text(
                    json.dumps(pins, indent=2, ensure_ascii=False) + "\n",
                    encoding="utf-8",
                )
                changes.append(Replace(self.root / MANIFEST, manifest))
            self._commit(stage, pins, changes)
            self.pins = pins
        # Each completed skill must be usable even if the next fetch fails.
        links = compatibility.inspect_links(self.root)
        compatibility.publish(self.root, links, defer=links.missing - {name})

    def sync_ignore(self):
        if not self.pins and not (self.root / IGNORE).exists():
            return
        directory = self.root / SKILLS
        directory.mkdir(parents=True, exist_ok=True)
        with TemporaryDirectory(prefix=".skill-stage-", dir=directory) as stage:
            self._commit(Path(stage), self.pins, [])

    def _commit(self, stage, pins, changes):
        ignore = ignore_change(self.root, pins, stage)
        if ignore:
            changes.append(ignore)
        if not changes:
            return
        apply(changes, dry_run=False)
        self.changed.update(
            change.target.relative_to(self.root)
            for change in changes
            if change.target in (self.root / MANIFEST, self.root / IGNORE)
        )
        if ignore:
            print("Removed" if isinstance(ignore, Remove) else "Updated", ignore.target)

    def stage_metadata(self):
        if self.changed:
            names = sorted(map(str, self.changed))
            try:
                subprocess.run(
                    ["git", "add", "-A", "--", *names], cwd=self.root, check=True
                )
            except (OSError, subprocess.CalledProcessError) as error:
                raise ValueError(
                    "Files changed but Git staging failed. Inspect them, then run "
                    f"git add -A -- {' '.join(names)}"
                ) from error
