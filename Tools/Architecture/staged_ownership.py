"""Check native reference paths in the final Git index without reading images."""

import os
import subprocess
import sys

from Tools.Apple.input_paths import NATIVE_ROOTS, check_spelling, reference_sources
from Tools.Architecture import ownership_rules as rules
from Tools.repository import TEST_PROJECT_MANIFEST
from Tools.Testing import snapshot_shards


def git(*args, data=b""):
    return subprocess.check_output(
        ["git", "--no-replace-objects", *args],
        input=data,
        env=dict(os.environ, GIT_NO_LAZY_FETCH="1", GIT_ALLOW_PROTOCOL=""),
    )


def staged_blobs():
    # Against an empty tree this yields the entire proposed commit, even on
    # an unborn branch. ls-files would also give us intent-to-add placeholders.
    empty = git("hash-object", "-t", "tree", "--stdin").strip()
    records = git(
        "diff-index",
        "--cached",
        "--raw",
        "--no-abbrev",
        "--no-renames",
        "--ita-invisible-in-index",
        "--ignore-submodules=none",
        "-z",
        empty,
        "--",
    ).split(b"\0")
    blobs = {}
    for header, name in zip(records[::2], records[1::2]):
        _, mode, _, blob, status = header.split()
        path = os.fsdecode(name)
        if status != b"A":
            raise ValueError(f"{path}: resolve unmerged entries before committing")
        blobs[path] = blob if mode in (b"100644", b"100755") else None
    return blobs


def check_inputs(files, roots):
    # update-index can name a missing object. Check the native inputs in one
    # batch without looking up unrelated files in a partial clone.
    prefixes = NATIVE_ROOTS + tuple(root + "/" for root in roots)
    objects = {}
    for path, blob in files.items():
        if path.startswith(prefixes) or path == rules.CONFIG:
            if blob is None:
                raise ValueError(f"{path}: expected a regular staged file")
            objects[blob] = path
    types = git(
        "cat-file", "--batch-check=%(objecttype)", "--buffer", data=b"\n".join(objects)
    ).splitlines()
    if len(types) != len(objects):
        raise ValueError("Incomplete staged object list")
    for path, kind in zip(objects.values(), types):
        if kind != b"blob":
            raise ValueError(f"{path}: missing staged blob. Stage the file again.")


def check():
    files = staged_blobs()
    check_spelling(files)
    manifest = str(TEST_PROJECT_MANIFEST)
    if not files.get(manifest):
        raise ValueError(f"Stage {manifest} to declare the snapshot targets.")
    text = git("cat-file", "blob", files[manifest]).decode()
    roots = snapshot_shards.snapshot_source_roots(text)
    check_inputs(files, roots)
    entries = {}
    if rules.CONFIG in files:
        entries = rules.exceptions(git("cat-file", "blob", files[rules.CONFIG]), files)
    findings = (
        rules.missing_suite(path, suite)
        for path, _, suite in reference_sources(files, roots)
        if suite not in files
    )
    return rules.report(findings, entries, staged=True)


if __name__ == "__main__":
    try:
        if not check():
            sys.exit(1)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"staged ownership: {error}")
