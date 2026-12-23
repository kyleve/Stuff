"""Read bounded CI diagnostics without extracting files from untrusted jobs."""

from dataclasses import dataclass
from io import BytesIO
import json
from pathlib import PurePosixPath
import stat
import subprocess
from tempfile import TemporaryFile
from threading import Timer
from time import monotonic
from urllib.error import HTTPError
from urllib.request import build_opener
from zipfile import BadZipFile, ZipFile, ZIP_DEFLATED, ZIP_STORED
import zlib

from Tools.Shared.CircleCI.Sources.circleci_pipeline import (
    ArtifactRedirects,
    artifact_url,
    uuid,
)


MAX_RECORD = 256 * 1024
MAX_ARCHIVE = 2 * MAX_RECORD
REPOSITORY = "kyleve/Stuff"


def _unique(items):
    values = dict(items)
    if len(values) != len(items):
        raise ValueError("Ambiguous JSON object")
    return values


def _read(data):
    if len(data) > MAX_RECORD:
        return {}
    value = json.loads(data, object_pairs_hook=_unique)
    return value if isinstance(value, dict) else {}


def _download(command, limit):
    # A malicious job can publish a very large ZIP or artifact list. Stop
    # reading at the limit, even if its advertised size was smaller.
    with (
        TemporaryFile() as errors,
        subprocess.Popen(command, stdout=subprocess.PIPE, stderr=errors) as process,
    ):
        timer = Timer(60, process.kill)
        timer.start()
        try:
            data = process.stdout.read(limit + 1)
            if len(data) > limit:
                process.kill()
                return b""
            if process.wait():
                errors.seek(0)
                text = errors.read(4096)
                if (
                    command[0] == "circleci"
                    and process.returncode == 5
                    and b'"artifacts.not_found"' in text
                ):
                    return b""
                if command[0] == "gh" and (b"HTTP 404" in text or b"HTTP 410" in text):
                    return b""
                raise subprocess.CalledProcessError(process.returncode, command)
            return data
        finally:
            timer.cancel()


def _body(stream):
    # The socket timeout only bounds one idle read. A slow trickle of data
    # must not keep an audit open indefinitely.
    deadline = monotonic() + 30
    data = bytearray()
    while len(data) <= MAX_RECORD:
        if monotonic() > deadline:
            raise TimeoutError("Timed out reading a CircleCI decision")
        chunk = stream.read1(MAX_RECORD + 1 - len(data))
        if not chunk:
            return _read(data)
        data.extend(chunk)
    return {}


def circle_records(job, filenames):
    """List one immutable job and fetch only the exact records used by this audit."""
    entries = _download(["circleci", "artifact", uuid(job), "--json"], MAX_ARCHIVE)
    result = {}
    try:
        items = json.loads(entries, object_pairs_hook=_unique)
        if not isinstance(items, list):
            return {}
        for name in filenames:
            matches = [i for i in items if i["path"] == f"comparison/{name}"]
            if len(matches) != 1:
                continue
            try:
                url = artifact_url(matches[0]["url"])
                with build_opener(ArtifactRedirects).open(url, timeout=20) as stream:
                    result[name] = _body(stream)
            except HTTPError as error:
                error.close()
                if error.code not in (404, 410):
                    raise OSError(f"CircleCI artifact HTTP {error.code}") from None
            except (KeyError, TypeError, ValueError, RecursionError):
                continue
    except (KeyError, TypeError, ValueError, RecursionError):
        return {}
    return result


