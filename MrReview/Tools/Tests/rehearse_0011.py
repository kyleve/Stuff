"""Rehearse the one-time handoff with a trusted 0011 executable and a built debug host."""

import argparse
import base64
from contextlib import contextmanager
import hashlib
import http.client
import json
import os
from pathlib import Path
import shutil
import socket
import ssl
import subprocess
import tempfile
import time
import uuid

CURRENT = Path(__file__).resolve().parents[1] / ".build/debug/mr-review"
OLD_API = "mr-review-0011"
NEW_API = "mr-review-0013"


def rehearse(old, root):
    checkout = root / "library"
    page = checkout / "Plans/2026-01-01-example/README.md"
    original = "# Private fixture\n\nAn uncommitted edit.\n"
    page.parent.mkdir(parents=True)
    page.write_text(original)
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    env["GIT_CONFIG_GLOBAL"] = os.devnull

    def init_checkout():
        subprocess.run(["/usr/bin/git", "init", "-q", checkout], env=env, check=True)

    init_checkout()
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        port = listener.getsockname()[1]

    def command(binary, home, *args):
        return dict(
            args=[binary, checkout, *args],
            env={**env, "MR_REVIEW_HOME": str(root / home)},
            cwd=root,
        )

    def cli(binary, home, *args, reject=None):
        result = subprocess.run(
            **command(binary, home, *args), capture_output=True, text=True, timeout=30
        )
        if reject:
            assert result.returncode == 1 and reject in result.stderr, (
                args[0],
                result.returncode,
                result.stderr,
            )
        else:
            result.check_returncode()
        return result.stdout

    @contextmanager
    def serve(binary, home):
        log = root / "service.log"
        with log.open("w") as output:
            process = subprocess.Popen(
                **command(binary, home, "serve", "--port", str(port)),
                stdout=output,
                stderr=subprocess.STDOUT,
            )
        try:
            deadline = time.monotonic() + 30
            while "is ready" not in log.read_text():
                if process.poll() is not None or time.monotonic() > deadline:
                    raise RuntimeError("Disposable service failed to start")
                time.sleep(0.05)
            yield
        finally:
            process.terminate()
            try:
                assert process.wait(timeout=30) == 0
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
                raise

    def request(pin, api, path="sync", grant=None, body=None, status=200):
        # Pin the certificate from the private local command before sending any secret.
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        tls.check_hostname = False
        tls.verify_mode = ssl.CERT_NONE
        connection = http.client.HTTPSConnection(
            "127.0.0.1", port, context=tls, timeout=15
        )
        try:
            connection.connect()
            cert = connection.sock.getpeercert(binary_form=True)
            if hashlib.sha256(cert).hexdigest() != pin:
                raise RuntimeError("Wrong loopback identity")
            headers = {"X-Mr-Review-Build": api, "Content-Type": "application/json"}
            if grant:
                headers["Authorization"] = "Bearer " + grant["token"]
                for key, value in grant.get("generation", {}).items():
                    headers["X-Mr-Review-" + key.title()] = value
            connection.request(
                "POST" if body is not None else "GET",
                "/api/" + path,
                json.dumps(body) if body is not None else None,
                headers,
            )
            response = connection.getresponse()
            assert response.status == status, (path, response.status, status)
            if status == 200:
                return json.loads(response.read())
        finally:
            connection.close()

    def pair(binary, home, api, name):
        offer = json.loads(cli(binary, home, "pair", "--local"))
        pin = offer["address"].split("#")[1]
        return pin, request(
            pin, api, "pair", body={"deviceName": name, "code": offer["code"]}
        )

    with serve(old, "old"):
        old_pin, legacy = pair(old, "old", OLD_API, "Original")
        review = request(old_pin, OLD_API, grant=legacy)["reviews"][0]["id"]
        draft = {
            "draftID": str(uuid.uuid4()),
            "versionID": str(uuid.uuid4()),
            "payload": base64.b64encode(b"Keep this private draft").decode(),
        }
        request(
            old_pin,
            OLD_API,
            f"reviews/{review}/drafts",
            legacy,
            {"save": {"_0": draft}},
        )
        request(old_pin, NEW_API, grant=legacy, status=426)
        cli(CURRENT, "old", "audit-0011", reject="stopped 0011 home")

    assert json.loads(cli(old, "old", "export-drafts")) == {review: [draft]}
    shutil.copytree(root / "old", root / "backup")
    # Reuse the exact path so the audit finds the backup and checks its binding.
    checkout.rename(root / "original")
    init_checkout()
    cli(CURRENT, "backup", "audit-0011", reject="another registration")
    checkout.rename(root / "other")
    (root / "original").rename(checkout)
    assert "Preserve 1 plan drafts" in cli(CURRENT, "backup", "audit-0011")
    cli(CURRENT, "old", "reset", "--confirm", reject="API mismatch")
    for device in json.loads(cli(old, "old", "devices")):
        cli(old, "old", "revoke", device["id"])
    assert not json.loads(cli(old, "old", "devices"))

    with serve(CURRENT, "new"):
        pin, phone = pair(CURRENT, "new", NEW_API, "Phone")
        assert pin != old_pin
        _, mac = pair(CURRENT, "new", NEW_API, "Mac")
        request(pin, OLD_API, grant=legacy, status=426)
        request(pin, NEW_API, grant={**phone, "token": legacy["token"]}, status=401)
        review = request(pin, NEW_API, grant=phone)["reviews"][0]["id"]

    cli(CURRENT, "new", "reset", "--confirm")
    with serve(CURRENT, "new"):
        for grant in (phone, mac):
            request(pin, NEW_API, grant=grant, status=409)
            change = {"device": grant["generation"]["device"]}
            grant["generation"] = request(pin, NEW_API, "generation", grant, change)
        change = {
            "device": phone["generation"]["device"],
            "replacement": str(uuid.uuid4()),
        }
        accepted = request(pin, NEW_API, "generation", phone, change)

    # Retry after losing the acknowledgement and restarting the service.
    with serve(CURRENT, "new"):
        request(pin, NEW_API, grant=phone, status=409)
        phone["generation"] = request(pin, NEW_API, "generation", phone, change)
        assert phone["generation"] == accepted
        for grant in (phone, mac):
            assert request(pin, NEW_API, grant=grant)["reviews"][0]["id"] == review
    assert page.read_text() == original
    print("0011 backup audit, fresh pairing and recovery after both resets passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "old", type=Path, help="Path to the trusted 0011 mr-review executable"
    )
    args = parser.parse_args()
    if not __debug__:
        parser.error("Run with Python assertions enabled")
    os.umask(0o077)
    with tempfile.TemporaryDirectory() as directory:
        rehearse(args.old.resolve(strict=True), Path(directory).resolve())
