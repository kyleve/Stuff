"""Select validation for PRs and main pushes, defaulting to full CI."""

import argparse
from dataclasses import dataclass
from fnmatch import fnmatchcase
import os
import re
import subprocess
import sys

from Tools.ci_followup import validated_followup
from Tools.ci_merge_validation import MissingMergeEvidence, validated_merge
from Tools.ci_paths import (
    TLA_ROOT,
    documentation_path,
    mr_review_path,
    subway_mosaic_path,
    where_core_test_path,
    where_tla_spec,
)
from Tools.repository import repository_root


MOSAIC_BROWSER_INPUTS = {
    "package.json",
    "package-lock.json",
    ".npmrc",
    ".mise.toml",
    ".github/workflows/ci.yml",
    "Tools/ci_changes.py",
    "Tools/ci_paths.py",
    "Tools/astro_site.py",
    "Tools/prototype.py",
    "prototype",
}

INSTALLER_PREFLIGHT_INPUTS = (
    "Project.swift",
    "Apps/*",
    "Tests/Project.swift",
    "Workspace.swift",
    "Package.swift",
    "Package.resolved",
    "Tuist.swift",
    "Tuist/*",
    "ide",
    "signing",
    "Tools/repository.rb",
    "Tools/InstallerKit/installer_apps.py",
    "Tools/InstallerKit/circleci_archive.py",
    "Tools/InstallerKit/circleci_distribution.py",
    "Tools/InstallerKit/signing_*",
    ".github/installer-*",
    ".github/workflows/installer-distribut*.yml",
    ".github/workflows/ci.yml",
    ".circleci/*.yml",
    ".mise.toml",
    ".xcode-version",
    "Gemfile*",
    "Tools/ci_changes.py",
    "Tools/ci_paths.py",
)


@dataclass(frozen=True)
class Decision:
    skip_validation: bool
    reason: str
    run_boundary_tests: bool = True
    run_installer_preflight: bool = True
    mr_review_only: bool = False
    subway_mosaic_only: bool = False
    run_mosaic_browser: bool = True
    where_core_only: bool = False
    tla_only: bool = False
    tla_specs: tuple[str, ...] = ()
    # An error or unavailable input can also request full CI. Only a
    # successfully classified, nonempty change can reuse a previous run.
    can_reuse: bool = False


def diff_inputs(raw_diff, scope="PR"):
    """Classify documentation and targeted validation in the full raw diff."""
    if not raw_diff:
        return Decision(False, f"Empty {scope} diff. Running full CI.")
    fields = raw_diff.split(b"\0")
    if fields.pop() != b"" or len(fields) % 2:
        raise ValueError("Incomplete Git diff")
    docs_only = True
    within_review = True
    within_mosaic = True
    within_where_tests = True
    where_core_tests = False
    specs = set()
    mosaic_browser = False
    boundary_tests = False
    installer_preflight = False
    for index in range(0, len(fields), 2):
        metadata = fields[index].split()
        if (
            len(metadata) != 5
            or not metadata[0].startswith(b":")
            or metadata[4] not in (b"A", b"M", b"D", b"T")
            or not fields[index + 1]
        ):
            raise ValueError("Unexpected Git diff record")
        # Check both modes even on documentation paths. A deletion or mode
        # change can remove an executable, symlink, or submodule.
        modes = (metadata[0][1:], metadata[1])
        path = os.fsdecode(fields[index + 1])
        if path.startswith("Where/RegionKit/Tools/") or path in {
            ".github/workflows/ci.yml",
            ".mise.toml",
            "Tools/ci_changes.py",
            "Tools/ci_paths.py",
        }:
            boundary_tests = True
        if any(fnmatchcase(path, pattern) for pattern in INSTALLER_PREFLIGHT_INPUTS):
            installer_preflight = True
        regular = all(mode in (b"000000", b"100644") for mode in modes)
        if regular and documentation_path(path):
            continue
        docs_only = False
        spec = where_tla_spec(path)
        if regular and spec:
            # Mixed changes still need to check every affected model.
            specs.add(spec)
        elif regular and where_core_test_path(path):
            where_core_tests = True
        else:
            within_where_tests = False
        # A mixed PR still needs the editor's browser suite. Workspace
        # manifests share the root npm install even across unrelated sites.
        if (
            path.startswith("SubwayMosaic/")
            or path.endswith("/package.json")
            or path in MOSAIC_BROWSER_INPUTS
        ):
            mosaic_browser = True
        if not regular or not subway_mosaic_path(path):
            within_mosaic = False
        # The launcher is executable. A symlink or submodule can reach outside
        # the product, so neither side of such a change can narrow validation.
        if not mr_review_path(path) or any(
            mode not in (b"000000", b"100644", b"100755") for mode in modes
        ):
            within_review = False
    if docs_only:
        return Decision(
            True,
            f"The complete {scope} diff changes only documentation.",
            run_boundary_tests=False,
            run_installer_preflight=False,
            run_mosaic_browser=False,
        )
    if within_review:
        return Decision(
            False,
            f"Only Mr Review and documentation changed in the {scope}. Running Mr Review tests.",
            run_boundary_tests=False,
            run_installer_preflight=False,
            mr_review_only=True,
            can_reuse=True,
            run_mosaic_browser=False,
        )
    if within_mosaic:
        return Decision(
            False,
            f"Only Subway Mosaic and documentation changed in the {scope}. Running Subway Mosaic checks.",
            run_boundary_tests=False,
            run_installer_preflight=False,
            subway_mosaic_only=True,
            can_reuse=True,
        )
    if within_where_tests:
        selected = "WhereCore tests" if where_core_tests else "Where specifications"
        if where_core_tests and specs:
            selected += " and Where specifications"
        return Decision(
            False,
            f"Running {selected} for the {scope}.",
            run_boundary_tests=False,
            run_installer_preflight=False,
            run_mosaic_browser=False,
            where_core_only=where_core_tests,
            tla_only=not where_core_tests,
            can_reuse=True,
            tla_specs=tuple(sorted(specs)),
        )
    return Decision(
        False,
        f"The {scope} includes inputs outside a single supported product. Running full CI.",
        run_boundary_tests=boundary_tests,
        run_installer_preflight=installer_preflight,
        run_mosaic_browser=mosaic_browser,
        can_reuse=True,
        tla_specs=tuple(sorted(specs)),
    )