def github_records(artifact, filenames):
    identifier = artifact.get("id")
    size = artifact.get("size_in_bytes")
    if (
        type(identifier) is not int
        or identifier <= 0
        or type(size) is not int
        or not 0 < size <= MAX_ARCHIVE
        or artifact.get("expired") is not False
    ):
        return {}
    url = f"repos/{REPOSITORY}/actions/artifacts/{identifier}/zip"
    data = _download(["gh", "api", url], MAX_ARCHIVE)
    try:
        with ZipFile(BytesIO(data)) as archive:
            entries = archive.infolist()
            names = {item.filename for item in entries}
            if not names <= set(filenames) or len(names) != len(entries):
                return {}
            result = {}
            for item in entries:
                if (
                    item.orig_filename != item.filename
                    or stat.S_IFMT(item.external_attr >> 16) not in (0, stat.S_IFREG)
                    or item.compress_type not in (ZIP_DEFLATED, ZIP_STORED)
                    or item.file_size > MAX_RECORD
                ):
                    return {}
                with archive.open(item) as stream:
                    result[item.filename] = _read(stream.read(MAX_RECORD + 1))
            return result
    except (
        BadZipFile,
        EOFError,
        NotImplementedError,
        RuntimeError,
        ValueError,
        zlib.error,
    ):
        return {}


VIOLATIONS = {"invalid_policy", "unsafe_omission"}
FALLBACKS = VIOLATIONS | {
    "unavailable_evidence",
    "unavailable_models",
    "checkout_mismatch",
    "unowned",
    "unavailable",
    "unsafe_mode",
}
FULL_REASONS = VIOLATIONS | {
    "unsafe_mode",
    "global_input",
    "declared_consumer",
    "unavailable_evidence",
    "checkout_mismatch",
}
PREVIEW = {
    "invalid_policy",
    "unsafe_omission",
    "unavailable",
    "unavailable_evidence",
    "unowned",
    "unsafe_mode",
    "global",
    "declaration",
}
SKIPS = {
    "architecture",
    "documentation",
    "independent",
    "reused",
    "sites",
    "tools",
    # A reporting window can span both versions of site selection.
    "mosaic",
    "web",
}


@dataclass(frozen=True)
class Decision:
    stage: str
    scope: str
    reason: str
    examples: tuple
    url: str

    @property
    def fallback(self):
        return self.reason in FALLBACKS


def _known_reason(provider, stage, scope, reason):
    if stage == "classification":
        return (
            (scope == "full" and reason in FULL_REASONS | {"unavailable_models"})
            or (scope == "native" and reason in {"native", "unsafe_mode"})
            or (scope in SKIPS | {"review"} and scope == reason)
        )
    if stage in {"setup", "continuation"}:
        return (
            (scope == "full" and reason in FULL_REASONS)
            or (scope == "skip" and reason in SKIPS)
            or (scope == "candidate" and reason in {"native", "unsafe_mode"})
            or (scope == "mr_review" and reason == "review")
        )
    if stage == "preflight":
        return scope in {"candidate", "full"} and reason in {
            "invalid_policy",
            "unavailable_evidence",
        }
    if stage in {"inventory", "audit"}:
        return scope == "full" and reason in (
            PREVIEW | {"inventory"}
            if provider == "github"
            else {"invalid_policy", "unavailable_evidence"}
        )
    if stage == "preview":
        return (scope == "full" and reason in PREVIEW) or (
            scope in {"affected", "empty"} and scope == reason
        )
    if stage == "builder":
        # Compare-only policies can run all workers after an affected preview.
        return (
            scope == "full" and reason in PREVIEW | {"setup_full", "affected", "empty"}
        ) or (scope == "affected" and reason in {"affected", "empty"})
    return False


def decision(record, identity, stages, url):
    """Return no attribution when even one immutable marker or reason is unknown."""
    if not record or type(record.get("version")) is not int or record["version"] != 1:
        return None
    if any(record.get(key) != value for key, value in identity.items()):
        return None
    if record.get("policy_revision") != identity["checkout"]:
        return None
    stage, scope, reason = (
        record.get(k) for k in ("stage", "requested_scope", "reason")
    )
    examples = record.get("examples")
    if (
        not all(isinstance(x, str) for x in (stage, scope, reason))
        or stage not in stages
        or not _known_reason(identity["provider"], stage, scope, reason)
        or not isinstance(examples, list)
        or len(examples) > 5
    ):
        return None
    for path in examples:
        if not isinstance(path, str) or not 0 < len(path) <= 240:
            return None
        name = PurePosixPath(path)
        if name.is_absolute() or ".." in name.parts or not name.parts:
            return None
    return Decision(stage, scope, reason, tuple(examples), url)
