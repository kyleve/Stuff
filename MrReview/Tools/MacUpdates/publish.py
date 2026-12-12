"""Build and publish a signed Mr Review Mac update from a trusted checkout."""

import argparse
from contextlib import contextmanager
import fcntl
import hashlib
import os
import plistlib
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import urlsplit
from uuid import UUID

from sparkle_tools import ensure_tools, sparkle_version

HOME = Path.home() / "Library/Application Support/MrReviewUpdates"
APP_ID = "com.stuff.mrreview"
NS = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"


def run(*args):
    subprocess.run(args, check=True)


def output(*args):
    return subprocess.check_output(args)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def base_url(value):
    url = urlsplit(value)
    require(
        url.scheme == "https"
        and url.hostname
        and url.netloc == url.hostname
        and url.path.rstrip("/") == "/mr-review-updates"
        and not url.query
        and not url.fragment,
        "Use https://HOST/mr-review-updates/",
    )
    return f"https://{url.hostname}/mr-review-updates/"


def build(team):
    derived = HOME / "DerivedData"
    run(
        "xcodebuild",
        "-workspace",
        "StuffApps.xcworkspace",
        "-scheme",
        "MrReview",
        "-configuration",
        "Debug",
        "-destination",
        "platform=macOS,variant=Mac Catalyst,arch=arm64",
        "-derivedDataPath",
        derived,
        f"DEVELOPMENT_TEAM={team}",
        # Match InstallerKit's optimized Debug archives while keeping local
        # Xcode builds easy to step through. Put the app code in the executable
        # so one dSYM covers the image reported in a spindump.
        "SWIFT_OPTIMIZATION_LEVEL=-O",
        "GCC_OPTIMIZATION_LEVEL=s",
        "DEBUG_INFORMATION_FORMAT=dwarf-with-dsym",
        "ENABLE_DEBUG_DYLIB=NO",
        "build",
    )
    return derived / "Build/Products/Debug-maccatalyst/MrReview.app"


def arm_uuid(image):
    lines = output("xcrun", "dwarfdump", "--uuid", image).decode().splitlines()
    ids = []
    for line in lines:
        parts = line.split()
        if parts[:1] == ["UUID:"] and parts[2:3] == ["(arm64)"]:
            ids.append(UUID(parts[1]))
    require(len(ids) == 1, f"Expected one arm64 UUID in {image}")
    return ids[0]


def keep_symbols(app, products, number):
    # A failed publication can rebuild the same number with different UUIDs.
    # Retain each image separately so a retry cannot replace earlier symbols.
    plugin = app / "Contents/PlugIns/MrReviewUpdates.bundle"
    for bundle, configuration in ((app, "Debug-maccatalyst"), (plugin, "Debug")):
        image = arm_uuid(bundle / "Contents/MacOS" / bundle.stem)
        source = products / configuration / (bundle.name + ".dSYM")
        directory = HOME / "Symbols" / str(number) / str(image)
        directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        saved = directory / source.name
        if saved.exists():
            require(arm_uuid(saved) == image, f"Wrong saved symbols for {bundle.name}")
            continue
        with tempfile.TemporaryDirectory(dir=directory) as temp:
            copy = Path(temp) / source.name
            shutil.copytree(source, copy, symlinks=True)
            require(arm_uuid(copy) == image, f"Wrong symbols for {bundle.name}")
            copy.rename(saved)


def configure_release(app, stage, number, url, sdk):
    contents = app / "Contents"
    info = contents / "Info.plist"
    metadata = plistlib.loads(info.read_bytes())
    require(
        metadata["CFBundleIdentifier"] == APP_ID
        and "MacOSX" in metadata["CFBundleSupportedPlatforms"],
        "Expected the signed Mr Review Catalyst app",
    )
    run("codesign", "--verify", "--deep", "--strict", app)
    entitlements = output("codesign", "-d", "--entitlements", "-", "--xml", app)
    grants = plistlib.loads(entitlements)
    require(
        grants.get("keychain-access-groups")
        and not grants.get("com.apple.security.app-sandbox"),
        "Review signing and Sparkle helper requirements before shipping this app",
    )
    # Reuse the exact leaf certificate and Keychain groups selected by Xcode.
    run("codesign", "-d", f"--extract-certificates={stage}/cert", app)
    identity = hashlib.sha1((stage / "cert0").read_bytes()).hexdigest()
    key = output(sdk / "bin/generate_keys", "--account", APP_ID, "-p").decode().strip()
    require(len(key) == 44, "Missing Sparkle public key")
    metadata.update(
        CFBundleVersion=str(number),
        SUFeedURL=url + "appcast.xml",
        SUPublicEDKey=key,
        SURequireSignedFeed=True,
        SUVerifyUpdateBeforeExtraction=True,
        SUAllowsAutomaticUpdates=False,
    )
    info.write_bytes(plistlib.dumps(metadata))

    bundle = contents / "PlugIns/MrReviewUpdates.bundle"
    framework = bundle / "Contents/Frameworks/Sparkle.framework"
    version = framework / "Versions/Current"
    require(
        plistlib.loads((version / "Resources/Info.plist").read_bytes())[
            "CFBundleShortVersionString"
        ]
        == sparkle_version(),
        "Built Sparkle framework does not match the locked release tools",
    )
    # Tuist embeds the complete framework for ordinary builds. This unsandboxed
    # release uses Sparkle's standalone installer and needs neither XPC service.
    (framework / "XPCServices").unlink()
    shutil.rmtree(version / "XPCServices")
    for target in (version / "Autoupdate", version / "Updater.app", framework, bundle):
        run("codesign", "--force", "--sign", identity, "--options", "runtime", target)
    run(
        "codesign",
        "--force",
        "--sign",
        identity,
        "--preserve-metadata=entitlements,flags",
        app,
    )
    run("codesign", "--verify", "--deep", "--strict", app)
    require(
        plistlib.loads(output("codesign", "-d", "--entitlements", "-", "--xml", app))
        == grants,
        "Signing changed the app's entitlements",
    )


