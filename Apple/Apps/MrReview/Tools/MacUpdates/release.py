"""Preview or resume an explicit Mr Review release on the trusted mini."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

import publish
from publish import require
import release_service as service

SITE = "https://kyleve.github.io/Stuff/"
FEED = SITE + "updates.json"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        raise ValueError("Unexpected redirect from the configured download site.")


def fetch(url, *, checksum=False):
    with urllib.request.build_opener(NoRedirect).open(url, timeout=60) as response:
        if checksum:
            digest = hashlib.sha256()
            for block in iter(lambda: response.read(1024 * 1024), b""):
                digest.update(block)
            return digest.hexdigest()
        data = response.read(16 * 1024 * 1024 + 1)
        require(len(data) <= 16 * 1024 * 1024, "Oversized release metadata.")
        return data


class AssetRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        target = urllib.parse.urlsplit(newurl)
        require(
            req.host == "github.com"
            and target.scheme == "https"
            and target.netloc == "release-assets.githubusercontent.com",
            "Unexpected GitHub release download redirect.",
        )
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def phone_digest(url, size):
    require(type(size) is int and size > 0, "Missing phone archive size.")
    digest = hashlib.sha256()
    received = 0
    with urllib.request.build_opener(AssetRedirect).open(url, timeout=60) as response:
        for block in iter(lambda: response.read(1024 * 1024), b""):
            received += len(block)
            require(received <= size, "Oversized phone download.")
            digest.update(block)
    require(received == size, "Incomplete phone download.")
    return "sha256:" + digest.hexdigest()


def phone_release(commit, channel):
    # Reuse InstallerKit's validation and exact manifest format. A channel can
    # still advertise the previous release when the new build failed.
    from Tools.InstallerKit.github_releases import release_tag
    from Tools.InstallerKit.installer_installation import manifest, validate_release

    catalog = json.loads(fetch(FEED))
    require(catalog["schemaVersion"] == 3, "Unknown InstallerKit catalog.")
    apps = [app for app in catalog["apps"] if app["id"] == "mrreview"]
    require(
        len(apps) == 1 and apps[0]["bundleIdentifier"] == publish.APP_ID,
        "Missing Mr Review listing.",
    )
    app = apps[0]
    channels = [
        c for c in app["channels"] if c["name"] == channel and c["active"] is True
    ]
    require(
        len(channels) == 1 and channels[0]["releases"],
        f"No active {channel} download. Check InstallerKit and retry.",
    )
    release = channels[0]["releases"][0]
    require(
        release["sha"] == commit,
        "Phone listing is for a different commit. Wait for Pages or select a new release.",
    )
    validate_release(release, "kyleve/Stuff", "mrreview", channel, FEED)
    require(
        fetch(release["manifestURL"]) == manifest(app, release),
        "Published phone manifest does not match.",
    )
    identity = release["id"]
    # Pages can still serve the manifest after the release asset disappears.
    tag = release_tag("mrreview", channel, identity)
    metadata = json.loads(
        fetch(f"https://api.github.com/repos/kyleve/Stuff/releases/tags/{tag}")
    )
    assets = [
        a for a in metadata["assets"] if a["browser_download_url"] == release["ipaURL"]
    ]
    require(len(assets) == 1, "Missing public phone archive.")
    asset = assets[0]
    digest = phone_digest(release["ipaURL"], asset["size"])
    require(
        asset.get("digest") == digest,
        "The downloaded phone archive differs from GitHub.",
    )
    return f"{channel}/{identity['run']}-{identity['attempt']}", digest


def source_api(root, commit):
    def git(*args):
        return subprocess.check_output(
            ["git", "--no-optional-locks", *args], cwd=root, text=True
        ).strip()

    require(
        git("rev-parse", "HEAD") == commit,
        "Use the trusted checkout at the full selected commit.",
    )
    require(
        not git("status", "--porcelain", "--untracked-files=normal"),
        "Use a clean source checkout.",
    )
    source = (
        root / "Apple/Apps/MrReview/API/Sources/MrReviewAPI/ReviewContent.swift"
    ).read_text()
    match = re.search(
        r'public enum ReviewBuild\s*\{[^}]*?public static let id = "(mr-review-[0-9]+)"',
        source,
    )
    require(match, "Cannot establish this checkout's API version.")
    return match[1]


def options(argv):
    parser = argparse.ArgumentParser(
        prog="./mr-review release", description=__doc__, allow_abbrev=False
    )
    parser.add_argument(
        "--commit", required=True, help="full SHA of this clean trusted installation"
    )
    parser.add_argument(
        "--mac", action="store_true", help="prepare and publish a Sparkle update"
    )
    parser.add_argument(
        "--phone",
        action="store_true",
        help="check the existing public InstallerKit download",
    )
    parser.add_argument(
        "--phone-channel",
        metavar="CHANNEL",
        help="InstallerKit channel for --phone (main by default, or pr-N for a preview)",
    )
    parser.add_argument(
        "--service",
        action="store_true",
        help="verify the installed Server app at this commit or switch a legacy login job",
    )
    parser.add_argument(
        "--recover-volume",
        metavar="UUID:DEVICE",
        help="confirm a verified backup and recover a stopped service after disk renumbering",
    )
    parser.add_argument("--team", help="Apple development team for the Mac app")
    parser.add_argument(
        "--url", type=publish.base_url, help="existing private HTTPS update base"
    )
    parser.add_argument("--build", type=int, help="next positive Mac build number")
    parser.add_argument("--notes", help="plain text to include in the Mac feed")
    parser.add_argument(
        "--publish",
        action="store_true",
        help="apply or resume this selection (default is preview)",
    )
    parser.add_argument(
        "--confirm-read",
        action="store_true",
        help="record an optional successful paired-device check after switching",
    )
    args = parser.parse_args(argv)
    if not re.fullmatch("[0-9a-f]{40}", args.commit) or not any(
        [args.mac, args.service, args.phone]
    ):
        parser.error(
            "Supply a full lowercase SHA and at least one of --mac, --service, --phone."
        )
    if args.phone_channel is not None and (
        not args.phone or not re.fullmatch(r"main|pr-[1-9][0-9]*", args.phone_channel)
    ):
        parser.error("Use --phone-channel main or pr-N with --phone.")
    if args.phone and args.phone_channel is None:
        args.phone_channel = "main"
    if args.mac:
        if not (
            args.team
            and re.fullmatch("[A-Z0-9]{10}", args.team)
            and args.url
            and args.build
            and args.build > 0
            and (args.notes or "").strip()
        ):
            parser.error("--mac needs --team, --url, a positive --build and --notes.")
    elif any(
        value is not None for value in (args.team, args.url, args.build, args.notes)
    ):
        parser.error("Mac publishing settings require --mac.")
    if args.confirm_read and not (args.publish and args.service):
        parser.error("--confirm-read requires --publish and --service.")
    if args.recover_volume is not None:
        if not args.service or args.mac or args.phone:
            parser.error("--recover-volume requires --service alone.")
        if not service.valid_volume(args.recover_volume):
            parser.error(
                "Use the uppercase volume UUID and positive old device number."
            )
    return args


def save(path, record, **changes):
    record.update(changes)
    publish.replace_file(path, json.dumps(record, indent=2).encode())


def stage_mac(root, args, public, folder, sdk):
    stage = folder / "signed"
    publish.check_previous(
        public, args.build, args.url, sdk, staged=stage if stage.exists() else None
    )
    if not stage.exists():
        # A failed post-build source check must leave nothing a retry could
        # mistake for verified output after the operator restores the checkout.
        with tempfile.TemporaryDirectory(dir=folder) as temporary:
            candidate = Path(temporary) / "signed"
            publish.stage_release(
                candidate, args.build, args.url, args.notes, args.team, sdk
            )
            source_api(root, args.commit)
            candidate.rename(stage)
    archive = stage / f"MrReview-{args.build}.zip"
    feed = stage / "appcast.xml"
    publish.check_release(feed, archive, args.build, args.url, sdk)
    return archive, feed


def publish_archive(public, archive, url):
    # Sparkle still points to the previous build while the new ZIP is
    # downloadable by its exact URL. Retain the signed pair privately.
    target = public / archive.name
    if not target.exists():
        os.link(archive, target)
    require(
        fetch(url + archive.name, checksum=True) == publish.digest(archive),
        "The private download does not match the staged archive. Check the route and resume.",
    )


def installation_identity(job=None):
    # A confirmed read belongs to one installation. Even the same checkout,
    # binary and API can serve a different registration after recovery.
    if job is None:
        job = service.installed_job()
    home = service.storage(job)
    identity = {
        "job": service.job_digest(job),
        "home": str(home.resolve(strict=True)),
        "certificate": publish.digest(home / "registration/identity.pem"),
    }
    if job["Label"] == service.SERVER_LABEL:
        identity["helper"] = publish.digest(Path(job["ProgramArguments"][0]))
    return identity


def recover_server(job, record, folder, api):
    """Recover only the exact pending installation, before contacting either host."""
    from Apple.Apps.MrReview.Tools.ServerApp import switch

    current = installation_identity(job)
    installed = service.installed_api(job)
    if current == record["destination"]:
        if installed == api:
            switch.resume_upgrade(job, record["previous"], api, record["inventory"])
            record["switched"] = True
            return job
        # An interruption between the bundle swap and the stamp write left
        # the old registration intact. Restore its matching executable before
        # trying a fresh release, even when the download has since retired.
        require(installed == record["previous"], "The registration changed.")
        job = switch.restore_before_upgrade(job, folder)
        current = installation_identity(job)
    require(
        current == record["origin"]
        and service.installed_api(job) == record["previous"],
        "The previous installation changed.",
    )
    if not service.loaded(job) and not service.owns_store(job):
        switch.start(job)
    return job


def upgrade_server(root, job, receipt, record, pending, key, check_phone):
    """Switch a signed server only after both matching downloads are staged."""
    from Apple.Apps.MrReview.Tools.ServerApp import install, switch

    selection = record["selection"]
    prior = record["previous"]
    api = selection["api"]
    commit = selection["commit"]
    current = installation_identity(job)
    require(current == record["origin"], "The original installation changed.")
    require(service.installed_api(job) == prior, "The previous registration changed.")
    service.check_library(job, prior)
    with tempfile.TemporaryDirectory(
        dir=service.SERVER_APP.parent, prefix=".server-"
    ) as work:
        stage = install.stage_server(root, Path(work), job, commit)
        require(
            source_api(root, commit) == api and installation_identity() == current,
            "Server or source changed while preparing the upgrade.",
        )
        check_phone()
        expected = switch.inventory(job)
        candidate = service.trusted_plist(stage / service.AGENT)
        candidate["MRReviewCommit"] = commit
        destination = dict(
            current,
            job=service.job_digest(candidate),
            helper=publish.digest(stage / service.HELPER),
        )
        save(receipt, record, inventory=expected, destination=destination)
        publish.replace_file(pending, key.encode())
        switch.replace_server(
            stage,
            job,
            api,
            upgrade=dict(destination, previous=prior, inventory=expected, key=key),
        )


def release(root, args, public):
    job = service.installed_job()
    server_app = job["Label"] == service.SERVER_LABEL
    checkout = Path(job["ProgramArguments"][1]).resolve(strict=True)
    require(
        not root.is_relative_to(checkout) and not checkout.is_relative_to(root),
        "Run from a trusted installation separate from the served checkout.",
    )
    api = source_api(root, args.commit)
    installed = service.installed_api(job)
    selected = {
        k: v for k, v in vars(args).items() if k not in ("publish", "confirm_read")
    }
    if args.recover_volume is None:
        # Ordinary releases must still find receipts created before recovery existed.
        del selected["recover_volume"]
    if not args.phone:
        del selected["phone_channel"]
    selected.update(api=api, installation=str(root))
    if server_app and args.service:
        require(
            not args.recover_volume,
            "Volume recovery requires a stopped legacy login job.",
        )
        # A legacy switch might have paused before installing anything. Its
        # release record must never resume against an independently installed app.
        selected["serverApp"] = True
    pending = public.parent / "pending-switch"
    # Only a matching, already reserved release can have a receipt from the
    # original fixed preview channel. Never infer that preview for main.
    if args.phone_channel == "pr-714" and pending.exists():
        legacy = dict(selected)
        del legacy["phone_channel"]
        legacy_key = hashlib.sha256(
            json.dumps(legacy, sort_keys=True).encode()
        ).hexdigest()
        if pending.read_text() == legacy_key:
            require(
                (public.parent / "releases" / legacy_key / "release.json").is_file(),
                "The original preview receipt is missing.",
            )
            selected = legacy
    key = hashlib.sha256(json.dumps(selected, sort_keys=True).encode()).hexdigest()
    folder = public.parent / "releases" / key
    receipt = folder / "release.json"
    record = (
        json.loads(receipt.read_text())
        if receipt.exists()
        else dict(
            selection=selected,
            previous=installed,
            checkout=job["ProgramArguments"][1],
            originalHome=str(service.storage(job)),
        )
    )
    require(
        record["selection"] == selected,
        "The saved release does not match this request.",
    )
    prior = record["previous"]
    upgrading = server_app and args.service and api != prior
    if upgrading:
        require(
            13
            <= int(prior.removeprefix("mr-review-"))
            < int(api.removeprefix("mr-review-")),
            "Only forward upgrades from API 0013 or later are supported.",
        )
    elif server_app and args.service:
        require(
            job["MRReviewCommit"] == args.commit and installed == api,
            "Install Mr Review Server at the selected commit and API before verifying.",
        )
    if args.recover_volume:
        require(
            prior == installed == api and api not in service.LEGACY,
            "Volume recovery requires the same current API.",
        )
        print("Recover the stopped service using the verified volume and backup.")
    require(
        job["ProgramArguments"][1] == record["checkout"], "The served checkout changed."
    )
    installed_home = service.storage(job)
    same_home = str(installed_home) == record["originalHome"]
    if prior in service.LEGACY and installed == api:
        require(not same_home, "The first upgrade needs a separate private home.")
    else:
        require(same_home, "The private registration changed.")
    # Only the release that started a switch can verify and publish it.
    if pending.exists():
        require(
            pending.read_text() == key,
            f"Finish the pending service switch in {public.parent / 'releases' / pending.read_text()} first.",
        )
    print(
        "Publish or resume"
        if args.publish
        else "Preview only. Repeat with --publish to apply."
    )
    print(f"{args.commit} uses {api}. Installed registration uses {installed}.")
    require(
        installed in (prior, api),
        "The service moved to another API. Review the installation.",
    )
    if api != prior:
        require(
            args.mac and args.service and args.phone,
            "An API change requires --mac, --service and --phone together.",
        )
    if args.mac:
        print(
            f"Sign Mac build {args.build} using Apple Development team {args.team} and the Sparkle Keychain key."
        )
        print(
            f"Private ZIP {args.url}MrReview-{args.build}.zip then {args.url}appcast.xml"
        )
        print("Notes:", args.notes)
    if args.phone:
        print(
            f"Verify the public iPhone build at {SITE}apps/mrreview/{args.phone_channel}/"
        )
        if args.phone_channel != "main":
            print("The shared installable label can also publish Where.")
    if upgrading:
        print(
            "Stage both apps. Trial the signed server, back up the stopped library, upgrade and verify it."
        )
    elif args.service and server_app:
        print("Verify the installed Mr Review Server app and read its library.")
    elif args.service:
        print(
            f"Switch the login service and CLI to {root}. Keep that checkout installed."
        )
        if prior in service.LEGACY:
            print(
                "One-time fresh home and pairing required. Preserve work first. Follow MacUpdates/Release.md."
            )
        else:
            print(
                "Keep the private home. No reset is automatic. Stop if incompatible or if private work is at risk."
            )
        print(
            "After switching, verify readiness and read the installed library automatically."
        )
    if not args.publish:
        if receipt.exists():
            print("Resume record:", receipt)
        return
    require(
        not args.confirm_read or record.get("switched"),
        "Switch first, then confirm a paired read.",
    )
    if upgrading and not record.get("switched"):
        if pending.exists():
            job = recover_server(job, record, folder, api)
        else:
            require(installed == prior, "The previous registration changed.")
            record.setdefault("origin", installation_identity(job))
    elif args.service and server_app:
        destination = installation_identity(job)
        require(
            record.get("destination", destination) == destination,
            "The installed Server app or registration changed. Recheck the release.",
        )
        record["destination"] = destination
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    save(receipt, record)
    print("Private resume record:", receipt, flush=True)

    def check_phone():
        if args.phone:
            build, digest = phone_release(args.commit, args.phone_channel)
            require(
                record.get("phone", build) == build
                and record.get("phoneDigest", digest) == digest,
                "InstallerKit replaced the selected run. Recheck the release.",
            )
            save(receipt, record, phone=build, phoneDigest=digest)
            print("Verified phone listing, manifest and download", build)

    check_phone()
    if args.mac:
        if not (folder / "signed").exists():
            publish.run("./ide", "--no-open")
            source_api(root, args.commit)
        sdk = publish.ensure_tools()
        archive, feed = stage_mac(root, args, public, folder, sdk)
        hashes = {p.name: publish.digest(p) for p in (archive, feed)}
        require(
            record.get("signed", hashes) == hashes,
            "Staged files changed. Inspect the private release.",
        )
        save(receipt, record, signed=hashes)
        source_api(root, args.commit)
        publish_archive(public, archive, args.url)
        print("Verified private archive SHA-256", hashes[archive.name])

    if args.service:
        if server_app:
            if not record.get("switched"):
                if upgrading:
                    upgrade_server(
                        root, job, receipt, record, pending, key, check_phone
                    )
                    require(
                        installation_identity() == record["destination"],
                        "Server changed during upgrade.",
                    )
                save(receipt, record, switched=True)
        elif not record.get("switched"):
            if "binary" not in record:
                require(
                    Path(job["WorkingDirectory"]).resolve() != root,
                    "Prepare the service in a separate durable checkout before replacing the active installation.",
                )
                binary = service.prepare(root)
                source_api(root, args.commit)
                save(receipt, record, binary=publish.digest(binary))
            source_api(root, args.commit)
            require(
                publish.digest(root / service.BINARY) == record["binary"],
                "Prepared service changed.",
            )
            check_phone()
            if args.recover_volume:
                service.verify_recovery(job, root, folder, api, args.recover_volume)
            publish.replace_file(pending, key.encode())
            service.switch(root, folder, prior, api, args.recover_volume)
            save(receipt, record, switched=True, destination=installation_identity())
        job = service.installed_job()
        if not server_app:
            require(
                Path(job["WorkingDirectory"]).resolve() == root
                and publish.digest(root / service.BINARY) == record["binary"],
                "Installed service changed. Inspect before continuing.",
            )
        require(
            record.get("destination") == installation_identity(),
            "The switched registration changed. Reconcile the interrupted switch before publishing.",
        )
        service.check_library(job, api)
        save(receipt, record, libraryChecked=True)
        if args.confirm_read:
            save(receipt, record, confirmed=True)
    source_api(root, args.commit)
    check_phone()
    service.devices(service.installed_job(), api, args.build, record.get("phone"))
    if args.mac:
        publish.check_previous(public, args.build, args.url, sdk, staged=archive.parent)
        publish.check_release(feed, archive, args.build, args.url, sdk)
        if args.service:
            require(
                record["destination"] == installation_identity(),
                "The switched registration changed before activation.",
            )
        publish.activate(public, archive, feed)
        require(
            fetch(args.url + feed.name) == feed.read_bytes(),
            "Feed changed locally but remote verification failed. Check hosting and resume.",
        )
        print("Verified the advertised Sparkle feed.")
    save(receipt, record, complete=True)
    if pending.exists():
        pending.unlink()
    if upgrading:
        from Apple.Apps.MrReview.Tools.ServerApp import switch

        switch.rotate_backups(installed_home)
    print(
        "Release checks complete. Confirm installation and relaunch on the selected devices."
    )


def main(root, argv):
    args = options(argv)
    # The Ruby launcher supplies its own trusted repository root. Use its
    # InstallerKit helpers, never modules from the review library.
    sys.path.insert(0, str(root))
    os.umask(0o077)
    public = publish.HOME / "public"
    try:
        if args.publish:
            with publish.publishing(public):
                release(root, args, public)
        else:
            release(root, args, public)
    except (
        OSError,
        ValueError,
        KeyError,
        IndexError,
        TypeError,
        ET.ParseError,
        plistlib.InvalidFileException,
        subprocess.CalledProcessError,
    ) as error:
        print(
            f"Release stopped. Keep the private record, check what reached each destination and retry the same selection. {error}",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]).resolve(strict=True), sys.argv[2:]))
