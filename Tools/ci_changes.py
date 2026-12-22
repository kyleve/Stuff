"""Select validation for PRs and main pushes, defaulting to full CI."""

import argparse
from dataclasses import dataclass, replace
from fnmatch import fnmatchcase
import json
import os
import re
import subprocess
import sys

from Tools.ci_followup import validated_followup
from Tools.ci_merge_validation import MissingMergeEvidence, validated_merge
from Tools.ci_paths import (
    TLA_ROOT,
    TLA_SPEC_NAME,
    documentation_path,
    independent_input,
    mr_review_path,
    raw_changes,
    regular_modes,
    where_tla_spec,
)
from Tools.repository import repository_root
from Tools.tla_selection import CHECKER_INPUTS, affected_models, validate_models


# Each of these selections includes the same lint and tool checks. The other
# workers keep their existing job names and verification steps.
TOOL_SELECTIONS = {"tools", "web", "architecture"}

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
    selection: str
    reason: str
    tla_specs: tuple[str, ...] = ()
    run_boundary_tests: bool = False
    run_installer_preflight: bool = False
    run_mosaic_browser: bool = False
    review_available: bool = False
    all_models: bool = False
    model_error: bool = False

    @property
    def skip_validation(self):
        return self.selection in {"documentation", "reused"}

    @property
    def subway_mosaic_only(self):
        # The installer uses this stricter test to skip publication.
        return self.selection == "mosaic" and not self.tla_specs

    @property
    def run_native(self):
        return self.selection in {"native", "full", "nightly", "review"}

    @property
    def can_reuse(self):
        return self.selection in TOOL_SELECTIONS | {
            "native",
            "mosaic",
            "review",
            "independent",
        }

    def outputs(self):
        ordinary = self.selection in {"native", "full", "nightly"}
        tools = ordinary or self.selection in TOOL_SELECTIONS
        web = ordinary or self.selection == "web"
        architecture = ordinary or self.selection == "architecture"
        flags = {
            "run_lint": self.run_native or tools,
            "run_tools": tools,
            "run_web": web or self.selection == "mosaic",
            "run_architecture": architecture or self.selection == "review",
            "run_macos": self.run_native,
            "run_native": self.run_native,
            "run_lint_rules": tools,
            "run_architecture_rules": architecture,
            "run_host_tests": ordinary,
            "run_web_checks": web,
            "run_mosaic_checks": self.selection in {"mosaic", "nightly"},
            "run_boundary_tests": self.run_boundary_tests,
            "run_installer_preflight": self.run_installer_preflight,
            "run_mosaic_browser": self.run_mosaic_browser,
        }
        return {
            "selection": self.selection,
            **{name: str(flag).lower() for name, flag in flags.items()},
            "tla_specs": " ".join(self.tla_specs),
        }


def full(reason, *, specs=(), all_models=False, model_error=False, nightly=False):
    return Decision(
        "nightly" if nightly else "full",
        reason,
        specs,
        run_boundary_tests=True,
        run_installer_preflight=True,
        run_mosaic_browser=True,
        all_models=all_models,
        model_error=model_error,
    )


def consistent_outputs(outputs):
    # Verify the whole record before any false value can skip work. In
    # particular, a lost model output must not turn a timeout into a pass.
    selection = outputs["selection"]
    names = tuple(outputs["tla_specs"].split(" ")) if outputs["tla_specs"] else ()
    if names != tuple(sorted(set(names))) or not all(
        TLA_SPEC_NAME.fullmatch(name) for name in names
    ):
        return False
    if selection in {"full", "nightly"}:
        if selection == "nightly" and not names:
            return False
        expected = full("", specs=names, nightly=selection == "nightly")
    elif selection == "native":
        expected = Decision(
            "native",
            "",
            names,
            run_boundary_tests=outputs["run_boundary_tests"] == "true",
            run_installer_preflight=outputs["run_installer_preflight"] == "true",
            run_mosaic_browser=outputs["run_mosaic_browser"] == "true",
        )
    elif selection in TOOL_SELECTIONS | {
        "documentation",
        "reused",
        "review",
        "mosaic",
        "independent",
    }:
        if (selection in {"documentation", "reused"} and names) or (
            selection == "independent" and not names
        ):
            return False
        expected = Decision(
            selection, "", names, run_mosaic_browser=selection == "mosaic"
        )
    else:
        return False
    return {
        key: value for key, value in outputs.items() if key != "tree"
    } == expected.outputs()


