"""Schema and filesystem validation for generated Flyover atlases."""

from __future__ import annotations

from html.parser import HTMLParser
import json
import os
import stat
from dataclasses import dataclass, replace
from pathlib import Path, PurePosixPath


from Tools.Flyover.flyover_schema import validate_manifest
from Tools.Flyover.flyover_schema_values import FlyoverArtifactError
from Tools.Flyover.flyover_images import image_files
from Tools.Flyover.flyover_png import validate_png


MARKER_CONTENT = "schemaVersion=1"


@dataclass(frozen=True)
class FlyoverArtifact:
    root: Path
    allowed_paths: frozenset[str]
    root_device: int
    root_inode: int
    manifest: dict


def validate_capture(
    directory: Path,
    *,
    require_marker: bool = True,
) -> FlyoverArtifact:
    """Validate the native manifest and all its images, independent of the viewer."""
    root = directory
    try:
        root_status = os.lstat(root)
    except FileNotFoundError:
        raise FlyoverArtifactError(
            f"no generated atlas exists at {root}. Run ./flyover export first."
        ) from None
    except OSError as error:
        raise FlyoverArtifactError(
            f"could not inspect the atlas path {root}: {error}"
        ) from error
    if stat.S_ISLNK(root_status.st_mode):
        raise FlyoverArtifactError(f"the atlas directory is a symbolic link: {root}")
    if not stat.S_ISDIR(root_status.st_mode):
        raise FlyoverArtifactError(f"the atlas path is not a directory: {root}")

    symbolic_link = next((path for path in root.rglob("*") if path.is_symlink()), None)
    if symbolic_link is not None:
        relative = symbolic_link.relative_to(root)
        raise FlyoverArtifactError(f"the atlas contains a symbolic link: {relative}")

    marker = root / ".flyover-generated"
    if require_marker:
        if not marker.is_file():
            raise FlyoverArtifactError(
                f"the directory is not a generated Flyover atlas: {root}"
            )
        try:
            marker_content = marker.read_text(encoding="utf-8").strip()
        except (OSError, UnicodeError) as error:
            raise FlyoverArtifactError(f"could not read {marker}: {error}") from error
        if marker_content != MARKER_CONTENT:
            raise FlyoverArtifactError(
                f"the generated marker is unsupported: {marker_content or 'empty'}"
            )

    manifest_path = root / "manifest.json"
    if not manifest_path.is_file():
        raise FlyoverArtifactError("the generated atlas is missing manifest.json")
    try:
        manifest_data = manifest_path.read_bytes()
        manifest = json.loads(manifest_data)
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        raise FlyoverArtifactError(f"could not read manifest.json: {error}") from error
    validate_manifest(manifest)

    paths = set()
    for image in manifest["images"]:
        for record, field, width, height in image_files(image):
            relative = record[field]
            path = root / relative
            if not path.is_file():
                kind = "image" if relative == image["relativePath"] else "thumbnail"
                raise FlyoverArtifactError(
                    f"the manifest {kind} is missing: {relative}"
                )
            validate_png(path, width, height)
            paths.add(relative)
    actual = {
        path.relative_to(root).as_posix()
        for path in (root / "images").rglob("*.png")
        if path.is_file()
    }
    if actual != paths:
        raise FlyoverArtifactError(
            f"the image files do not match the manifest ({len(paths)} declared, {len(actual)} found)"
        )
    return FlyoverArtifact(
        root,
        frozenset({"manifest.json", *paths}),
        root_status.st_dev,
        root_status.st_ino,
        manifest,
    )


def require_exact_files(artifact: FlyoverArtifact) -> None:
    """Private staging and transport must contain only the checked inventory."""
    files = set()
    for path in artifact.root.rglob("*"):
        status = path.lstat()
        if stat.S_ISDIR(status.st_mode):
            continue
        if not stat.S_ISREG(status.st_mode) or status.st_nlink != 1:
            raise FlyoverArtifactError("expected unlinked regular files")
        files.add(path.relative_to(artifact.root).as_posix())
    if files != artifact.allowed_paths:
        raise FlyoverArtifactError("files do not match the Flyover inventory")


