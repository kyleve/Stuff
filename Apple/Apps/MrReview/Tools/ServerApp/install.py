"""Build the native manager and exercise its bundled login service before switching."""

import argparse
import copy
import hashlib
import http.client
import json
import os
from pathlib import Path
import plistlib
import shutil
import socket
import ssl
import subprocess
import sys
import tempfile
import time
from uuid import uuid4

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "MacUpdates"))
import publish
from publish import require
import release_service as service

TOOLS = Path(__file__).resolve().parent.parent
CACHE = Path.home() / "Library/Caches/MrReviewServer/DerivedData"
EXECUTABLE = "Contents/MacOS/MrReviewServer"


def build(root):
    subprocess.run(["./ide", "--no-open"], check=True)
    subprocess.run(
        [
            "xcodebuild",
            "-workspace",
            "StuffApps.xcworkspace",
            "-scheme",
            "MrReviewServer",
            "-configuration",
            "Debug",
            "-destination",
            "platform=macOS,arch=arm64",
            "-derivedDataPath",
            CACHE,
            "CODE_SIGNING_ALLOWED=NO",
            "ENABLE_DEBUG_DYLIB=NO",
            "build",
        ],
        check=True,
    )
    service.prepare(root)
    return CACHE / "Build/Products/Debug/MrReviewServer.app"


def renderer(resources, root):
    destination = resources / "Render"
    destination.mkdir()
    for worker in ("render.mjs", "syntax.mjs"):
        shutil.copy2(TOOLS / "Render" / worker, destination)
    # The locked installation hoists Shiki's transitive dependencies. Copy
    # only the workers' dependencies, never the entire development tree.
    modules = resources / "node_modules"
    modules.mkdir()
    pending = {"shiki", "playwright"}
    installed = set()
    while pending:
        name = pending.pop()
        source = root / "node_modules" / name
        require(
            source.resolve().is_relative_to(root / "node_modules"),
            "Unexpected module path.",
        )
        shutil.copytree(source, modules / name)
        installed.add(name)
        manifest = json.loads((source / "package.json").read_text())
        pending.update(set(manifest.get("dependencies", {})) - installed)
    # The browser loads only the standalone Mermaid script. Node resolves
    # the module entry point to locate that file without importing it.
    mermaid = modules / "mermaid"
    (mermaid / "dist").mkdir(parents=True)
    for file in (
        "package.json",
        "LICENSE",
        "dist/mermaid.core.mjs",
        "dist/mermaid.min.js",
    ):
        shutil.copy2(root / "node_modules/mermaid" / file, mermaid / file)
    for bundle in (root / service.BINARY).parent.glob("*.bundle"):
        shutil.copytree(bundle, resources / bundle.name)


def signing_identity():
    output = subprocess.check_output(
        ["security", "find-identity", "-v", "-p", "codesigning"], text=True
    )
    identities = [
        line.split()[1] for line in output.splitlines() if '"Apple Development:' in line
    ]
    require(len(identities) == 1, "Select one Apple Development identity on this Mac.")
    return identities[0]


def assemble(root, product, path, final, old, identifier, commit, identity):
    require(not os.path.lexists(path), "Use a new staging directory.")
    shutil.copytree(product, path)
    path.chmod(0o700)
    contents = path / "Contents"
    resources = contents / "Resources"
    renderer(resources, root)
    info = contents / "Info.plist"
    metadata = plistlib.loads(info.read_bytes())
    metadata.update(
        CFBundleIdentifier=identifier,
        CFBundleName=final.stem,
        CFBundleDisplayName=final.stem,
        MRReviewCommit=commit,
    )
    info.write_bytes(plistlib.dumps(metadata))
    helper = path / service.HELPER
    helper.parent.mkdir()
    shutil.copy2(root / service.BINARY, helper)
    job = copy.deepcopy(old)
    job.pop("MRReviewCommit", None)
    job.update(
        Label=identifier + ".agent",
        BundleProgram=service.HELPER,
        WorkingDirectory=str(final / "Contents/Resources"),
    )
    job["ProgramArguments"][0] = str(final / service.HELPER)
    job["EnvironmentVariables"]["MR_REVIEW_COMMIT"] = commit
    agent = contents / "Library/LaunchAgents" / (job["Label"] + ".plist")
    agent.parent.mkdir(parents=True)
    agent.write_bytes(plistlib.dumps(job))
    for item in (helper, path):
        subprocess.run(
            [
                "codesign",
                "--force",
                "--options",
                "runtime",
                "--timestamp=none",
                "--sign",
                identity,
                item,
            ],
            check=True,
        )
    subprocess.run(["codesign", "--verify", "--strict", "--deep", path], check=True)
    return job


