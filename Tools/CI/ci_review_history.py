"""Protect published review records and check the exact Git archive bytes."""

import argparse
import base64
import hashlib
from functools import lru_cache
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from Tools.CI.ci_paths import MR_REVIEW_ROOT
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
            b"checks",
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


def squash_pull(root, payload, base, current, token):
    """Recover lost parents only for a single, verifiable GitHub squash."""
    if payload.get("forced") or payload.get("ref") != "refs/heads/main":
        return None
    if git(root, "show", "-s", "--format=%P", current).decode().strip() != base:
        return None
    # Look up only pushes that introduce decision records.
    if not git(
        root,
        "diff",
        "--name-only",
        "--no-renames",
        "--diff-filter=A",
        base,
        current,
        "--",
        ":(glob)Plans/*/review/checks/*",
    ):
        return None
    repository = payload["repository"]["full_name"]
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repository, re.ASCII):
        raise ValueError("Invalid repository for review history")
    pulls = json.loads(
        subprocess.check_output(
            ["gh", "api", f"repos/{repository}/commits/{current}/pulls?per_page=2"],
            env={**os.environ, "GH_TOKEN": token or ""},
        )
    )
    if len(pulls) != 1:
        return None
    pr = pulls[0]
    if (
        pr["state"] != "closed"
        or not pr["merged_at"]
        or pr["merge_commit_sha"] != current
        or pr["base"]["ref"] != "main"
        or pr["base"]["repo"]["full_name"] != repository
        or (pr["head"]["repo"] or {}).get("full_name") != repository
        or pr["head"]["sha"] == current
    ):
        return None
    head = commit(root, pr["head"]["sha"], token)
    # The base can advance before landing. Reproduce the clean merge, without
    # checking out or running anything from the recovered PR.
    expected = git(root, "merge-tree", "--write-tree", base, head).strip()
    if expected != git(root, "rev-parse", current + "^{tree}").strip():
        return None
    return pr


def verify_lineage(root, event, payload, token=None, replaced=(), inspect=None):
    if git(root, "rev-parse", "--is-shallow-repository").strip() != b"false":
        raise ValueError("Review history requires a full checkout")
    current = git(root, "rev-parse", "HEAD").decode().strip()
    tips = {current}
    edges = set()
    squash = None
    if event == "pull_request":
        pr = payload["pull_request"]
        base = commit(root, pr["base"]["sha"], token)
        head = commit(root, pr["head"]["sha"], token)
        # The default Actions checkout tests the merge. A stale payload or
        # unrelated checkout must not pass just because both archives are empty.
        for parent in (base, head):
            git(root, "merge-base", "--is-ancestor", parent, current)
            edges.add((parent, current))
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
        if inspect:
            squash = squash_pull(root, payload, base, current, token)
        if squash:
            head = squash["head"]["sha"]
            tips.add(head)
            replaced = replaced_heads(
                {"repository": payload["repository"], "number": squash["number"]}, token
            )
    elif event in {"workflow_dispatch", "schedule"}:
        # A nightly or manual run can start after main moves. Check the chosen
        # commit and its parents without comparing it to newer changes.
        base = git(root, "merge-base", "origin/main", current).decode().strip()
        parents = git(root, "rev-list", "-1", "--parents", current).decode().split()[1:]
        edges.update((parent, current) for parent in parents)
    else:
        raise ValueError("Unsupported history event")
    if event == "pull_request" or squash:
        for sha in replaced:
            previous = commit(root, sha, token)
            edges.add((previous, head))
            tips.add(previous)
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
        if squash and child == current:
            parents.append(head)
        if inspect:
            inspect(child, parents)
        for parent in parents:
            require_preserved(root, versions(parent), versions(child), child)
    for parent, child in sorted(edges):
        require_preserved(root, versions(parent), versions(child), child)
    if inspect and (event == "pull_request" or squash):
        # Replay every displaced head above, but rank receipts only on the PR
        # being landed. A rebase can introduce the same receipt twice and Git
        # can visit the displaced copy after its replacement's newer decisions.
        landed = git(root, "rev-list", current, head, "^" + base).decode().splitlines()
        inspect(current, [base], landed=set(landed))
    return current


def plan_files(root, tree, series):
    paths = {}
    for row in git(
        root, "ls-tree", "-rz", tree, "--", b":(literal)Plans/" + series + b"/"
    ).split(b"\0"):
        if not row:
            continue
        meta, raw = row.split(b"\t", 1)
        mode, kind, oid = meta.split()
        if (
            kind != b"blob"
            or mode not in (b"100644", b"100755")
            or any(
                part in (b"", b".", b"..") or b"\\" in part for part in raw.split(b"/")
            )
        ):
            raise ValueError(f"Unsafe review input {raw!r}")
        paths[raw] = oid
    return paths


def complete_status(body):
    """Read the status field, skipping examples in fenced code."""
    fence = None
    for line in body.splitlines():
        if fence:
            if re.fullmatch(rb" {0,3}" + fence + rb"[ \t]*", line):
                fence = None
            continue
        marker = re.match(rb" {0,3}(`{3,}|~{3,})", line)
        if marker:
            run = marker[1]
            fence = run[:1] + b"{" + str(len(run)).encode() + b",}"
            continue
        field = line.replace(b"**", b"").decode("utf-8").strip()
        match = re.match(
            r"^(?:[-*]\s+)?status(?:\s*[:·—-]\s*|\s+)(`?)([a-z]+)\b\1", field, re.I
        )
        if match:
            return match[2].lower() == "complete"
    return False