def verify(feed, sdk):
    run(sdk / "bin/sign_update", "--account", APP_ID, "--verify", feed)


def check_previous(directory, number, url, sdk, *, staged=None):
    """Accept an interrupted publication only with its exact staged bytes."""
    previous = directory / "appcast.xml"
    target = directory / f"MrReview-{number}.zip"
    if target.exists():
        require(
            staged is not None and digest(target) == digest(staged / target.name),
            "Archive already exists with no matching staged release",
        )
    if previous.exists():
        verify(previous, sdk)
        if (
            staged is not None
            and previous.read_bytes() == (staged / previous.name).read_bytes()
        ):
            return
        item = ET.parse(previous).find("./channel/item")
        old = int(item.findtext(NS + "version"))
        require(number > old, f"Choose a build above {old}")
        require(
            item.find("enclosure").get("url") == url + f"MrReview-{old}.zip",
            "Changing the feed address would strand installed apps",
        )
    else:
        require(
            all(file == target for file in directory.glob("MrReview-*.zip")),
            "Restore the previous feed first",
        )


def digest(file):
    result = hashlib.sha256()
    with file.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def check_release(feed, archive, number, url, sdk):
    verify(feed, sdk)
    item = ET.parse(feed).find("./channel/item")
    require(item.findtext(NS + "version") == str(number), "Wrong release number")
    enclosure = item.find("enclosure")
    require(
        enclosure.get("url") == url + archive.name
        and enclosure.get("length") == str(archive.stat().st_size),
        "Wrong download URL or size",
    )
    run(
        sdk / "bin/sign_update",
        "--account",
        APP_ID,
        "--verify",
        archive,
        enclosure.attrib[NS + "edSignature"],
    )


def replace_file(file, data):
    """Keep the last complete copy across cancellation or a failed write."""
    with tempfile.TemporaryDirectory(dir=file.parent) as temp:
        replacement = Path(temp) / file.name
        replacement.write_bytes(data)
        os.replace(replacement, file)


@contextmanager
def publishing(directory):
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    lock = os.open(directory, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        yield
    finally:
        os.close(lock)


def stage_release(destination, number, url, notes, team, sdk):
    """Keep both signed files together for verification and subsequent retries."""
    with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
        stage = Path(temp)
        app = stage / "MrReview.app"
        built = build(team)
        run("ditto", built, app)
        configure_release(app, stage, number, url, sdk)
        keep_symbols(app, built.parent.parent, number)
        releases = stage / "release"
        releases.mkdir()
        archive = releases / f"MrReview-{number}.zip"
        run("ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", app, archive)
        note = archive.with_suffix(".txt")
        note.write_text(notes + "\n")
        run(
            sdk / "bin/generate_appcast",
            "--account",
            APP_ID,
            "--maximum-deltas",
            "0",
            "--embed-release-notes",
            "--download-url-prefix",
            url,
            releases,
        )
        check_release(releases / "appcast.xml", archive, number, url, sdk)
        releases.rename(destination)


def activate(directory, archive, feed):
    # Read first so that a missing feed cannot strand an untracked archive.
    data = feed.read_bytes()
    target = directory / archive.name
    created = not target.exists()
    if created:
        os.link(archive, target)
    try:
        require(digest(target) == digest(archive), "A different archive already exists")
        replace_file(directory / feed.name, data)
    except OSError:
        # Only the standalone publisher creates a link during activation.
        # An earlier coordinated stage may already have distributed its URL.
        if created:
            target.unlink()
        raise


def publish(directory, number, url, notes, team):
    sdk = ensure_tools()
    with publishing(directory):
        require(
            not (directory.parent / "pending-switch").exists(),
            "Finish the coordinated service switch before publishing another feed.",
        )
        check_previous(directory, number, url, sdk)
        with tempfile.TemporaryDirectory(dir=directory) as temp:
            stage = Path(temp) / "release"
            stage_release(stage, number, url, notes, team, sdk)
            archive = stage / f"MrReview-{number}.zip"
            activate(directory, archive, stage / "appcast.xml")
            print(url + archive.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--team", required=True)
    parser.add_argument("--url", type=base_url, required=True)
    parser.add_argument("--build", type=int, required=True)
    parser.add_argument("--notes", required=True)
    parser.add_argument("--directory", type=Path, default=HOME / "public")
    args = parser.parse_args()
    if args.build < 1 or not args.notes.strip():
        parser.error("Supply a positive build number and release notes")
    try:
        run("./ide", "--no-open")
        publish(
            args.directory.resolve(),
            args.build,
            args.url,
            args.notes.strip(),
            args.team,
        )
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Publication failed: {error}\n")


if __name__ == "__main__":
    main()
