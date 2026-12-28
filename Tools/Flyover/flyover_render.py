"""Build one self-contained viewer from a local capture and its verified receipt."""

from __future__ import annotations

from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import tempfile

from Tools.Flyover.flyover_artifact_access import open_directory
from Tools.file_access import open_file_beneath
from Tools.Flyover.flyover_bundle import Asset, Capture, unpack_capture
from Tools.Flyover.flyover_images import image_files
from Tools.Flyover.flyover_manifest import (
    FlyoverArtifact,
    require_exact_files,
    validate_artifact,
)
from Tools.Flyover.flyover_site import build_shell


def version_images(recording: FlyoverArtifact) -> None:
    """Give each published PNG a content URL. Only rewrite validated image fields."""
    root = recording.root
    manifest = recording.manifest
    replacements = {}
    for image in manifest["images"]:
        for record, field, _, _ in image_files(image):
            relative = record[field]
            source = root / relative
            digest = hashlib.sha256(source.read_bytes()).hexdigest()
            destination = source.with_name(f"{source.stem}-{digest}{source.suffix}")
            if destination.exists():
                raise ValueError("Flyover image URL collision")
            source.rename(destination)
            replacements[relative] = destination.relative_to(root).as_posix()
            record[field] = replacements[relative]
    for screen in manifest["screens"]:
        for variant in screen["variants"]:
            variant["imagesByProfile"] = {
                profile: replacements[path]
                for profile, path in variant["imagesByProfile"].items()
            }
    (root / "manifest.json").write_text(json.dumps(manifest))


@dataclass(frozen=True)
class CaptureInput:
    """Keep the expected asset with its capture. Never reopen a receipt after selection."""

    directory: Path
    capture: Capture
    title: str
    asset: Asset

    @classmethod
    def read(cls, app_id: str, source: Path) -> CaptureInput:
        with (
            open_directory(source) as directory,
            open_file_beneath(directory, "capture.json") as file,
        ):
            receipt = json.load(file)
        capture = Capture.from_tag(receipt["tag"])
        title = receipt["title"]
        if capture.app_id != app_id or not isinstance(title, str) or not title.strip():
            raise ValueError("Flyover capture does not match the requested site")
        return cls(source, capture, title, Asset(receipt["size"], receipt["digest"]))


def render(source: CaptureInput, output: Path, *, viewer: str) -> dict:
    """Only the site goes to Pages. The caller keeps the returned build record private."""
    if output.is_symlink() or (output.exists() and any(output.iterdir())):
        raise ValueError("Flyover render requires a fresh output directory")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temporary:
        staging = Path(temporary) / "site"
        staging.mkdir()
        with (
            open_directory(source.directory) as directory,
            open_file_beneath(directory, "capture.zip") as archive,
        ):
            recording, _ = unpack_capture(
                archive, staging, source.capture, expected=source.asset
            )
        version_images(recording)
        build_shell(staging)
        site = validate_artifact(staging, require_marker=False)
        require_exact_files(site)
        staging.rename(output)
    return {
        "id": source.capture.app_id,
        "title": source.title,
        "tag": source.capture.tag,
        "digest": source.asset.digest,
        "viewer": viewer,
        "files": sorted(site.allowed_paths),
    }
