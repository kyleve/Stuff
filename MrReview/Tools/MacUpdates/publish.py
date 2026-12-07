"""Build and publish a signed Mr Review Mac update from a trusted checkout."""

import argparse
import fcntl
import hashlib
import json
import os
import plistlib
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import urlsplit

HOME = Path.home() / "Library/Application Support/MrReviewUpdates"
VERSION = "2.10.1"
SDK = HOME / f"Sparkle-{VERSION}"
APP_ID = "com.stuff.mrreview"
PLUGIN = "MrReviewUpdates"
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
        "build",
    )
    return derived / "Build/Products/Debug-maccatalyst/MrReview.app"


def embed(app, stage, number, url):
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
    key = output(SDK / "bin/generate_keys", "--account", APP_ID, "-p").decode().strip()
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

    framework = contents / "Frameworks/Sparkle.framework"
    shutil.copytree(SDK / "Sparkle.framework", framework, symlinks=True)
    version = framework / "Versions/B"
    require(
        plistlib.loads((version / "Resources/Info.plist").read_bytes())[
            "CFBundleShortVersionString"
        ]
        == VERSION,
        "Unexpected Sparkle version",
    )
    # This unsandboxed app can use Sparkle without its optional XPC services.
    shutil.rmtree(version / "XPCServices")
    credits = contents / "Resources/attribution.json"
    report = json.loads(credits.read_text())
    report["credits"].append(
        dict(
            name="Sparkle",
            kind="library",
            version=VERSION,
            homepageURL="https://sparkle-project.org/",
            license=dict(
                name="MIT and bundled notices", text=(SDK / "LICENSE").read_text()
            ),
        )
    )
    credits.write_text(json.dumps(report, indent=2) + "\n")

    bundle = contents / f"PlugIns/{PLUGIN}.bundle"
    binary = bundle / "Contents/MacOS" / PLUGIN
    binary.parent.mkdir(parents=True)
    (bundle / "Contents/Info.plist").write_bytes(
        plistlib.dumps(
            dict(
                CFBundleIdentifier=APP_ID + ".updates",
                CFBundleExecutable=PLUGIN,
                CFBundlePackageType="BNDL",
                CFBundleVersion=str(number),
                NSPrincipalClass=PLUGIN,
            )
        )
    )
    run(
        "xcrun",
        "swiftc",
        "-emit-library",
        "-target",
        "arm64-apple-macos27.0",
        "-F",
        SDK,
        "-framework",
        "Sparkle",
        "-Xlinker",
        "-rpath",
        "-Xlinker",
        "@executable_path/../Frameworks",
        Path(__file__).with_name("Plugin.swift"),
        "-o",
        binary,
    )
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


def verify(feed):
    run(SDK / "bin/sign_update", "--account", APP_ID, "--verify", feed)


def check_previous(directory, number, url):
    previous = directory / "appcast.xml"
    if previous.exists():
        verify(previous)
        item = ET.parse(previous).find("./channel/item")
        old = int(item.findtext(NS + "version"))
        require(number > old, f"Choose a build above {old}")
        require(
            item.find("enclosure").get("url") == url + f"MrReview-{old}.zip",
            "Changing the feed address would strand installed apps",
        )
    else:
        require(
            not any(directory.glob("MrReview-*.zip")), "Restore the previous feed first"
        )
    require(
        not (directory / f"MrReview-{number}.zip").exists(), "Archive already exists"
    )


def check_release(feed, archive, number, url):
    verify(feed)
    item = ET.parse(feed).find("./channel/item")
    require(item.findtext(NS + "version") == str(number), "Wrong release number")
    enclosure = item.find("enclosure")
    require(
        enclosure.get("url") == url + archive.name
        and enclosure.get("length") == str(archive.stat().st_size),
        "Wrong download URL or size",
    )
    run(
        SDK / "bin/sign_update",
        "--account",
        APP_ID,
        "--verify",
        archive,
        enclosure.attrib[NS + "edSignature"],
    )


def activate(directory, archive, feed):
    target = directory / archive.name
    os.link(archive, target)
    try:
        os.replace(feed, directory / feed.name)
    except OSError:
        # Leave the old feed usable and allow a retry, even on the first release.
        target.unlink()
        raise


def publish(directory, number, url, notes, team):
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    lock = os.open(directory, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        check_previous(directory, number, url)
        with tempfile.TemporaryDirectory(dir=directory) as temp:
            stage = Path(temp)
            app = stage / "MrReview.app"
            run("ditto", build(team), app)
            embed(app, stage, number, url)
            # Only the newest full archive belongs in the feed. Older downloads
            # stay available for checks that started before the feed switched.
            releases = stage / "release"
            releases.mkdir()
            archive = releases / f"MrReview-{number}.zip"
            run("ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", app, archive)
            archive.with_suffix(".txt").write_text(notes + "\n")
            run(
                SDK / "bin/generate_appcast",
                "--account",
                APP_ID,
                "--maximum-deltas",
                "0",
                "--embed-release-notes",
                "--download-url-prefix",
                url,
                releases,
            )
            feed = releases / "appcast.xml"
            check_release(feed, archive, number, url)
            activate(directory, archive, feed)
            print(url + archive.name)
    finally:
        os.close(lock)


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
