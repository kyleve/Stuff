"""Protect published review records and check the exact Git archive bytes."""

import argparse
import base64
from functools import lru_cache
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from Tools.repository import repository_root


def git(root, *args, env=None):
    return subprocess.check_output(
        ["git", "--no-replace-objects", *args], cwd=root, env=env
    )


def commit(root, sha, token=None):
    if not re.fullmatch("[0-9a-f]{40}", sha or "") or not int(sha, 16):
        raise ValueError("Missing required review history commit")
    if subprocess.run(
        ["git", "--no-replace-objects", "cat-file", "-e", sha],
        cwd=root,
        stderr=subprocess.DEVNULL,
    ).returncode:
        # A force push can leave the previous PR head outside the fetched refs.
        # Scope credentials to this fetch and keep them out of arguments and builds.
        env = os.environ.copy()
        if token:
            auth = base64.b64encode(f"x-access-token:{token}".encode()).decode()
            env.update(
                GIT_CONFIG_COUNT="1",
                GIT_CONFIG_KEY_0="http.https://github.com/.extraheader",
                GIT_CONFIG_VALUE_0=f"AUTHORIZATION: basic {auth}",
            )
        env["GIT_TERMINAL_PROMPT"] = "0"
        git(
            root,
            "-c",
            "http.followRedirects=false",
            "fetch",
            "--no-tags",
            "origin",
            sha,
            env=env,
        )
    if git(root, "cat-file", "-t", sha).strip() != b"commit":
        raise ValueError(f"Expected commit {sha}")
    return sha


def inventory(root, tree):
    entries, files = {}, {}
    directories, parents = set(), set()
    for row in git(root, "ls-tree", "-rtz", tree, "--", "Plans").split(b"\0"):
        if not row:
            continue
        meta, raw = row.split(b"\t", 1)
        parts = raw.split(b"/")
        mode, kind, oid = meta.split()
        overview = len(parts) == 3 and parts[2] == b"README.md"
        collection = parts[3] if len(parts) >= 4 and parts[2] == b"review" else None
        if not overview and collection not in (
            b"versions",
            b"threads",
            b"guidance",
            b"evidence",
        ):
            continue
        if any(part in (b"", b".", b"..") or b"\\" in part for part in parts):
            raise ValueError(f"Unsafe plan path {raw!r} in {tree}")
        if raw in files or raw in directories:
            raise ValueError(f"Duplicate plan path {raw!r} in {tree}")
        if overview:
            if mode in (b"100644", b"100755"):
                files[raw] = oid
            continue
        parents.add(raw.rsplit(b"/", 1)[0])
        if kind == b"tree":
            directories.add(raw)
            if collection != b"versions" and len(parts) > 4:
                raise ValueError(f"Unexpected review directory {raw!r} in {tree}")
            if len(parts) == 5:
                # A Git tree ID covers names, modes, contents and extra descendants.
                entries[raw] = oid
        elif collection != b"versions" and len(parts) == 5 and mode == b"100644":
            entries[raw] = files[raw] = oid
        elif collection == b"versions" and len(parts) > 5 and mode == b"100644":
            files[raw] = oid
        else:
            raise ValueError(f"Unexpected archive entry {raw!r} in {tree}")
    # Git plumbing can create empty trees even though git add cannot.
    # They would otherwise disappear from the exported filesystem.
    if directories - parents:
        raise ValueError(
            f"Empty archive directory {min(directories - parents)!r} in {tree}"
        )
    return entries, files


def require_preserved(root, old, new, child):
    for path, oid in old.items():
        current = new.get(path)
        if current == oid:
            continue
        # Only discussions grow in place. The portable decoder checks frame
        # boundaries and event history on export. Compare raw bytes here so
        # even a completely valid replacement history cannot erase a message.
        if current and path.split(b"/")[3] in (b"threads", b"guidance"):
            if git(root, "cat-file", "blob", current).startswith(
                git(root, "cat-file", "blob", oid)
            ):
                continue
        raise ValueError(
            f"Review history removed or rewritten at {child}: {path!r}. Restore it and append a correction."
        )


