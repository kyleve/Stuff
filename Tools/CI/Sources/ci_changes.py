"""Select validation for PRs and main pushes, defaulting to full CI."""

import argparse
from dataclasses import dataclass, replace
from fnmatch import fnmatchcase
import json
import os
import re
import subprocess
import sys

from Tools.CI.Sources.ci_decision import record_classification
from Tools.CI.Sources.ci_declarations import (
    InvalidDeclaration,
    load_declarations,
    ownership_input,
)
from Tools.CI.Sources.ci_followup import validated_followup
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_merge_validation import MissingMergeEvidence, validated_merge
from Tools.CI.Sources.ci_paths import (
    MR_REVIEW_RUNNER,
    REGION_COMMANDS,
    documentation_path,
    independent_input,
    mr_review_path,
    region_input,
)
from Tools.repository import (
    merge_base,
    merge_tree,
    raw_changes,
    raw_diff,
    regular_modes,
    repository_root,
    test_group,
)
from Tools.TLA.Manifest.Sources.tla_selection import (
    CHECKER_INPUTS,
    TLA_ROOTS,
    TLA_SPEC_NAME,
    affected_models,
    validate_models,
    where_tla_spec,
)


# Each of these selections includes the same lint and tool checks. The other
# workers keep their existing job names and verification steps.
TOOL_SELECTIONS = {"tools", "architecture"}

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
    "Tools/InstallerKit/__init__.py",
    "Tools/InstallerKit/Sources/installer_apps.py",
    "Tools/InstallerKit/Registry/Sources/installer_apps.py",
    "Tools/InstallerKit/Sources/circleci_archive.py",
    "Tools/InstallerKit/Sources/circleci_distribution.py",
    "Tools/InstallerKit/Sources/signing_*",
    "Tools/InstallerKit/signing_workflow.rb",
    "Tools/InstallerKit/Signing/Sources/*",
    "Tools/InstallerKit/Distribution/Sources/signing_command.rb",
    "Tools/InstallerKit/Distribution/Sources/circleci_archive.py",
    "Tools/InstallerKit/Distribution/Sources/circleci_distribution.py",
    "Tools/InstallerKit/Distribution/Sources/stamp-installer-info.sh",
    "Tools/InstallerKit/Sources/stamp-installer-info.sh",
    "fastlane/Fastfile",
    "Tools/repository.py",
    ".github/installer-*",
    ".github/workflows/installer-distribut*.yml",
    ".github/workflows/ci.yml",
    ".circleci/*.yml",
    ".mise.toml",
    ".xcode-version",
    "Gemfile*",
    "Tools/CI/Sources/ci_changes.py",
    "Tools/CI/Sources/ci_paths.py",
)


@dataclass(frozen=True)
class Decision:
    selection: str
    reason: str
    tla_specs: tuple[str, ...] = ()
    run_boundary_tests: bool = False
    run_region_check: bool = False
    run_installer_preflight: bool = False
    tool_groups: str = "all"
    review_available: bool = False
    all_models: bool = False
    model_error: bool = False
    violation: bool = False
    reason_code: str = ""
    examples: tuple[str, ...] = ()

    @property
    def skip_validation(self):
        return self.selection in {"documentation", "reused"}

    @property
    def run_native(self):
        return self.selection in {"native", "full", "nightly", "review"}

    @property
    def run_tools(self):
        return self.selection in TOOL_SELECTIONS | {"native", "full", "nightly"}

    @property
    def can_reuse(self):
        return self.selection in TOOL_SELECTIONS | {
            "native",
            "sites",
            "review",
            "independent",
        }

    def outputs(self):
        ordinary = self.selection in {"native", "full", "nightly"}
        architecture = ordinary or self.selection == "architecture"
        flags = {
            "run_lint": self.run_native or self.run_tools,
            "run_tools": self.run_tools,
            "run_architecture": architecture or self.selection == "review",
            "run_native": self.run_native,
            "run_architecture_rules": architecture,
            "run_host_tests": ordinary,
            "run_boundary_tests": self.run_boundary_tests,
            "run_region_check": self.run_region_check,
            "run_installer_preflight": self.run_installer_preflight,
        }
        return {
            "selection": self.selection,
            "tool_groups": self.tool_groups,
            **{name: str(flag).lower() for name, flag in flags.items()},
            "tla_specs": " ".join(self.tla_specs),
            # Keep the model step runnable. Verification requires an explicit
            # false result even after all selected models have passed.
            "violation": str(self.violation).lower(),
        }


