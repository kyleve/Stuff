"""Keep one icon manifest and its two Xcode catalogs consistent."""

from contextlib import contextmanager
from dataclasses import dataclass
import json
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile

from Tools import file_transaction, process_group
from Tools.file_transaction import Remove, Replace
from Tools.identifiers import caseless_key
from Tools.json_objects import decode_object
from Tools.png import validate_png


# The largest preview in the picker is 280 points at 3x.
PREVIEW_PIXELS = 840
APP_PIXELS = 1024
FIELDS = ("id", "displayName", "assetName", "previewImageName")
APPEARANCES = {
    "": [],
    "dark": [{"appearance": "luminosity", "value": "dark"}],
    "tinted": [{"appearance": "luminosity", "value": "tinted"}],
}


def _validate_manifest(data):
    if not isinstance(data.get("icons"), list):
        raise ValueError("Expected an icons array in the manifest.")
    seen = {key: set() for key in FIELDS}
    for index, icon in enumerate(data["icons"], start=1):
        for key in FIELDS:
            value = icon.get(key) if isinstance(icon, dict) else None
            if (
                not isinstance(value, str)
                or not value.strip()
                or not value.isprintable()
            ):
                raise ValueError(f"Missing or invalid {key} on icon {index}.")
            if key in ("assetName", "previewImageName") and not re.fullmatch(
                r"[A-Za-z][A-Za-z0-9]*", value
            ):
                raise ValueError(f"Unsafe {key} on icon {index}.")
            # Swift String identity also treats canonically equivalent IDs as one selection.
            identity = caseless_key(value)
            if identity in seen[key]:
                raise ValueError(f"Duplicate icon {key} {value!r}.")
            seen[key].add(identity)


def _pascal_case(value):
    return "".join(
        part[0].upper() + part[1:] for part in re.findall(r"[A-Za-z0-9]+", value)
    )


def _new_entry(image, name, identifier):
    name = name if name is not None else _pascal_case(image.stem)
    if identifier is None:
        identifier = re.sub(r"[^a-z0-9]", "", name.lower())
    if not name or not identifier:
        raise ValueError("Supply --name and --id for this artwork.")
    asset = "AppIcon" + _pascal_case(name)
    if identifier.casefold() == "classic" or asset == "AppIcon":
        raise ValueError("The Classic icon is reserved.")
    return {
        "id": identifier,
        "displayName": name,
        "assetName": asset,
        "previewImageName": asset,
    }


def _match(icons, requested, primaries):
    wanted = caseless_key(requested)
    matches = [
        icon
        for icon in icons
        if any(
            wanted == caseless_key(icon[key])
            for key in ("id", "displayName", "assetName")
        )
    ]
    if not matches:
        raise ValueError(f"No icon matches {requested!r}. Try ./icons --list.")
    if len(matches) != 1:
        raise ValueError(
            f"Ambiguous icon {requested!r}. Use a unique ID or asset name."
        )
    icon = matches[0]
    asset = icon["assetName"]
    if icon["id"].casefold() == "classic" or asset.casefold() == "appicon":
        raise ValueError("The Classic icon cannot be removed.")
    if not primaries or asset.casefold() in {name.casefold() for name in primaries}:
        raise ValueError(
            f"Cannot remove {asset}. Check the configured primary icons first."
        )
    return icon


def _write_json(path, data):
    # Match Xcode's whitespace and preserve fields that the picker does not read.
    text = json.dumps(
        data, indent=2, ensure_ascii=False, allow_nan=False, separators=(",", " : ")
    )
    path.write_text(text + "\n", encoding="utf-8")
    if json.loads(path.read_bytes()) != data:
        raise ValueError(f"Staged {path.name} does not match the intended change.")


@contextmanager
def _staging(parent, dry_run):
    stage = Path(tempfile.mkdtemp(prefix=".icons-stage-", dir=parent))
    try:
        yield stage
    except process_group.UnconfirmedStop:
        print(
            f"Could not confirm the resizer stopped. Inspect {stage}.", file=sys.stderr
        )
        raise
    except BaseException:
        try:
            shutil.rmtree(stage)
        except BaseException as error:
            # A second interrupt during cleanup must not hide the path to
            # a saved original or the status of an installed replacement.
            print(f"Could not clean up staging at {stage}: {error}", file=sys.stderr)
        raise
    else:
        try:
            shutil.rmtree(stage)
        except (KeyboardInterrupt, process_group.Interrupted) as error:
            print(f"Staging cleanup interrupted. Inspect {stage}.", file=sys.stderr)
            if dry_run:
                raise
            number = (
                error.number
                if isinstance(error, process_group.Interrupted)
                else signal.SIGINT
            )
            raise file_transaction.InterruptedAfterCommit(number) from error
        except (OSError, RecursionError) as error:
            if dry_run:
                raise
            raise file_transaction.CleanupError(
                f"Changes installed. Remove staging at {stage}: {error}"
            ) from error