def replaced_heads(payload, token):
    # The event's "before" forgets an abandoned head after one more push.
    # Ask for every prior force push, including on reopen and rerun.
    owner, name = payload["repository"]["full_name"].split("/")
    query = """query($owner:String!, $name:String!, $number:Int!, $endCursor:String) {
      repository(owner:$owner, name:$name) {
        pullRequest(number:$number) {
          timelineItems(first:100, after:$endCursor, itemTypes:[HEAD_REF_FORCE_PUSHED_EVENT]) {
            nodes { ... on HeadRefForcePushedEvent { beforeCommit { oid } } }
            pageInfo { hasNextPage endCursor }
          }
        }
      }
    }"""
    pages = json.loads(
        subprocess.check_output(
            [
                "gh",
                "api",
                "graphql",
                "--paginate",
                "--slurp",
                "-f",
                "query=" + query,
                "-f",
                "owner=" + owner,
                "-f",
                "name=" + name,
                "-F",
                f"number={payload['number']}",
            ],
            env={**os.environ, "GH_TOKEN": token or ""},
        )
    )
    if not pages:
        raise ValueError("Missing PR force-push evidence")
    heads = set()
    for index, page in enumerate(pages):
        if page.get("errors"):
            raise ValueError("Incomplete PR timeline")
        items = page["data"]["repository"]["pullRequest"]["timelineItems"]
        if items["pageInfo"]["hasNextPage"] is not (index + 1 < len(pages)):
            raise ValueError("Incomplete PR timeline pagination")
        for node in items["nodes"]:
            if not node or not node.get("beforeCommit"):
                raise ValueError("Unavailable previous PR head")
            heads.add(node["beforeCommit"]["oid"])
    return heads


def verify_lineage(root, event, payload, token=None, replaced=()):
    if git(root, "rev-parse", "--is-shallow-repository").strip() != b"false":
        raise ValueError("Review history requires a full checkout")
    current = git(root, "rev-parse", "HEAD").decode().strip()
    tips = {current}
    edges = set()
    if event == "pull_request":
        pr = payload["pull_request"]
        base = commit(root, pr["base"]["sha"], token)
        head = commit(root, pr["head"]["sha"], token)
        # The default Actions checkout tests the merge. A stale payload or
        # unrelated checkout must not pass just because both archives are empty.
        for parent in (base, head):
            git(root, "merge-base", "--is-ancestor", parent, current)
            edges.add((parent, current))
        for sha in replaced:
            previous = commit(root, sha, token)
            edges.add((previous, head))
            tips.add(previous)
        if payload.get("action") == "synchronize" or payload.get("before"):
            previous = commit(root, payload.get("before"), token)
            edges.add((previous, head))
            # A force-pushed head can no longer be reached from the merge.
            # Check its available edges too, even when an earlier run was cancelled.
            tips.add(previous)
    elif event == "push":
        base = commit(root, payload.get("before"), token)
        if payload.get("after") != current:
            raise ValueError("Checkout does not match the pushed commit")
        edges.add((base, current))
    elif event == "workflow_dispatch":
        # A manual run may check a historical commit. Compare only its own
        # parents and branch history, never a newer unrelated mainline tree.
        base = git(root, "merge-base", "origin/main", current).decode().strip()
        parents = git(root, "rev-list", "-1", "--parents", current).decode().split()[1:]
        edges.update((parent, current) for parent in parents)
    else:
        raise ValueError("Unsupported history event")
    for tip in tips:
        git(root, "merge-base", base, tip)

    @lru_cache(maxsize=128)
    def versions(tree):
        return inventory(root, tree)[0]

    # Check older parents first. If an edit was later reverted, report the
    # offending commit rather than the one that restored the original bytes.
    for line in (
        git(
            root,
            "rev-list",
            "--parents",
            "--topo-order",
            "--reverse",
            *sorted(tips),
            "^" + base,
        )
        .decode()
        .splitlines()
    ):
        child, *parents = line.split()
        for parent in parents:
            require_preserved(root, versions(parent), versions(child), child)
    for parent, child in sorted(edges):
        require_preserved(root, versions(parent), versions(child), child)
    return current