def full(
    reason,
    *,
    specs=(),
    all_models=False,
    model_error=False,
    nightly=False,
    reason_code="",
    examples=(),
    violation=False,
):
    return Decision(
        "nightly" if nightly else "full",
        reason,
        specs,
        run_boundary_tests=True,
        run_region_check=True,
        run_installer_preflight=True,
        all_models=all_models,
        model_error=model_error,
        reason_code=reason_code,
        examples=examples,
        violation=violation,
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
            run_installer_preflight=outputs["run_installer_preflight"] == "true",
        )
    elif selection in TOOL_SELECTIONS | {
        "documentation",
        "reused",
        "review",
        "sites",
        "independent",
    }:
        if (selection in {"documentation", "reused"} and names) or (
            selection == "independent" and not names
        ):
            return False
        expected = Decision(selection, "", names)
    else:
        return False
    if selection in TOOL_SELECTIONS | {"native"}:
        expected = replace(
            expected,
            run_boundary_tests=outputs.get("run_boundary_tests") == "true",
            run_region_check=outputs.get("run_region_check") == "true",
        )
    if (
        selection in TOOL_SELECTIONS | {"native"}
        and outputs.get("tool_groups") != "all"
    ):
        groups = outputs.get("tool_groups", "").split(" ")
        if groups != [":empty"] and (
            groups != sorted(set(groups))
            or not all(
                name != "all" and re.fullmatch("[A-Za-z][A-Za-z0-9_]*", name)
                for name in groups
            )
        ):
            return False
        expected = replace(expected, tool_groups=outputs["tool_groups"])
    return {
        key: value for key, value in outputs.items() if key != "tree"
    } == expected.outputs()


def diff_inputs(raw_diff, scope="PR"):
    """Classify the non-model work. Every affected concern is additive."""
    return _inputs(list(raw_changes(raw_diff)), scope)


def path_inputs(paths, *, unsafe=(), scopes=None):
    """Preview baseline worker flags before applying declarations and widening."""
    unsafe = set(unsafe)
    return _inputs(
        [(path, (b"120000" if path in unsafe else b"100644",)) for path in paths],
        "preview",
        scopes,
    )


def with_consumers(decision, suites):
    """Declarations can add runners even for an otherwise documentation-only edit."""
    groups = any(name.startswith("group:") for name in suites)
    sites = any(name.startswith("site:") for name in suites)
    if groups and decision.selection == "review":
        return full(
            "Focused review cannot cover additional tools.", specs=decision.tla_specs
        )
    if (groups or sites) and decision.selection in {
        "documentation",
        "independent",
        "sites",
    }:
        return replace(
            decision,
            selection="tools" if groups else "sites",
            reason="Checking declared consumers.",
        )
    return decision


def with_readers(decision, tools):
    """A site's own validation cannot replace a reader in Tool Tests."""
    if (
        decision.selection == "sites"
        and tools
        and (tools["required"] or tools["direct_checks"] or tools["uncertainty"])
    ):
        return replace(
            decision, selection="tools", reason="Checking sites and their tool readers."
        )
    return decision


def with_regions(decision, checks):
    if decision.selection not in TOOL_SELECTIONS | {"native"}:
        if checks.intersection(REGION_COMMANDS) and decision.selection not in {
            "full",
            "nightly",
        }:
            return full(
                "A declaration adds generator work outside the selected jobs.",
                specs=decision.tla_specs,
                reason_code="declared_consumer",
            )
        return decision
    return replace(
        decision,
        run_boundary_tests="region:gis" in checks,
        run_region_check="region:offline" in checks,
    )


def _inputs(changes, scope, scopes=None):
    decision = _route(changes, scope, scopes)
    return with_regions(
        decision,
        {
            check
            for path, _ in changes
            if not documentation_path(path, scopes)
            for check in region_input(path).checks
        },
    )


def installer_preflight_input(path):
    return any(fnmatchcase(path, pattern) for pattern in INSTALLER_PREFLIGHT_INPUTS)


