"""Use the signing tools shipped in the same SwiftPM artifact as Sparkle."""

import json
import os
import plistlib
from pathlib import Path


def tuist_directory():
    for parent in Path(__file__).resolve().parents:
        if (parent / "Tuist/Package.resolved").is_file():
            return parent / "Tuist"
    raise ValueError("Cannot find Tuist/Package.resolved")


def sparkle_version():
    pins = json.loads((tuist_directory() / "Package.resolved").read_text())["pins"]
    for pin in pins:
        if pin["identity"] == "sparkle" and pin["state"].get("version"):
            return pin["state"]["version"]
    raise ValueError("Missing Sparkle version in Tuist/Package.resolved")


def ensure_tools():
    sdk = tuist_directory() / ".build/artifacts/sparkle/Sparkle"
    version = sparkle_version()
    frameworks = list(
        (sdk / "Sparkle.xcframework").glob(
            "macos-*/Sparkle.framework/Resources/Info.plist"
        )
    )
    tools = [
        sdk / "bin" / name
        for name in ("generate_keys", "generate_appcast", "sign_update")
    ]
    if (
        len(frameworks) != 1
        or plistlib.loads(frameworks[0].read_bytes()).get("CFBundleShortVersionString")
        != version
        or not all(path.is_file() and os.access(path, os.X_OK) for path in tools)
        or not (sdk / "LICENSE").is_file()
    ):
        raise ValueError(
            f"Missing or stale Sparkle {version} release tools. Run ./ide --install --no-open."
        )
    return sdk