def manage(app, flag):
    return subprocess.check_output([app / EXECUTABLE, flag], text=True).strip()


def session(job):
    args, options = service.command(job, "admin", "status")
    return json.loads(
        subprocess.check_output(args, **options, stderr=subprocess.DEVNULL)
    )


def ready(job):
    deadline = time.monotonic() + 45
    while time.monotonic() < deadline:
        try:
            state = session(job)
            if state["ready"]:
                return state
        except subprocess.CalledProcessError:
            pass  # Registration returns before the control socket starts listening.
        time.sleep(0.5)
    raise TimeoutError("The signed service did not become ready.")


def private_read(job, api):
    offer = json.loads(service.local(job, "admin", "pair", "--local"))
    endpoint, pin = offer["address"].split("#")
    port = int(job["ProgramArguments"][-1])
    require(endpoint == f"https://127.0.0.1:{port}", "Unexpected trial address.")

    def request(path, body=None, grant=None):
        # The service uses a self-signed certificate. Check the control socket's
        # pin before sending even the trial code, on every connection.
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        context.check_hostname = False
        context.verify_mode = ssl.CERT_NONE
        connection = http.client.HTTPSConnection(
            "127.0.0.1",
            port,
            context=context,
            timeout=10,
        )
        connection.connect()
        try:
            require(
                hashlib.sha256(connection.sock.getpeercert(True)).hexdigest() == pin,
                "Wrong trial certificate.",
            )
            headers = {"X-Mr-Review-Build": api}
            if grant:
                generation = grant["generation"]
                headers.update(
                    {
                        "Authorization": "Bearer " + grant["token"],
                        "X-Mr-Review-Service": generation["service"],
                        "X-Mr-Review-Device": generation["device"],
                    }
                )
            if body:
                headers["Content-Type"] = "application/json"
            connection.request(
                "POST" if body else "GET",
                path,
                json.dumps(body) if body else None,
                headers,
            )
            response = connection.getresponse()
            require(response.status == 200, "Trial HTTPS request failed.")
            return json.loads(response.read())
        finally:
            connection.close()

    grant = request("/api/pair", {"code": offer["code"], "deviceName": "Test Mac"})

    def verify():
        require(
            len(request("/api/sync", grant=grant)["reviews"]) == 1,
            "Missing sample library.",
        )
        content = json.loads(service.local(job, "read", "2026-12-01-example"))[
            "content"
        ]
        require(content.get("digest") and content["pages"], "Missing sample plan.")

    verify()
    return verify