def _route(changes, scope, scopes):
    if not changes:
        return full(f"Empty {scope} diff. Running full CI.", all_models=True)
    ordinary = []
    models = set()
    for path, modes in changes:
        if regular_modes(modes):
            if documentation_path(path, scopes):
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
    # A tools-only route suppresses the entire macOS job. It cannot run
    # either controller, even if the individual step flags are true.
    if any(installer_preflight_input(path) for path, _ in ordinary):
        return Decision(
            "native",
            f"Checking installer handoff for the {scope}.",
            specs,
            run_installer_preflight=True,
        )
    selections = set()
    for path, modes in ordinary:
        rule = independent_input(path, scopes)
        unchanged_test = modes == (b"100755", b"100755") and test_group(path)
        if not rule or not (regular_modes(modes) or unchanged_test):
            break
        selections.add(rule.selection)
    else:
        # Site workers are selected from the entire diff independently.
        # Encode the union of the two optional GitHub worker requirements.
        selection = {
            (False, False): "sites",
            (True, False): "tools",
            (True, True): "architecture",
        }[bool(selections & TOOL_SELECTIONS), "architecture" in selections]
        return Decision(
            selection, f"Running {selection} checks for the {scope}.", specs
        )
    if all(
        mr_review_path(path)
        and all(mode in (b"000000", b"100644", b"100755") for mode in modes)
        for path, modes in ordinary
    ):
        return Decision("review", f"Running Mr Review checks for the {scope}.", specs)
    return Decision("native", f"Running native validation for the {scope}.", specs)


def review_runner(inventory, head):
    return inventory.tree(head).modes.get(MR_REVIEW_RUNNER) in {"100644", "100755"}


def _missing_independent(decision, changed):
    """Check the combined assignment against each established solo route."""
    assigned = decision.outputs()
    checked = set()
    for path in sorted(changed):
        rule = independent_input(path)
        if not rule or rule.selection in checked:
            continue
        checked.add(rule.selection)
        expected = Decision(rule.selection, "").outputs()
        for flag, value in expected.items():
            if (
                flag.startswith("run_")
                and value == "true"
                and assigned.get(flag) != "true"
            ):
                return path, flag
    return None


def _ownership(
    inventory, decision, revisions, changed, *, divergent=(), declarations=None
):
    if not divergent and (missing := _missing_independent(decision, changed)):
        path, flag = missing
        return full(
            f"Selection omitted {flag} for {path!r}. Running full CI and blocking validation.",
            violation=True,
            examples=(path,),
            reason_code="unsafe_omission",
        )
    try:
        if declarations is None:
            declarations = load_declarations(
                inventory.root,
                *revisions,
                inventory=inventory,
                historical=revisions[0] if revisions[0] != revisions[-1] else None,
            )
    except InvalidDeclaration as error:
        return full(
            f"{error}. Running full CI and blocking validation.",
            specs=decision.tla_specs,
            violation=True,
            examples=(error.path,),
            reason_code="invalid_policy",
            all_models=decision.all_models,
            nightly=decision.selection == "nightly",
        )
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        return full(
            f"Cannot verify ownership ({type(error).__name__}). Running full CI.",
            specs=decision.tla_specs,
            reason_code="unavailable_evidence",
            all_models=decision.all_models,
            nightly=decision.selection == "nightly",
        )
    if divergent:
        return full(
            "The merge changed selection inputs. Running full CI.",
            reason_code="checkout_mismatch",
            examples=tuple(sorted(divergent)[:5]),
            specs=decision.tla_specs,
            all_models=decision.all_models,
            nightly=decision.selection == "nightly",
        )
    global_inputs = sorted(path for path in changed if ownership_input(path))
    if global_inputs:
        return full(
            f"Ownership input changed: {global_inputs[0]!r}. Running full CI.",
            reason_code="global_input",
            examples=tuple(global_inputs[:5]),
        )
    extra = {suite for path in changed for suite in declarations.suites(path)}
    decision = with_consumers(decision, extra)
    extra.intersection_update(REGION_COMMANDS)
    if extra:
        if decision.run_boundary_tests:
            extra.add("region:gis")
        if decision.run_region_check:
            extra.add("region:offline")
        decision = with_regions(decision, extra)
    for path in sorted(changed):
        if names := declarations.consumers(path):
            return full(
                f"{path!r} declares {', '.join(sorted(names))}. Running full CI.",
                reason_code="declared_consumer",
                examples=(path,),
            )
    unsafe = sorted(path for path, regular in changed.items() if not regular)
    if unsafe and decision.selection == "native":
        return replace(decision, reason_code="unsafe_mode", examples=tuple(unsafe[:5]))
    return decision


