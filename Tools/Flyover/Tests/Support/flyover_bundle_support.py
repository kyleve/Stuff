import json

from Tools.Flyover.flyover_bundle import Asset, Capture, pack_capture
from Tools.Flyover.Tests.Support.flyover_test_support import (
    create_flyover_artifact,
    write_capture,
)


SHA = "a" * 40


def make_archive(root, capture=Capture("where", SHA)):
    """A worker ZIP and the receipt handed to the offline renderer."""
    recording = root / "native"
    write_capture(recording, app_id=capture.app_id, commit=capture.commit)
    source = root / "input" / capture.app_id
    source.mkdir(parents=True)
    archive = source / "capture.zip"
    pack_capture(recording, archive, capture)
    with archive.open("rb") as stream:
        asset = Asset.read(stream)
    (source / "capture.json").write_text(
        json.dumps(
            {
                "title": capture.app_id.title(),
                "tag": capture.tag,
                "size": asset.size,
                "digest": asset.digest,
            }
        )
    )
    return archive


def create_bundle(root, app_ids=("where", "second")):
    root.mkdir()
    for app_id in app_ids:
        atlas = create_flyover_artifact(root / app_id)
        manifest = json.loads((atlas / "manifest.json").read_text())
        manifest["application"]["id"] = app_id
        manifest["build"]["commit"] = SHA
        (atlas / "manifest.json").write_text(json.dumps(manifest))
    (root / "publication.json").write_text(
        json.dumps(
            {
                "schemaVersion": 1,
                "commit": SHA,
                "apps": [{"id": app_id, "title": app_id} for app_id in app_ids],
            }
        )
    )
    return root