def diff_inputs(raw_diff, scope="PR"):
    """Classify the non-model work. Every affected concern is additive."""
    if not raw_diff:
        return full(f"Empty {scope} diff. Running full CI.", all_models=True)
    ordinary = []
    models = set()
    for path, modes in raw_changes(raw_diff):
        if regular_modes(modes):
            if documentation_path(path):
                continue
            if name := where_tla_spec(path):
                models.add(name)
                continue
        ordinary.append((path, modes))
    specs = tuple(sorted(models))
    if not ordinary:
        if specs:
            return Decision(
                "independent", f"Checking affected models for the {scope}.", specs
            )
        return Decision(
            "documentation", f"The complete {scope} diff changes only documentation."
        )
    selections = set()
    for path, modes in ordinary:
        rule = independent_input(path)
        if not rule or not regular_modes(modes):
            break
        selections.add(rule.selection)
    else:
        # A web or architecture change already covers any accompanying tool tests.
        if selections <= TOOL_SELECTIONS and len(selections) > 1:
            selections.discard("tools")
        if len(selections) == 1:
            selection = selections.pop()
            return Decision(
                selection,
                f"Running {selection} checks for the {scope}.",
                specs,
                run_mosaic_browser=selection == "mosaic",
            )
    if all(
        mr_review_path(path)
        and all(mode in (b"000000", b"100644", b"100755") for mode in modes)
        for path, modes in ordinary
    ):
        return Decision("review", f"Running Mr Review checks for the {scope}.", specs)
    paths = {path for path, _ in ordinary}
    return Decision(
        "native",
        f"Running native validation for the {scope}.",
        specs,
        run_boundary_tests=any(
            path.startswith("Where/RegionKit/Tools/")
            or path
            in {
                ".github/workflows/ci.yml",
                ".mise.toml",
                "Tools/ci_changes.py",
                "Tools/ci_paths.py",
            }
            for path in paths
        ),
        run_installer_preflight=any(
            fnmatchcase(path, pattern)
            for path in paths
            for pattern in INSTALLER_PREFLIGHT_INPUTS
        ),
        run_mosaic_browser=any(
            path.startswith("SubwayMosaic/")
            or path.endswith("/package.json")
            or path in MOSAIC_BROWSER_INPUTS
            for path in paths
        ),
    )


def raw_diff(root, revisions, *paths):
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
            *paths,
        ],
        cwd=root,
        stderr=subprocess.PIPE,
        timeout=60,
    )


def review_runner(root, head):
    # CircleCI's sparse setup checkout omits the reader directory.
    runner = subprocess.check_output(
        ["git", "ls-tree", head, "--", "MrReview/Tools/test.rb"],
        cwd=root,
        stderr=subprocess.PIPE,
        timeout=10,
    )
    return runner.startswith((b"100644 blob ", b"100755 blob "))


def classify_diff(root, base, head, *, pull_request, checkout=None):
    scope = "PR" if pull_request else "push"
    try:
        if not all(re.fullmatch(r"[0-9a-f]{40}", sha) for sha in (base, head)):
            raise ValueError("Missing commit identity")
        if not pull_request:
            subprocess.run(
                ["git", "merge-base", "--is-ancestor", base, head],
                cwd=root,
                capture_output=True,
                check=True,
                timeout=10,
            )
        revisions = f"{base}...{head}" if pull_request else f"{base}..{head}"
        raw = raw_diff(root, revisions)
        decision = diff_inputs(raw, scope)
        changed = {path: regular_modes(modes) for path, modes in raw_changes(raw)}
        if decision.run_native:
            runner = review_runner(root, head)
            if decision.selection == "review" and not runner:
                decision = full("Mr Review is unavailable. Running full CI.")
            decision = replace(decision, review_available=runner)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        return full(
            f"Cannot classify the {scope} ({type(error).__name__}). Running full CI.",
            all_models=True,
        )
    try:
        models, fallback = affected_models(root, head, changed)
        if fallback and checkout is not None and checkout != head:
            # A concern deleted on the branch can survive in the merge if
            # main added a sibling. Reject a partial concern and check any
            # restored one alongside the surviving branch models.
            merged, _ = affected_models(root, checkout, changed)
            models.update(merged)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        return full(
            f"Cannot verify affected models ({error}). Running full CI.",
            model_error=True,
        )
    if fallback:
        decision = full(f"{fallback}. Running full CI.")
    return replace(
        decision,
        tla_specs=tuple(sorted(models)),
        all_models=decision.all_models or bool(CHECKER_INPUTS.intersection(changed)),
    )


def check_checkout(root, head, checkout, decision):
    """Actions runs a prospective merge. Validate its complete model inputs before reuse."""
    actual = subprocess.check_output(
        ["git", "rev-parse", "HEAD"],
        cwd=root,
        text=True,
        stderr=subprocess.PIPE,
        timeout=10,
    ).strip()
    if actual != checkout:
        raise ValueError("The checked-out commit differs from the event checkout")
    names = decision.tla_specs
    if decision.all_models:
        models, _ = affected_models(root, checkout, {}, full=True)
        names = tuple(models)
    if decision.tla_specs:
        validate_models(root, decision.tla_specs, checkout)
    if names:
        validate_models(root, names)
    # Even a safe base-only rename can change which inputs the proof covers.
    # Never accept the branch's evidence for different model files.
    if (
        decision.can_reuse
        and names
        and (
            names != decision.tla_specs
            or raw_diff(
                root, f"{head}..{checkout}", *(TLA_ROOT + name for name in names)
            )
        )
    ):
        return full("The merge changed model inputs. Running full CI.", specs=names)
    if decision.selection == "review" and not review_runner(root, checkout):
        return full(
            "Mr Review is unavailable on the merge. Running full CI.", specs=names
        )
    return replace(decision, tla_specs=names)