def _docs_only(root, earlier, later, *, inventory=None):
    from Tools.CI.Sources.tool_consumers import tool_comparison

    inventory = inventory or Inventory(root)
    changes = list(raw_changes(raw_diff(root, f"{earlier}..{later}")))
    changed = {path: regular_modes(modes) for path, modes in changes}
    evidence = tool_comparison(root, changed, earlier, later, inventory=inventory)
    decision = _inputs(changes, "PR", evidence["scopes"])
    if not decision.skip_validation:
        return False
    if not _ownership(inventory, decision, (earlier, later), changed).skip_validation:
        return False
    # A site can read Markdown even within its own directory. A previous
    # assignment cannot cover a change to a real input.
    return not evidence["uncertainty"] and not any(
        label.startswith("workspace:") and len(chain) > 1
        for edges in evidence["chains"].values()
        for label, chain in edges.items()
    )


def classify_diff(root, base, head, *, pull_request, checkout=None, inventory=None):
    inventory = inventory or Inventory(root)
    scope = "PR" if pull_request else "push"
    try:
        if not all(re.fullmatch(r"[0-9a-f]{40}", sha) for sha in (base, head)):
            raise ValueError("Missing commit identity")
        if pull_request:
            start = merge_base(root, base, head)
        else:
            subprocess.run(
                ["git", "merge-base", "--is-ancestor", base, head],
                cwd=root,
                capture_output=True,
                check=True,
                timeout=10,
            )
            start = base
        raw = raw_diff(root, f"{start}..{head}")
        decision = diff_inputs(raw, scope)
        changed = {path: regular_modes(modes) for path, modes in raw_changes(raw)}
        revisions = [start, head]
        divergent = set()
        # A rename on main can move a Markdown edit into another owner's
        # directory without touching that directory in the branch diff.
        if pull_request and (start != base or checkout and checkout != head):
            merged = checkout or merge_tree(root, base, head)
            if not re.fullmatch(r"[0-9a-f]{40}", merged):
                raise ValueError("Missing merge identity")
            revisions += [base, merged]
            merged_diff = raw_diff(root, f"{base}..{merged}")
            if merged_diff != raw:
                divergent.update(changed)
                for path, modes in raw_changes(merged_diff):
                    divergent.add(path)
                    changed[path] = changed.get(path, True) and regular_modes(modes)
            divergent.update(
                path
                for path, _ in raw_changes(raw_diff(root, f"{head}..{merged}"))
                if ownership_input(path)
            )
        tools = None
        trees = tuple(dict.fromkeys(revisions))
        try:
            additions = load_declarations(
                root,
                *trees,
                inventory=inventory,
                historical=start if start != head else None,
            )
        except InvalidDeclaration as error:
            return full(
                f"{error}. Running full CI and blocking validation.",
                violation=True,
                examples=(error.path,),
                reason_code="invalid_policy",
                all_models=True,
            )
        # A site can import a guide as content. Resolve the readers before
        # committing to the documentation shortcut for a web workspace.
        if decision.selection in TOOL_SELECTIONS | {"native", "sites"} or any(
            path.startswith("Web/") or additions.suites(path) for path in changed
        ):
            from Tools.CI.Sources.tool_consumers import tool_comparison

            tools = tool_comparison(
                root, changed, *trees, additions=additions, inventory=inventory
            )
            if tools["scopes"]:
                decision = _inputs(list(raw_changes(raw)), scope, tools["scopes"])
            decision = with_regions(
                with_readers(decision, tools),
                {
                    check
                    for checks in tools["region_checks"].values()
                    for check in checks
                },
            )
        decision = _ownership(
            inventory,
            decision,
            revisions,
            changed,
            divergent=divergent,
            declarations=additions,
        )
        if decision.run_native and not decision.violation:
            runner = review_runner(inventory, head)
            if decision.selection == "review" and not runner:
                decision = full("Mr Review is unavailable. Running full CI.")
            decision = replace(decision, review_available=runner)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        decision = full(
            f"Cannot classify the {scope} ({type(error).__name__}). Running full CI.",
            all_models=True,
            reason_code="unavailable_evidence",
        )
        # A missing base must not erase a clear violation in the available head.
        if re.fullmatch(r"[0-9a-f]{40}", head):
            checked = _ownership(inventory, decision, (head,), {})
            if checked.violation:
                return checked
        return decision
    try:
        models, fallback = affected_models(
            root, head, changed, base=start, validation=inventory.models
        )
        if fallback and checkout is not None and checkout != head:
            # A concern deleted on the branch can survive in the merge if
            # main added a sibling. Reject a partial concern and check any
            # restored one alongside the surviving branch models.
            merged, _ = affected_models(
                root, checkout, changed, base=base, validation=inventory.models
            )
            models.update(merged)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        if decision.violation:
            return replace(decision, model_error=True)
        return full(
            f"Cannot verify affected models ({error}). Running full CI.",
            model_error=True,
        )
    # Model discovery can widen a focused run. A decision that already
    # requires full coverage still owns its original reason and examples.
    if fallback and decision.selection != "full":
        decision = full(
            f"{fallback}. Running full CI.",
            reason_code=decision.reason_code or "global_input",
            examples=decision.examples or tuple(sorted(changed)[:5]),
            violation=decision.violation,
        )
    if decision.selection in TOOL_SELECTIONS | {"native"}:
        from Tools.CI.Sources.ci_routing import group_names, proven_executable

        if any(
            modes == (b"100755", b"100755")
            and test_group(path)
            and not proven_executable(path, tools, len(trees))
            for path, modes in raw_changes(raw)
        ):
            decision = full(
                "Unproven executable consumers. Running full CI.",
                reason_code="unavailable_evidence",
            )
        else:
            decision = replace(decision, tool_groups=group_names(tools))
    return replace(
        decision,
        tla_specs=tuple(sorted(models)),
        all_models=decision.all_models or bool(CHECKER_INPUTS.intersection(changed)),
    )