def trial(root, directory, product, commit, identity):
    checkout = directory / "Sample"
    plan = checkout / "Plans/2026-12-01-example"
    plan.mkdir(parents=True)
    (plan / "README.md").write_text(
        "# Testing server startup\n\nRead this plan on the paired Mac.\n"
    )
    subprocess.run(["git", "init", "-q", checkout], check=True)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    settings = dict(
        ProgramArguments=["", str(checkout), "serve", "--port", str(port)],
        RunAtLoad=True,
        KeepAlive={"SuccessfulExit": False},
        ThrottleInterval=60,
        ExitTimeOut=30,
        EnvironmentVariables={
            "MR_REVIEW_HOME": str(directory / "Home"),
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
        },
    )
    app = directory / "Mr Review Server Trial.app"
    job = assemble(
        root,
        product,
        app,
        app,
        settings,
        service.SERVER_ID + ".test" + uuid4().hex,
        commit,
        identity,
    )
    resources = app / "Contents/Resources"
    diagram = directory / "Diagram"
    diagram.mkdir()
    (diagram / "input").write_text("flowchart LR\n  Client --> Server\n")
    subprocess.run(
        ["node", resources / "Render/render.mjs", "text/vnd.mermaid"],
        cwd=diagram,
        check=True,
        timeout=20,
    )
    require(
        (diagram / "preview.png").read_bytes().startswith(b"\x89PNG"),
        "Could not render the bundled Mermaid sample.",
    )
    runs = subprocess.check_output(
        [
            "node",
            "--permission",
            "--allow-fs-read=" + str(resources / "node_modules"),
            resources / "Render/syntax.mjs",
        ],
        cwd=resources,
        input=json.dumps(dict(language="swift", source="let counter = 1")) + "\n",
        text=True,
        timeout=15,
    )
    require(
        json.loads(runs), "The bundled highlighter could not read the Swift sample."
    )
    try:
        require(
            manage(app, "--register") == "enabled",
            "Allow the test login item in System Settings.",
        )
        initial = ready(job)
        installed = subprocess.check_output(
            [app / EXECUTABLE, "--installed", "admin", "status"]
        )
        require(
            json.loads(installed)["processID"] == initial["processID"],
            "Wrong installed helper.",
        )
        verify = private_read(job, initial["api"])
        require(manage(app, "--restart") == "enabled", "Could not restart the trial.")
        require(
            initial["processID"] != ready(job)["processID"],
            "The trial did not restart.",
        )
        verify()
        (device,) = json.loads(service.local(job, "admin", "devices"))
        service.local(job, "admin", "revoke", device["id"])
        require(
            not json.loads(service.local(job, "admin", "devices")),
            "Could not revoke the trial device.",
        )
    finally:
        manage(app, "--unregister")
        if (
            service.storage(job).exists()
            and (service.storage(job) / "owner.lock").exists()
        ):
            service.wait_for_owner(job, False)
    print(
        "Verified independent startup, pinned HTTPS, pairing across a restart, a plan read and revocation."
    )


def stage_server(root, directory, old, commit):
    identity = signing_identity()
    product = build(root)
    trial(root, directory, product, commit, identity)
    app = service.SERVER_APP
    stage = directory / app.name
    assemble(root, product, stage, app, old, service.SERVER_ID, commit, identity)
    return stage


def main(root, argv):
    import release

    parser = argparse.ArgumentParser(prog="./mr-review server-app", description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--trial",
        action="store_true",
        help="Exercise only a temporary loopback installation.",
    )
    mode.add_argument(
        "--install",
        action="store_true",
        help="Run the trial, then replace the existing compatible service.",
    )
    args = parser.parse_args(argv)
    os.umask(0o077)
    os.chdir(root)
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    if args.install:
        release.source_api(root, commit)
    apps = service.SERVER_APP.parent
    apps.mkdir(exist_ok=True)
    with (
        publish.publishing(publish.HOME / "public"),
        tempfile.TemporaryDirectory(dir=apps, prefix=".server-") as work,
    ):
        if args.trial:
            trial(root, Path(work), build(root), commit, signing_identity())
            return
        old = service.installed_job()
        checkout = Path(old["ProgramArguments"][1]).resolve(strict=True)
        require(
            not root.is_relative_to(checkout) and not checkout.is_relative_to(root),
            "Build from a trusted installation separate from the served checkout.",
        )
        api = release.source_api(root, commit)
        require(
            service.installed_api(old) == api,
            "Use release --mac --phone --service for an API change.",
        )
        sys.path.insert(0, str(TOOLS / "ServerApp"))
        from switch import replace_server

        stage = stage_server(root, Path(work), old, commit)
        require(release.source_api(root, commit) == api, "The selected API changed.")
        replace_server(stage, old, api)


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve(strict=True), sys.argv[2:])