def _write_set(directory, images, *, preview):
    directory.mkdir()
    contents = []
    pixels = PREVIEW_PIXELS if preview else APP_PIXELS
    for variant, source in images.items():
        suffix = "-" + variant.capitalize() if variant else ""
        path = directory / f"{directory.stem}{suffix}.png"
        entry = {}
        if variant:
            entry["appearances"] = APPEARANCES[variant]
        entry.update(filename=path.name, idiom="universal")
        if preview:
            process_group.run(
                ["sips", "-Z", str(pixels), source, "--out", path],
                stdout=subprocess.DEVNULL,
                check=True,
            )
        else:
            entry.update(platform="ios", size=f"{pixels}x{pixels}")
            shutil.copyfile(source, path)
        validate_png(path, pixels, pixels)
        contents.append(entry)
    _write_json(
        directory / "Contents.json",
        {"images": contents, "info": {"author": "xcode", "version": 1}},
    )


def _require_directory(path):
    if not path.is_dir() or path.resolve(strict=True) != path:
        raise ValueError(f"Expected an unlinked icon directory at {path}.")


def _read_manifest(path):
    if not path.is_file() or path.resolve(strict=True) != path:
        raise ValueError(f"Expected an unlinked icon manifest at {path}.")
    return decode_object(path.read_bytes())


def _preview_sources(app):
    # A missing file for a declared dark appearance must stop the refresh.
    # Guessing from the directory would silently delete the last good preview.
    images = _read_manifest(app / "Contents.json").get("images")
    if not isinstance(images, list):
        raise ValueError(f"Expected an images array in {app.name}.")
    sources = {}
    for image in images:
        name = image.get("filename") if isinstance(image, dict) else None
        if (
            not isinstance(name, str)
            or Path(name).name != name
            or not name.endswith(".png")
        ):
            raise ValueError(f"Invalid app image filename in {app.name}.")
        appearance = image.get("appearances", [])
        variant = next((v for v, a in APPEARANCES.items() if a == appearance), None)
        if variant is None or variant in sources:
            raise ValueError(f"Unknown or repeated appearance in {app.name}.")
        sources[variant] = app / name
    if "" not in sources:
        raise ValueError(f"Missing light appearance in {app.name}.")
    return {v: sources[v] for v in ("", "dark") if v in sources}


def _validate_app_images(images):
    for source in images.values():
        validate_png(source, APP_PIXELS, APP_PIXELS)


@dataclass(frozen=True)
class Catalog:
    app: Path
    previews: Path
    manifest: Path

    def _load(self):
        data = _read_manifest(self.manifest)
        _validate_manifest(data)
        return data

    def entries(self):
        return self._load()["icons"]

    def _paths(self, icon):
        _require_directory(self.app)
        _require_directory(self.previews)
        return (
            self.app / f"{icon['assetName']}.appiconset",
            self.previews / f"{icon['previewImageName']}.imageset",
        )

    def _manifest_change(self, stage, data):
        staged = stage / self.manifest.name
        _write_json(staged, data)
        return Replace(self.manifest, staged)

    def add(
        self, light, *, name=None, identifier=None, dark=None, tinted=None, dry_run
    ):
        icon = _new_entry(light, name, identifier)
        data = self._load()
        data["icons"].append(icon)
        _validate_manifest(data)
        app, preview = self._paths(icon)
        for path in (app, preview):
            if path.exists() or path.is_symlink():
                raise ValueError(f"Icon destination already exists: {path}")
        images = {"": light}
        if dark is not None:
            images["dark"] = dark
        if tinted is not None:
            images["tinted"] = tinted
        _validate_app_images(images)
        with _staging(self.manifest.parent, dry_run) as stage:
            staged_app = stage / app.name
            staged_preview = stage / preview.name
            _write_set(staged_app, images, preview=False)
            _write_set(staged_preview, _preview_sources(staged_app), preview=True)
            file_transaction.apply(
                [
                    Replace(app, staged_app),
                    Replace(preview, staged_preview),
                    self._manifest_change(stage, data),
                ],
                dry_run=dry_run,
            )
        return icon

    def remove(self, requested, *, primaries, dry_run):
        data = self._load()
        icon = _match(data["icons"], requested, primaries)
        app, preview = self._paths(icon)
        _require_directory(app)
        _require_directory(preview)
        data["icons"].remove(icon)
        with _staging(self.manifest.parent, dry_run) as stage:
            file_transaction.apply(
                [Remove(app), Remove(preview), self._manifest_change(stage, data)],
                dry_run=dry_run,
            )
        return icon

    def refresh(self, *, dry_run):
        icons = self.entries()
        changes = []
        with _staging(self.manifest.parent, dry_run) as stage:
            for icon in icons:
                app, preview = self._paths(icon)
                if preview.exists() or preview.is_symlink():
                    _require_directory(preview)
                staged = stage / preview.name
                sources = _preview_sources(app)
                _validate_app_images(sources)
                _write_set(staged, sources, preview=True)
                changes.append(Replace(preview, staged))
            file_transaction.apply(changes, dry_run=dry_run)
        return len(icons)