def check_tla_inputs(root, head, decision):
    # Check the event tree, including unchanged manifests. CircleCI only
    # checks out Tools and .circleci when selecting work.
    paths = {name: set() for name in decision.tla_specs}
    unsafe = set()
    tree = subprocess.check_output(
        ["git", "ls-tree", "-r", "-z", head, "--", TLA_ROOT],
        cwd=root,
        stderr=subprocess.PIPE,
        timeout=10,
    )
    for record in tree.split(b"\0"):
        if not record:
            continue
        metadata, path = record.split(b"\t", 1)
        name, _, filename = os.fsdecode(path).removeprefix(TLA_ROOT).partition("/")
        if name in paths:
            if not metadata.startswith(b"100644 blob "):
                unsafe.add(name)
            paths[name].add(filename)
    if unsafe or any("manifest.json" not in files for files in paths.values()):
        # Do not invoke a deleted concern or follow a symlink. If a model
        # remains without its manifest, let ./tla-check report that error.
        surviving = tuple(
            name
            for name, files in paths.items()
            if name not in unsafe
            and any(
                file.endswith((".tla", ".cfg")) or file == "manifest.json"
                for file in files
            )
        )
        return Decision(
            False,
            "A Where specification was removed or has unsafe inputs. Running full CI.",
            tla_specs=surviving,
        )
    return decision


def raw_diff(root, revisions):
    return subprocess.check_output(
        [
            "git",
            "diff",
            "--raw",
            "-z",
            "--no-renames",
            "--no-ext-diff",
            "--no-textconv",
            revisions,
            "--",
        ],
        cwd=root,
        stderr=subprocess.PIPE,
        timeout=60,
    )


def classify_diff(root, base, head, *, pull_request):
    scope = "PR" if pull_request else "push"
    try:
        if not all(re.fullmatch(r"[0-9a-fA-F]{40}", sha) for sha in (base, head)):
            raise ValueError("Missing commit identity")
        # PRs contribute changes since their merge base. A push contributes
        # everything that changed from the previous main tip to the new tip.
        if not pull_request:
            subprocess.run(
                ["git", "merge-base", "--is-ancestor", base, head],
                cwd=root,
                capture_output=True,
                check=True,
                timeout=10,
            )
        revisions = f"{base}...{head}" if pull_request else f"{base}..{head}"
        decision = diff_inputs(raw_diff(root, revisions), scope)
        if decision.tla_specs:
            return check_tla_inputs(root, head, decision)
        if decision.mr_review_only:
            # Routing lands before the app. Check the event tree because
            # CircleCI's sparse setup checkout omits the product directory.
            runner = subprocess.run(
                ["git", "ls-tree", head, "--", "MrReview/Tools/test.rb"],
                cwd=root,
                capture_output=True,
                check=True,
                timeout=10,
            )
            if not runner.stdout.startswith((b"100644 blob ", b"100755 blob ")):
                return Decision(False, "Mr Review is unavailable. Running full CI.")
        return decision
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        return Decision(
            False,
            f"Cannot classify the {scope} ({type(error).__name__}). Running full CI.",
        )


