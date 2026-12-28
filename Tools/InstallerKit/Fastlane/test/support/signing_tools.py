#!/usr/bin/env python3
"""Simulate project generation, Xcode queries and decoded profiles for the lanes."""

from datetime import datetime
import json
import os
from pathlib import Path
import plistlib
import sys

# Independent of the controller registration. A target's manual UUID is only
# visible to Xcode if the correct override reached the last generation.
TARGETS = {
    "Where": ("where.development", "WHERE_ADHOC_APP"),
    "WhereWidgets": ("where.development.widgets", "WHERE_ADHOC_WIDGET"),
    "WhereShareExtension": ("where.development.share", "WHERE_ADHOC_SHARE"),
    "Throw": ("throw", "THROW_ADHOC_APP"),
    "MrReview": ("mrreview", "MR_REVIEW_ADHOC_APP"),
}


def generate():
    assert sys.argv[1:] == ["--no-open"]
    assert Path.cwd() == Path(os.environ["FIXTURE"])
    profiles = {}
    for name, (_, setting) in TARGETS.items():
        profile = os.getenv(f"TUIST_{setting}_PROFILE")
        if profile:
            profiles[name] = profile
    with Path("generations").open("a") as log:
        print(json.dumps(profiles), file=log)
    print("Fixture generation finished")


def xcode(args):
    assert args[:4] == ["exec", "--", "xcodebuild", "-json"]
    if "-list" in args:
        return {"workspace": {"schemes": ["Where Development", "Throw", "MrReview"]}}
    assert args[args.index("-project") + 1] == str(Path.cwd() / "Apps/Stuff.xcodeproj")
    assert args[args.index("-configuration") + 1] == "Debug"
    assert args[args.index("-sdk") + 1] == "iphoneos"
    profiles = json.loads(Path("generations").read_text().splitlines()[-1])
    rows = []
    for i, argument in enumerate(args):
        if argument != "-target":
            continue
        name = args[i + 1]
        bundle = "com.stuff." + TARGETS[name][0]
        settings = {
            "PRODUCT_BUNDLE_IDENTIFIER": bundle,
            "DEVELOPMENT_TEAM": "TESTTEAM01",
            "WHERE_AUDIENCE": os.environ.get("AUDIENCE", "development"),
        }
        if name in profiles:
            # Even a matching beta profile and project must fail if this
            # request was for the development widget.
            if name == "WhereWidgets" and os.getenv("FAIL") == "profile":
                settings["PRODUCT_BUNDLE_IDENTIFIER"] = "com.stuff.where.widgets"
            settings["CODE_SIGN_STYLE"] = "Manual"
            settings["PROVISIONING_PROFILE_SPECIFIER"] = profiles[name]
            if name == "WhereWidgets" and os.getenv("FAIL") == "override":
                settings["PROVISIONING_PROFILE_SPECIFIER"] = profiles["Where"]
        rows.append({"target": name, "buildSettings": settings})
    return rows[::-1] if profiles else rows


def profile(path):
    bundle = path.stem
    ids = ["com.stuff." + suffix for suffix, _ in TARGETS.values()]
    digit = str(ids.index(bundle) + 1)
    if os.getenv("FAIL") == "profile" and bundle.endswith(".widgets"):
        bundle = "com.stuff.where.widgets"
    return {
        "UUID": f"{digit * 8}-1111-1111-1111-111111111111",
        "TeamIdentifier": ["TESTTEAM01"],
        "ApplicationIdentifierPrefix": ["TESTTEAM01"],
        "ExpirationDate": datetime(2099, 1, 1),
        "ProvisionedDevices": ["fixture-device"],
        "Entitlements": {
            "get-task-allow": False,
            "application-identifier": f"TESTTEAM01.{bundle}",
        },
    }


if __name__ == "__main__":
    tool = Path(sys.argv[0]).name
    if tool == "xcode":
        generate()
    elif tool == "mise":
        print(json.dumps(xcode(sys.argv[1:])))
    elif tool == "security":
        assert sys.argv[1:4] == ["cms", "-D", "-i"]
        plistlib.dump(profile(Path(sys.argv[4])), sys.stdout.buffer)