def nightly_checkout(root, env):
    sha = env["GITHUB_SHA"]
    if (
        env["GITHUB_EVENT_NAME"] != "schedule"
        or env["GITHUB_REF"] != "refs/heads/main"
        or env["CI_DEFAULT_BRANCH"] != "main"
        or not re.fullmatch("[0-9a-f]{40}", sha)
    ):
        raise ValueError("Expected a scheduled main revision")
    return check_checkout(
        root,
        sha,
        sha,
        full("Running full nightly validation.", all_models=True, nightly=True),
    )


def matches_schedule(outputs, root, env):
    if env.get("GITHUB_EVENT_NAME") != "schedule":
        return outputs["selection"] != "nightly"
    # A successful check of a strict subset cannot attest to the full catalog.
    required = nightly_checkout(root, env)
    if outputs["selection"] == "reused":
        return env.get("GITHUB_RUN_ATTEMPT") == "1"
    return outputs["selection"] == "nightly" and outputs["tla_specs"] == " ".join(
        required.tla_specs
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
    checkout=None,
):
    if (
        force
        or event not in {"pull_request", "push"}
        or (event == "push" and (branch != "main" or push_forced != "false"))
    ):
        decision = full("Full CI requested by this event.", all_models=True)
    else:
        decision = classify_diff(
            root, base, head, pull_request=event == "pull_request", checkout=checkout
        )
    if checkout is not None and not decision.model_error:
        try:
            decision = check_checkout(root, head, checkout, decision)
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            return full(
                f"Cannot verify checkout ({error}). Running full CI.", model_error=True
            )
    if force or decision.model_error:
        return decision
    if event == "push" and branch == "main" and push_forced == "false":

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
            return full(f"{error}. Running full CI.", specs=decision.tla_specs)
        except Exception as error:
            # Provider response bodies can contain secrets.
            return full(
                f"Cannot verify the merged PR ({type(error).__name__}). Running full CI.",
                specs=decision.tla_specs,
            )
        if evidence:
            return Decision("reused", evidence)
        return full(
            "No matching PR validation. Running full CI.", specs=decision.tla_specs
        )
    if decision.can_reuse and repository and re.fullmatch(r"[1-9][0-9]*", pr_number):

        def docs_only(earlier, later):
            return diff_inputs(raw_diff(root, f"{earlier}..{later}")).skip_validation

        try:
            evidence = validated_followup(
                root,
                repository,
                int(pr_number),
                base,
                head,
                token,
                decision,
                docs_only,
                checkout=checkout,
                skipped=Decision("reused", ""),
            )
        except Exception as error:
            print(
                f"Cannot verify earlier checks ({type(error).__name__}).",
                file=sys.stderr,
            )
        else:
            if evidence:
                return Decision("reused", evidence)
    return decision


def write_decision(decision):
    print(decision.reason, file=sys.stderr)
    if decision.model_error:
        return 1
    for name, value in decision.outputs().items():
        print(f"{name}={value}")
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--event")
    parser.add_argument("--base")
    parser.add_argument("--head")
    parser.add_argument("--checkout")
    parser.add_argument("--push-forced", default="")
    parser.add_argument("--branch", default="")
    parser.add_argument("--repository", default="")
    parser.add_argument("--pr-number", default="")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args(argv)
    if args.verify:
        try:
            root = repository_root(__file__)
            outputs = json.loads(os.environ["CI_DECISION"])
            if (
                isinstance(outputs, dict)
                and consistent_outputs(outputs)
                and os.environ["CI_MODEL_RESULT"]
                == ("success" if outputs["tla_specs"] else "skipped")
                and matches_schedule(outputs, root, os.environ)
                and outputs["tree"]
                == subprocess.check_output(
                    ["git", "rev-parse", "HEAD^{tree}"],
                    cwd=root,
                    stderr=subprocess.PIPE,
                    text=True,
                    timeout=10,
                ).strip()
            ):
                return 0
        except (
            KeyError,
            ValueError,
            TypeError,
            AttributeError,
            OSError,
            subprocess.SubprocessError,
        ):
            pass
        print(
            "Incomplete CI selection or missing successful model checks.",
            file=sys.stderr,
        )
        return 1
    if None in (args.event, args.base, args.head, args.checkout):
        parser.error("--event, --base, --head and --checkout are required")
    decision = classify_changes(
        repository_root(__file__),
        event=args.event,
        base=args.base,
        head=args.head,
        checkout=args.checkout,
        force=args.force,
        branch=args.branch,
        push_forced=args.push_forced,
        repository=args.repository,
        pr_number=args.pr_number,
        token=os.getenv("GH_TOKEN"),
    )
    return write_decision(decision)


if __name__ == "__main__":
    sys.exit(main())