def classify_changes(
    root,
    *,
    event,
    base,
    head,
    force,
    branch="",
    repository="",
    pr_number="",
    push_forced="",
    token=None,
):
    if not force and event == "push" and branch == "main" and push_forced == "false":
        push_diff = classify_diff(root, base, head, pull_request=False)

        def classify_push(before):
            return classify_diff(root, before, head, pull_request=False)

        try:
            evidence = validated_merge(
                root,
                repository,
                head,
                token,
                before=base,
                classify_push=classify_push,
            )
        except MissingMergeEvidence as error:
            return Decision(
                False,
                f"{error}. Running full CI.",
                tla_specs=push_diff.tla_specs,
                run_installer_preflight=push_diff.run_installer_preflight,
            )
        except Exception as error:
            # Evidence lookup is optional. Even an unexpected provider response
            # must continue the pipeline, without exposing response data.
            return Decision(
                False,
                f"Cannot verify the merged PR ({type(error).__name__}). Running full CI.",
                tla_specs=push_diff.tla_specs,
            )
        if evidence:
            return Decision(
                True,
                evidence,
                run_boundary_tests=False,
                run_installer_preflight=False,
                run_mosaic_browser=False,
            )
        return Decision(
            False,
            "No matching PR validation. Running full CI.",
            tla_specs=push_diff.tla_specs,
            run_installer_preflight=push_diff.run_installer_preflight,
        )
    if event != "pull_request":
        return Decision(False, "Full CI requested by this event.")
    decision = classify_diff(root, base, head, pull_request=True)
    if force:
        return Decision(
            False, "Full CI requested by this event.", tla_specs=decision.tla_specs
        )
    if decision.can_reuse and repository and re.fullmatch(r"[1-9][0-9]*", pr_number):

        def docs_only(earlier, later):
            return diff_inputs(raw_diff(root, f"{earlier}..{later}")).skip_validation

        try:
            evidence = validated_followup(
                root, repository, int(pr_number), base, head, token, decision, docs_only
            )
        except Exception as error:
            # Preserve the full PR's selection if either provider is unavailable.
            print(
                f"Cannot verify earlier checks ({type(error).__name__}).",
                file=sys.stderr,
            )
        else:
            if evidence:
                return Decision(
                    True,
                    evidence,
                    run_boundary_tests=False,
                    run_installer_preflight=False,
                    run_mosaic_browser=False,
                )
    return decision


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--event", required=True)
    parser.add_argument("--base", required=True)
    parser.add_argument("--head", required=True)
    parser.add_argument("--push-forced", default="")
    parser.add_argument("--branch", default="")
    parser.add_argument("--repository", default="")
    parser.add_argument("--pr-number", default="")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args(argv)
    decision = classify_changes(
        repository_root(__file__),
        event=args.event,
        base=args.base,
        head=args.head,
        force=args.force,
        branch=args.branch,
        push_forced=args.push_forced,
        repository=args.repository,
        pr_number=args.pr_number,
        token=os.getenv("GH_TOKEN"),
    )
    print(decision.reason, file=sys.stderr)
    print(f"skip_validation={str(decision.skip_validation).lower()}")
    print(f"run_boundary_tests={str(decision.run_boundary_tests).lower()}")
    print(f"run_installer_preflight={str(decision.run_installer_preflight).lower()}")
    print(f"mr_review_only={str(decision.mr_review_only).lower()}")
    print(f"subway_mosaic_only={str(decision.subway_mosaic_only).lower()}")
    print(f"run_mosaic_browser={str(decision.run_mosaic_browser).lower()}")
    print(f"where_core_only={str(decision.where_core_only).lower()}")
    print(f"tla_only={str(decision.tla_only).lower()}")
    print(f"tla_specs={' '.join(decision.tla_specs)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