def check_checkout(inventory, head, checkout, decision):
    """Actions runs a prospective merge. Validate its complete model inputs before reuse."""
    root = inventory.root
    actual = subprocess.check_output(
        ["git", "rev-parse", "HEAD"],
        cwd=root,
        text=True,
        stderr=subprocess.PIPE,
        timeout=10,
    ).strip()
    if actual != checkout:
        raise ValueError("The checked-out commit differs from the event checkout")
    # CI must evaluate the same policy it executes. A local override in a
    # GitHub checkout cannot justify reusing a proof from a pinned tree.
    if not decision.violation:
        dirty = {
            path
            for path, _ in raw_changes(raw_diff(root, checkout))
            if ownership_input(path)
        }
        untracked = subprocess.check_output(
            ["git", "ls-files", "--others", "--exclude-standard", "-z"],
            cwd=root,
            stderr=subprocess.PIPE,
            timeout=15,
        )
        dirty.update(
            os.fsdecode(name)
            for name in untracked.split(b"\0")
            if ownership_input(os.fsdecode(name))
        )
        if dirty:
            decision = _ownership(
                inventory, decision, (":index", ":worktree"), {}, divergent=dirty
            )
    names = decision.tla_specs
    if decision.all_models:
        models, _ = affected_models(
            root, checkout, {}, full=True, validation=inventory.models
        )
        names = tuple(models)
    if decision.tla_specs:
        validate_models(root, decision.tla_specs, checkout, validation=inventory.models)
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
                root,
                f"{head}..{checkout}",
                *(prefix + name for prefix in TLA_ROOTS for name in names),
            )
        )
    ):
        return full("The merge changed model inputs. Running full CI.", specs=names)
    if decision.selection == "review" and not review_runner(inventory, checkout):
        return full(
            "Mr Review is unavailable on the merge. Running full CI.", specs=names
        )
    return replace(decision, tla_specs=names)


def nightly_checkout(inventory, env):
    sha = env["GITHUB_SHA"]
    if (
        env["GITHUB_EVENT_NAME"] != "schedule"
        or env["GITHUB_REF"] != "refs/heads/main"
        or env["CI_DEFAULT_BRANCH"] != "main"
        or not re.fullmatch("[0-9a-f]{40}", sha)
    ):
        raise ValueError("Expected a scheduled main revision")
    return check_checkout(
        inventory,
        sha,
        sha,
        _ownership(
            inventory,
            full("Running full nightly validation.", all_models=True, nightly=True),
            (sha,),
            {},
        ),
    )