def validate_recording(
    root: Path, *, app_id: str, commit: str, dirty: bool, profiles: tuple[str, ...]
) -> FlyoverArtifact:
    """New recordings require thumbnails. The v1 preview reader still permits omission."""
    capture = validate_capture(root, require_marker=False)
    manifest = capture.manifest
    if manifest["application"]["id"] != app_id:
        raise FlyoverArtifactError(
            "Captured application does not match the selected app"
        )
    if manifest["build"]["commit"] != commit or manifest["build"]["dirty"] is not dirty:
        raise FlyoverArtifactError(
            "Flyover capture does not match the requested checkout"
        )
    if tuple(profile["id"] for profile in manifest["profiles"]) != profiles:
        raise FlyoverArtifactError(
            "Flyover capture does not match the requested profiles"
        )
    if any("thumbnailRelativePath" not in image for image in manifest["images"]):
        raise FlyoverArtifactError(
            "New Flyover captures require a thumbnail for every image"
        )
    require_exact_files(capture)
    return capture


class _ViewerLinks(HTMLParser):
    """A build can omit a linked file from both the directory and the inventory."""

    def __init__(self, assets: set[str]):
        super().__init__()
        self.assets = assets
        self.has_script = False

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if tag == "script" and "src" in attributes:
            reference = attributes["src"]
            suffix = ".js"
            self.has_script = True
        elif tag == "link" and attributes.get("rel") == "stylesheet":
            reference = attributes.get("href")
            suffix = ".css"
        else:
            return
        if (
            not reference
            or not reference.endswith(suffix)
            or reference.removeprefix("./") not in self.assets
        ):
            raise FlyoverArtifactError(f"invalid or missing linked asset: {reference}")


def validate_artifact(
    directory: Path, *, require_marker: bool = True
) -> FlyoverArtifact:
    """Validate the complete, browsable site and return its HTTP allowlist."""
    capture = validate_capture(directory, require_marker=require_marker)
    root = capture.root
    for relative in ("index.html", "web-assets.json"):
        if not (root / relative).is_file():
            raise FlyoverArtifactError(f"the generated atlas is missing {relative}")
    web_assets_path = root / "web-assets.json"
    try:
        web_assets = json.loads(web_assets_path.read_bytes())
    except (OSError, ValueError) as error:
        raise FlyoverArtifactError(
            f"could not read web-assets.json: {error}"
        ) from error
    if not isinstance(web_assets, list) or not web_assets:
        raise FlyoverArtifactError("web-assets.json must contain the built asset paths")
    for relative in web_assets:
        if (
            not isinstance(relative, str)
            or not relative.startswith("assets/")
            or any(not part or part.startswith(".") for part in relative.split("/"))
            or "\\" in relative
            or "%" in relative
            or "?" in relative
            or "#" in relative
            or PurePosixPath(relative).suffix not in (".js", ".css")
            or not (root / relative).is_file()
        ):
            raise FlyoverArtifactError(f"invalid or missing web asset: {relative}")
    if len(set(web_assets)) != len(web_assets):
        raise FlyoverArtifactError("duplicate web asset")
    actual_web_assets = {
        path.relative_to(root).as_posix()
        for path in (root / "assets").rglob("*")
        if path.is_file()
    }
    if set(web_assets) != actual_web_assets:
        raise FlyoverArtifactError("web asset files do not match web-assets.json")

    links = _ViewerLinks(actual_web_assets)
    links.feed((root / "index.html").read_text())
    links.close()
    if not links.has_script:
        raise FlyoverArtifactError("the viewer does not load a script")

    return replace(
        capture,
        allowed_paths=capture.allowed_paths.union(
            ("index.html", "web-assets.json", *web_assets)
        ),
    )