def new_claims(root, tree, parents, *, introductions=None):
    # A merge inherits either parent's decisions. A later reopening must
    # invalidate live clearance without retroactively corrupting an old claim.
    # Existing named histories predate discussion and contain completed
    # deliveries. A series opts into the decision guard at its first event
    # or check. Preserve older completions across that transition.
    current = inventory(root, tree)[0]
    prior = [inventory(root, parent)[0] for parent in parents]
    claims = []
    for series in {
        path.split(b"/")[1] for path in current if path.split(b"/")[3] != b"versions"
    }:
        prefix = b"Plans/" + series + b"/"
        checks = prefix + b"review/checks/"
        completed = {}
        records = {}
        for path, oid in current.items():
            if not path.startswith(checks) or any(path in old for old in prior):
                continue
            claim = json.loads(git(root, "cat-file", "blob", oid))
            key = (series.decode(), path[len(checks) :].decode().removesuffix(".json"))
            records[key] = claim
            if claim["decision"] == "completion":
                completed.setdefault(claim["scope"], []).append(key)

        def finished(revision):
            result = set()
            for path, oid in plan_files(root, revision, series).items():
                name = path[len(prefix) :]
                if not re.fullmatch(rb"[0-9][0-9][a-z]*-[^/]+\.md", name):
                    continue
                body = git(root, "cat-file", "blob", oid)
                if complete_status(body):
                    result.add(name.decode())
            return result

        added = finished(tree).difference(*(finished(parent) for parent in parents))
        if added - completed.keys() and "series" not in completed:
            raise ValueError(
                f"New completion in {series!r} at {tree} needs a matching review check"
            )
        if introductions is not None:
            # Earlier decisions have already been scheduled against their own
            # commits. Recheck the last applicable receipt for each newly
            # completed page on the landed tree, including governing sources.
            selected = {
                max(
                    completed.get(page, []) + completed.get("series", []),
                    key=introductions.__getitem__,
                )
                for page in added
            }
        else:
            selected = records.keys()
        for key in selected:
            for reference in records[key]["github"]["evidence"]:
                if reference.startswith("Source "):
                    source, expected = reference[7:].rsplit(" ", 1)
                    actual = hashlib.sha256(
                        git(root, "cat-file", "blob", f"{tree}:{source}")
                    ).hexdigest()
                    if actual != expected:
                        raise ValueError(f"Changed governing source {source} at {tree}")
            claims.append(key)
    return claims


def export(root, tree, destination, *, selected=()):
    entries, files = inventory(root, tree)
    if not entries:
        return False
    series = {path.split(b"/")[1] for path in entries}
    if selected:
        series = {name.encode() for name in selected}
        for name in series:
            files.update(plan_files(root, tree, name))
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
    pending = {}

    def inspect(tree, parents, *, landed=None):
        introductions = None
        if landed is not None:
            introductions = {
                key: order
                for order, (revision, claims) in enumerate(pending.items())
                if revision in landed
                for key in claims
            }
        claims = new_claims(root, tree, parents, introductions=introductions)
        if claims:
            pending.setdefault(tree, set()).update(claims)

    if args.staged:
        tree = git(root, "write-tree").decode().strip()
        old, new = inventory(root, "HEAD")[0], inventory(root, tree)[0]
        require_preserved(root, old, new, "the staged tree")
        inspect(tree, ["HEAD"])
    else:
        event = os.environ["GITHUB_EVENT_NAME"]
        payload = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
        replaced = replaced_heads(payload, token) if event == "pull_request" else ()
        tree = verify_lineage(root, event, payload, token, replaced, inspect)
    with tempfile.TemporaryDirectory() as folder:
        archive = Path(folder)
        if not export(root, tree, archive) and not args.test:
            print("No tracked review records yet. Verified the empty baseline.")
            return
        (archive / "Plans").mkdir(exist_ok=True)
        checks = []
        for index, (revision, claims) in enumerate(pending.items()):
            name = f"checked-{index}"
            export(
                root,
                revision,
                archive / name,
                selected={series for series, _ in claims},
            )
            checks.extend((name, series, identity) for series, identity in claims)
        if args.linux:
            # The validator has no dependency on the Apple project or the service.
            subprocess.run(
                [
                    "docker",
                    "run",
                    "--rm",
                    "-v",
                    f"{root}/{MR_REVIEW_ROOT}:/sources:ro",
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
                swift run --package-path Portable --disable-automatic-resolution mr-review-check check-all /archive
                shift
                while [ "$#" -gt 0 ]; do
                    swift run --package-path Portable --disable-automatic-resolution mr-review-check check-claim "/archive/$1" "$2" "$3"
                    shift 3
                done""",
                    "check",
                    "test" if args.test else "validate",
                    *(arg for check in checks for arg in check),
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
                        f"{MR_REVIEW_ROOT}/Portable",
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
                    f"{MR_REVIEW_ROOT}/Portable",
                    "--disable-automatic-resolution",
                    "mr-review-check",
                    "check-all",
                    folder,
                ],
                cwd=root,
                check=True,
            )

            for name, series, identity in checks:
                subprocess.run(
                    [
                        "swift",
                        "run",
                        "--package-path",
                        f"{MR_REVIEW_ROOT}/Portable",
                        "--disable-automatic-resolution",
                        "mr-review-check",
                        "check-claim",
                        str(archive / name),
                        series,
                        identity,
                    ],
                    cwd=root,
                    check=True,
                )


if __name__ == "__main__":
    try:
        main()
    except (KeyError, ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"Cannot verify Mr Review history: {error}")
