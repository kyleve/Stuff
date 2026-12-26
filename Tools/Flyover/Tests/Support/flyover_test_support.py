"""Shared fixtures for Flyover manifest and preview tool tests."""

import json
from functools import lru_cache
from pathlib import Path
import struct
from typing import Any
import zlib


@lru_cache(maxsize=16)
def png_fixture(width=1206, height=2622, value=0):
    def chunk(kind, payload):
        return (
            struct.pack(">I", len(payload))
            + kind
            + payload
            + struct.pack(">I", zlib.crc32(kind + payload))
        )

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress((b"\x00" + bytes([value]) * width) * height))
        + chunk(b"IEND", b"")
    )


def write_manifest(root: Path, manifest: object) -> None:
    data = json.dumps(manifest)
    (root / "manifest.json").write_text(data)


def write_viewer(root: Path) -> None:
    (root / "assets").mkdir(parents=True)
    (root / "index.html").write_text(
        '<!doctype html><link rel="stylesheet" href="./assets/styles.css">'
        '<script type="module" src="./assets/app.js"></script>'
    )
    (root / "assets/app.js").write_text("")
    (root / "assets/styles.css").write_text("")
    (root / "web-assets.json").write_text(
        json.dumps(["assets/app.js", "assets/styles.css"])
    )


def write_capture(
    root: Path,
    *,
    app_id="where",
    commit="abc123",
    dirty=False,
    profiles=("phone-light", "phone-dark"),
) -> dict:
    """Stand in for the hosted method, without writing any viewer or marker."""
    manifest = flyover_manifest_fixture()
    manifest["application"] = {"id": app_id, "title": app_id.title()}
    manifest["build"].update(commit=commit, dirty=dirty)
    profile = manifest["profiles"].pop()
    image = manifest["images"].pop()
    paths = manifest["screens"][0]["variants"][0]["imagesByProfile"] = {}
    for name in profiles:
        manifest["profiles"].append(
            dict(
                profile,
                id=name,
                colorScheme="dark" if name == "phone-dark" else "light",
            )
        )
        base = f"images/screen-0001/variant-0001/{name}"
        paths[name] = base + ".png"
        thumbnail = base + "-thumb.png"
        (root / base).parent.mkdir(parents=True, exist_ok=True)
        (root / paths[name]).write_bytes(png_fixture(3, 3))
        (root / thumbnail).write_bytes(png_fixture(2, 2))
        manifest["images"].append(
            dict(
                image,
                profileID=name,
                relativePath=paths[name],
                pointWidth=1,
                pointHeight=1,
                pixelWidth=3,
                pixelHeight=3,
                thumbnailRelativePath=thumbnail,
                thumbnailPixelWidth=2,
                thumbnailPixelHeight=2,
            )
        )
    write_manifest(root, manifest)
    return manifest


def create_flyover_artifact(root: Path) -> Path:
    write_viewer(root)
    image = root / "images/screen-0001/variant-0001/phone-light.png"
    image.parent.mkdir(parents=True)
    image.write_bytes(png_fixture())
    (root / ".flyover-generated").write_text("schemaVersion=1\n")
    write_manifest(root, flyover_manifest_fixture())
    return root


def flyover_manifest_fixture() -> dict[str, Any]:
    image_path = "images/screen-0001/variant-0001/phone-light.png"
    screen_frame = {"x": 50, "y": 50, "width": 300, "height": 650}
    return {
        "schemaVersion": 1,
        "application": {"id": "where", "title": "Where"},
        "build": {
            "commit": "abc123",
            "dirty": False,
            "generatedAt": "2026-09-07T12:00:00Z",
            "xcodeVersion": "Xcode 27.0",
            "simulatorDevice": "iPhone 17",
            "simulatorOS": "27.0",
        },
        "profiles": [
            {
                "id": "phone-light",
                "title": "Phone Light",
                "device": "phone",
                "orientation": "portrait",
                "colorScheme": "light",
                "dynamicType": "large",
                "contrast": "standard",
                "layoutDirection": "left-to-right",
                "legibilityWeight": "regular",
                "snapshotType": "standard",
            }
        ],
        "canvas": {
            "size": {"width": 500, "height": 700},
            "initialFitSize": {"width": 500, "height": 700},
            "groupFrames": [
                {
                    "id": "group",
                    "frame": {"x": 0, "y": 0, "width": 500, "height": 700},
                }
            ],
            "depthBandFrames": [
                {
                    "groupID": "group",
                    "kind": "route",
                    "depth": 0,
                    "frame": {"x": 20, "y": 20, "width": 460, "height": 660},
                }
            ],
            "screenFrames": [{"id": "screen", "frame": screen_frame}],
            "connectors": [],
        },
        "groups": [
            {
                "id": "group",
                "title": "Group",
                "order": 0,
                "rootScreenID": "screen",
                "screenIDs": ["screen"],
            }
        ],
        "screens": [
            {
                "id": "screen",
                "title": "Screen",
                "groupID": "group",
                "groupOrder": 0,
                "screenOrder": 0,
                "viewport": {"kind": "device"},
                "navigationContainer": "stack",
                "frame": screen_frame,
                "variants": [
                    {
                        "id": "default",
                        "title": "Default",
                        "captureExtent": "viewport",
                        "imagesByProfile": {"phone-light": image_path},
                    }
                ],
                "incomingRouteIDs": [],
                "outgoingRouteIDs": [],
            }
        ],
        "routes": [],
        "images": [
            {
                "screenID": "screen",
                "variantID": "default",
                "profileID": "phone-light",
                "relativePath": image_path,
                "pointWidth": 402,
                "pointHeight": 874,
                "pixelWidth": 1206,
                "pixelHeight": 2622,
                "scale": 3,
                "captureExtent": "viewport",
            }
        ],
    }