def matches_schedule(outputs, inventory, env):
    if env.get("GITHUB_EVENT_NAME") != "schedule":
        return outputs["selection"] != "nightly"
    # A successful check of a strict subset cannot attest to the full catalog.
    required = nightly_checkout(inventory, env)
    if required.violation:
        return False
    if outputs["selection"] == "reused":
        return not required.reason_code and env.get("GITHUB_RUN_ATTEMPT") == "1"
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
    inventory=None,
):
    inventory = inventory or Inventory(root)
    if (
        force
        or event not in {"pull_request", "push"}
        or (event == "push" and (branch != "main" or push_forced != "false"))
    ):
        decision = full(
            "Full CI requested by this event.",
            all_models=True,
            reason_code="intentional_full",
        )
        if re.fullmatch("[a-f0-9]{40}", head):
            decision = _ownership(inventory, decision, (head,), {})
    else:
        decision = classify_diff(
            root,
            base,
            head,
            pull_request=event == "pull_request",
            checkout=checkout,
            inventory=inventory,
        )
    if checkout is not None and not decision.model_error:
        try:
            decision = check_checkout(inventory, head, checkout, decision)
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            if decision.violation:
                return replace(decision, model_error=True)
            return full(
                f"Cannot verify checkout ({error}). Running full CI.", model_error=True
            )
    if force or decision.model_error or decision.violation:
        return decision
    if event == "push" and branch == "main" and push_forced == "false":
        if base and decision.selection == "full":
            return decision

        landed = None

        def classify_push(before, *, inventory):
            nonlocal landed
            landed = classify_diff(
                root, before, head, pull_request=False, inventory=inventory
            )
            return landed

        try:
            evidence = validated_merge(
                inventory,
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
        if landed and landed.selection == "full":
            return landed
        return full(
            "No matching PR validation. Running full CI.", specs=decision.tla_specs
        )
    if decision.can_reuse and repository and re.fullmatch(r"[1-9][0-9]*", pr_number):

        def docs_only(earlier, later):
            return _docs_only(root, earlier, later, inventory=inventory)

        try:
            evidence = validated_followup(
                inventory,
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
    record_classification(decision, os.environ)
    print(decision.reason, file=sys.stderr)
    if decision.model_error:
        return 1
    for name, value in decision.outputs().items():
        print(f"{name}={value}")
    return 0


def _verified_assignment(root, outputs, env, *, inventory=None):
    if outputs["selection"] not in TOOL_SELECTIONS | {"native", "sites"}:
        return True
    expected = classify_diff(
        root,
        env["CI_BASE_SHA"],
        env["CI_HEAD_SHA"],
        pull_request=env["GITHUB_EVENT_NAME"] == "pull_request",
        checkout=env["GITHUB_SHA"],
        inventory=inventory,
    )
    return expected.outputs() == {
        key: value for key, value in outputs.items() if key != "tree"
    }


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
        from Tools.CI.Sources.ci_test_boundaries import python_imports, ruby_imports

        try:
            root = repository_root(__file__)
            inventory = Inventory(root)
            outputs = json.loads(os.environ["CI_DECISION"])
            if (
                isinstance(outputs, dict)
                and consistent_outputs(outputs)
                and _verified_assignment(root, outputs, os.environ, inventory=inventory)
                and os.environ["CI_MODEL_RESULT"]
                == ("success" if outputs["tla_specs"] else "skipped")
                and matches_schedule(outputs, inventory, os.environ)
                and outputs["tree"]
                == subprocess.check_output(
                    ["git", "rev-parse", "HEAD^{tree}"],
                    cwd=root,
                    stderr=subprocess.PIPE,
                    text=True,
                    timeout=10,
                ).strip()
            ):
                # A narrow assignment can omit the very reader breaking a
                # boundary. Check the complete verified tree before accepting it.
                tree = inventory.tree(outputs["tree"])
                errors = python_imports(inventory, tree).errors
                try:
                    errors += ruby_imports(inventory, tree).errors
                except (OSError, subprocess.SubprocessError):
                    errors += ("Cannot check Ruby test boundaries with Prism.",)
                for error in errors:
                    print(error, file=sys.stderr)
                return int(bool(errors))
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