def export(root, tree, destination):
    entries, files = inventory(root, tree)
    if not entries:
        return False
    series = {path.split(b"/")[1] for path in entries}
    for raw, oid in files.items():
        if raw.split(b"/")[1] not in series:
            continue
        path = destination / raw.decode()
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("xb") as stream:
            # Read the blob directly. Unstaged copies, smudge filters and
            # export-ignore attributes must never repair an incomplete commit.
            subprocess.run(
                ["git", "--no-replace-objects", "cat-file", "blob", oid],
                cwd=root,
                stdout=stream,
                check=True,
            )
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--staged",
        action="store_true",
        help="check the index against HEAD before committing",
    )
    parser.add_argument(
        "--linux", action="store_true", help="build in the pinned Ubuntu Swift image"
    )
    parser.add_argument(
        "--test",
        action="store_true",
        help="also run portable tests, even before adoption",
    )
    args = parser.parse_args()
    root = repository_root(__file__)
    token = os.environ.pop("REVIEW_FETCH_TOKEN", None)
    if args.staged:
        tree = git(root, "write-tree").decode().strip()
        old, new = inventory(root, "HEAD")[0], inventory(root, tree)[0]
        require_preserved(root, old, new, "the staged tree")
    else:
        event = os.environ["GITHUB_EVENT_NAME"]
        payload = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
        replaced = replaced_heads(payload, token) if event == "pull_request" else ()
        tree = verify_lineage(root, event, payload, token, replaced)
    with tempfile.TemporaryDirectory() as folder:
        archive = Path(folder)
        if not export(root, tree, archive) and not args.test:
            print("No tracked review records yet. Verified the empty baseline.")
            return
        (archive / "Plans").mkdir(exist_ok=True)
        if args.linux:
            # The validator has no dependency on the Apple project or the service.
            subprocess.run(
                [
                    "docker",
                    "run",
                    "--rm",
                    "-v",
                    f"{root}/MrReview:/sources:ro",
                    "-v",
                    f"{archive}:/archive:ro",
                    "swift:6.4.2-noble@sha256:97b9d09f1e922ee794067ea8eec4874083c97d2d5027a6a409e398d82ebca016",
                    "bash",
                    "-ec",
                    """apt-get update -qq && apt-get install -y -qq libssl-dev git
                mkdir -p /build && cd /build
                for package in API Portable; do
                    mkdir "$package"
                    cp -R /sources/"$package"/{Package.swift,Sources,Tests} "$package/"
                done
                cp /sources/Portable/Package.resolved Portable/
                if [ "$1" = test ]; then swift test --package-path Portable --disable-automatic-resolution; fi
                swift run --package-path Portable --disable-automatic-resolution mr-review-check check-all /archive""",
                    "check",
                    "test" if args.test else "validate",
                ],
                check=True,
            )
        else:
            if args.test:
                subprocess.run(
                    [
                        "swift",
                        "test",
                        "--package-path",
                        "MrReview/Portable",
                        "--disable-automatic-resolution",
                    ],
                    cwd=root,
                    check=True,
                )
            subprocess.run(
                [
                    "swift",
                    "run",
                    "--package-path",
                    "MrReview/Portable",
                    "--disable-automatic-resolution",
                    "mr-review-check",
                    "check-all",
                    folder,
                ],
                cwd=root,
                check=True,
            )


if __name__ == "__main__":
    try:
        main()
    except (KeyError, ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"Cannot verify Mr Review history: {error}")
