"""Project required suites onto the same workers as the hosted selector."""

from __future__ import annotations

import json
import shlex
from Tools.Testing.Sources.native_graph import family_bundles, read_projects
from Tools.CI.Sources.ci_paths import (
    MR_REVIEW_RUNNER,
    REGION_COMMANDS,
    TOOL_CHECKS,
    mr_review_path,
    tool_checks,
)
from Tools.CI.Sources.web_selection import (
    FLYOVER_COMMAND,
    SCOPED_LINT,
    workspaces as workspaces,
)


def _command(suite: str) -> str:
    commands = REGION_COMMANDS | tool_checks("all") | SCOPED_LINT
    if suite in commands:
        return shlex.join(commands[suite])
    if suite.startswith("npm:"):
        _, name, script = suite.split(":", 2)
        workspace = "" if name == "stuff-web-tooling" else f" --workspace {name}"
        script, _, project = script.partition("test:browser:")
        command = f"npm run {script or 'test:browser'}{workspace}"
        return f"{command} -- --project {project}" if project else command
    if suite in {"python:Tools/Tests", "ruby:Tools/Tests"}:
        language = suite.split(":")[0]
        return f"python3 -m Tools.Testing.tool_tests --language {language}"
    if suite.startswith("python:group:"):
        return f"python3 -m Tools.Testing.tool_tests --group {suite.split(':')[-1]}"
    return {
        "guidance": "./check-agents",
        "shellcheck": "./shellcheck",
        "swiftformat": "./swiftformat --lint",
        "sf-symbols": "./sf-symbols --lint",
        "xcstrings": "./xcstrings --lint",
        "attribution": "./attribution --check",
        "flyover:command": shlex.join(FLYOVER_COMMAND),
        "attribution:generator": "ruby Apple/Shared/CreditKit/Tools/Tests/generate_attribution_test.rb",
        "backup:upgrader": "ruby Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb",
        "PeriscopeMacrosTests": "./test --skip-architecture PeriscopeMacrosTests",
        "architecture:config": "swift run bumper config .",
        "architecture:rules": "swift run bumper test .",
        "architecture:lint": "swift run bumper lint . --timings",
        "installer:deployed": "ruby Tools/InstallerKit/Sources/signing_preflight.rb installer-controller installer-source",
        "installer:proposed": "ruby Tools/InstallerKit/Sources/signing_preflight.rb installer-source installer-source",
        "MrReviewHostTests": f"ruby {MR_REVIEW_RUNNER}",
        "MrReviewCatalyst": "tuist xcodebuild build -scheme MrReview (Mac Catalyst)",
    }[suite]


def review_unaffected(report, trace, products):
    """Only a complete graph for a present reader can discharge both Mac checks."""
    if (
        report.get("mode") != "affected"
        or "MrReview" not in products
        or not report.get("selected")
        or not isinstance(report.get("host_tests"), list)
        or "MrReviewHostTests" in report["host_tests"]
        or not trace
        or set(report.get("changed_paths", [])) != trace.keys()
    ):
        return False
    for path, entry in trace.items():
        if (
            mr_review_path(path)
            or path in {"package.json", "package-lock.json"}
            or entry.get("kind") not in {"owned", "documentation"}
            or entry.get("unsafe_mode")
            or not isinstance(entry.get("products"), dict)
            or "MrReview" in entry["products"]
            or "MrReviewHostTests" in entry.get("chains", {})
        ):
            return False
    return True


def _github(root, decision, steps, *, skip_review):
    from Tools.CI.Sources.ci_observation import by_step

    flags = decision.outputs()
    flags["run_review_tests"] = str(decision.run_native and not skip_review).lower()
    for step, children in by_step(root, flags, steps=steps).items():
        for suite in children:
            yield {
                "provider": "github_actions",
                "environment": "macOS",
                "suite": suite,
                "job": steps[step]["job"],
                "step": step,
                "command": _command(suite),
            }


def _native(names, catalog, review):
    builder, unit, snapshots, verifier = catalog["jobs"]
    for name in names:
        kind = "snapshots" if name.endswith("SnapshotTests") else "units"
        yield {
            "suite": name,
            "provider": "circleci",
            "environment": "iOS simulator",
            "job": catalog["mr_review_job"]
            if review
            else snapshots
            if kind == "snapshots"
            else unit,
            "step": "Mr Review" if review else kind,
            "command": f"./test {name}"
            if review
            else f"python3 .circleci/selection.py run {kind}",
            "builder": catalog["mr_review_job"] if review else builder,
            "verification": catalog["mr_review_job"] if review else verifier,
        }


def assignment_errors(rows, required, ios, catalog, focused=()):
    """Check the proposal independently of any extra work the baseline runs."""
    seen = set()
    errors = []
    for row in rows:
        key = row["suite"], row["environment"]
        if key in seen:
            errors.append(f"Duplicate assignment for {key[0]} in {key[1]}")
        seen.add(key)
        if key[0] in ios:
            expected = catalog["jobs"][2 if key[0].endswith("SnapshotTests") else 1]
            if focused:
                eligible = {catalog["mr_review_job"]} if key[0] in focused else set()
            else:
                eligible = {expected}
            if (
                row["provider"] != "circleci"
                or key[1] != "iOS simulator"
                or row["job"] not in eligible
            ):
                errors.append(f"Expected CircleCI iOS execution for {key[0]}")
    for suite in sorted(set(required) - {s for s, _ in seen}):
        errors.append(f"Missing assignment for {suite}")
    return errors


def assignments(
    root,
    report,
    trace,
    unsafe,
    *,
    audit,
    scopes=None,
    tools=None,
    graph,
    review_available,
    comparison_failed=False,
):
    from Tools.CI.Sources.ci_changes import (
        full,
        path_inputs,
        with_regions,
        with_readers,
        with_consumers,
    )
    from Tools.CI.Sources.ci_controls import controls
    from Tools.CI.Sources.ci_declarations import ownership_input

    jobs = json.loads((root / "Tools/CI/ci-validation-jobs.json").read_text())
    github, circle = jobs["github_actions"], jobs["circleci"]
    baseline = path_inputs(trace, unsafe=unsafe, scopes=scopes)
    declared = {
        name
        for item in trace.values()
        for names in item.get("suite_declarations", {}).values()
        for name in names
    }
    baseline = with_readers(with_consumers(baseline, declared), tools)
    baseline = with_regions(
        baseline, {check for entry in trace.values() for check in entry["checks"]}
    )
    if (
        audit
        or comparison_failed
        or any(
            ownership_input(path) or data.get("declarations")
            for path, data in trace.items()
        )
    ):
        baseline = full("Inventory or policy", nightly=audit)
    if baseline.selection == "review" and not review_available:
        baseline = full("Unavailable focused runner")
    if report["mode"] == "full" and not baseline.run_native:
        baseline = full("Widened selection")

    def actions(decision):
        skip = decision.selection == "native" and review_unaffected(
            report, trace, graph.products if graph else ()
        )
        return list(
            _github(
                root,
                decision,
                github["steps"],
                skip_review=skip or not review_available,
            )
        )

    effective = actions(baseline)
    models = [
        {
            "suite": f"tla:{spec}",
            "job": github["classifier"],
            "step": github["tla_check_step"],
            "provider": "github_actions",
            "environment": "Linux",
            "command": f"./tla-check {spec}",
        }
        for spec in report["tla_specs"]
    ]
    all_ios = sorted(report["unit_bundles"] + report["snapshot_bundles"])
    review = baseline.selection == "review"
    focused = graph.family_bundles("MrReview") if review else set()
    if baseline.run_native:
        if review:
            actual = sorted(focused)
        elif (
            baseline.selection == "native"
            and report["mode"] == "affected"
            and report["selected"]
        ):
            actual = report["selected"]
        else:
            actual = all_ios
        effective.extend(_native(actual, circle, review))
    effective.extend(models)

    required = {row["suite"] for row in effective}
    required.update(report["selected"])
    required.update(report["host_tests"])
    for item in trace.values():
        required.update(item["chains"])
        for bundles in item.get("declarations", {}).values():
            required.update(bundles)
        for check in item["checks"]:
            if check in REGION_COMMANDS:
                required.add(check)
            required.update(
                {
                    "Python tool tests": ("python:Tools/Tests",),
                    "Ruby tool tests": ("ruby:Tools/Tests",),
                    "CircleCI helper tests": ("python:.circleci/Tests",),
                    "architecture": ("architecture:lint",),
                    "architecture rules": ("architecture:rules",),
                }.get(check, ())
            )
    # A package fixture or a future host test without a registered CI command
    # cannot be represented by an arbitrary macOS job.
    errors = assignment_errors(effective, required, set(all_ios), circle, focused)
    from collections import Counter

    repeats = Counter(row["suite"] for row in effective)
    return {
        "baseline": baseline.selection,
        "controls": controls(root, jobs, baseline),
        "effective": effective,
        "repeated": {key: n for key, n in repeats.items() if n > 1},
        "omitted": sorted(set(all_ios) - repeats.keys()),
        "errors": errors,
    }


def _tool_rows(rows, tools):
    """Keep the existing step and worker, narrowing only a proven group list."""
    from Tools.CI.Sources.ci_routing import group_names

    selection = group_names(tools)
    if selection == "all":
        yield from rows
        return
    omitted = tool_checks("all").keys() - tool_checks(selection).keys()
    for row in rows:
        suite = row["suite"]
        if suite in omitted:
            continue
        if suite not in ("python:Tools/Tests", "ruby:Tools/Tests"):
            yield row
            continue
        language = suite.split(":")[0]
        for group in tools["groups"]:
            if language in tools["inventory"][group]:
                yield dict(
                    row,
                    suite=f"{language}:group:{group}",
                    command=f"{row['command']} --group {shlex.quote(group)}",
                )


def project_consumers(
    root, suites, trace, *, revision, full, packages=None, inventory=None
):
    """Validate the union before presenting the jobs that will actually run."""
    from Tools.CI.Sources.ci_changes import Decision
    from Tools.CI.Sources.ci_controls import select_tool_setup, web_controls
    from Tools.CI.Sources.ci_routing import group_names
    from Tools.CI.Sources.ci_observation import FLYOVER, PUBLICATION
    from Tools.CI.Sources.tool_consumers import projected_groups
    from Tools.CI.Sources.web_selection import web_comparison

    tools = suites["tools"]
    full = full or suites["baseline"] in ("full", "nightly")
    retained = suites["effective"]
    if not full:
        retained = list(_tool_rows(retained, tools))
    active = {row["suite"] for row in retained}
    if packages is None:
        packages = workspaces(root, revision=revision, inventory=inventory)
    web = web_comparison(
        root,
        trace,
        tools,
        revision=revision,
        full=full,
        packages=packages,
        publication="python:Tools/Tests" in active or set(PUBLICATION) <= active,
        lint="npm:stuff-web-tooling:lint:web" in active,
    )
    effective = retained + web["proposed"]
    # Only Tool Tests is responsible for the tool-reader closure. A single
    # Pages group on the web worker does not imply that job was requested.
    errors = projected_groups(
        tools,
        retained,
        required=any(
            TOOL_CHECKS.intersection(item["checks"]) for item in trace.values()
        )
        or bool(tools["required"] and Decision(suites["baseline"], "").run_tools),
    )
    # Check direct site ownership independently of the reader graph. A
    # projection error must never turn a required worker into an empty proof.
    required = set(web["assigned"])
    for item in trace.values():
        if item["kind"] == "documentation":
            continue
        if "flyover command" in item["checks"]:
            required.update((*FLYOVER, "npm:stuff-flyover-site:test:unit"))
        for site in item.get("workspaces", ()):
            for script in ("check", "test:unit"):
                if script in packages[site]["scripts"]:
                    required.add(f"npm:{site}:{script}")
            for project in packages[site].get("browserProjects", ()):
                required.add(f"npm:{site}:test:browser:{project['name']}")
    for item in trace.values():
        for names in item.get("suite_declarations", {}).values():
            for name in names:
                kind, _, target = name.partition(":")
                if kind == "site" and target in packages and target not in web["sites"]:
                    errors.append(f"Missing declared site: {target}")
                if (
                    kind == "group"
                    and target in tools["inventory"]
                    and target not in tools["assigned"]
                ):
                    errors.append(f"Missing declared tool group: {target}")
    errors.extend(assignment_errors(effective, required, set(), {}))
    if not full:
        suites["controls"] = select_tool_setup(
            root,
            suites["controls"],
            group_names(tools),
            revision=revision,
            inventory=inventory,
        )
    suites["controls"].extend(web_controls(web["worker"]))
    suites.update(
        web=web,
        effective=effective,
        omitted=sorted(set(suites["omitted"]) | set(web["omitted"])),
    )
    return errors


def native_omissions(report: dict) -> list[str]:
    """Reconcile independently serialized evidence before accepting a narrower run."""
    from Tools.repository import repository_root

    def names(values):
        if not isinstance(values, list) or not all(isinstance(s, str) for s in values):
            raise ValueError("Invalid native comparison inventory")
        return set(values)

    explanation = report["explanation"]
    native = names(report["unit_bundles"]) | names(report["snapshot_bundles"])
    selected = names(report["selected"])
    if not selected <= native:
        raise ValueError("Unknown native selection")
    changed = names(report["changed_paths"])
    paths = explanation.get("paths")
    if not isinstance(paths, dict):
        paths = {}
    incomplete = paths.keys() != changed
    errors = []
    for path in sorted(changed & paths.keys()):
        entry = paths[path]
        if not isinstance(entry, dict):
            incomplete = True
            continue
        required = set()
        if isinstance(entry.get("chains"), dict):
            required.update(native.intersection(entry["chains"]))
        else:
            incomplete = True
        declarations = entry.get("declarations", {})
        if isinstance(declarations, dict):
            for bundles in declarations.values():
                try:
                    required.update(names(bundles))
                except ValueError:
                    incomplete = True
        else:
            incomplete = True
        for name in sorted(required - selected):
            errors.append(f"Missing selection for {name} from {path!r}")
    if errors:
        return errors

    # A full or focused job can run more than the local graph selected.
    # A mixed independent diff can even retain the entire native suite with
    # no native consumers. Only affected filtering uses the exact selection.
    filtered = (
        selected
        and report["mode"] == "affected"
        and explanation.get("baseline") not in ("full", "nightly", "review")
    )
    root = repository_root(__file__)
    catalog = json.loads((root / "Tools/CI/ci-validation-jobs.json").read_text())[
        "circleci"
    ]
    focused = set()
    if explanation.get("baseline") == "review":
        # Recompute from the pinned checkout. A serialized worker name alone
        # cannot prove that the focused schemes cover the required bundles.
        focused = family_bundles("MrReview", *read_projects(root))
        if not focused or not selected <= focused <= native:
            return ["Focused job does not cover the native selection"]
    # Both fields carry one assignment in v1. A stale alias can disagree
    # even when each list independently covers every required bundle.
    rows = explanation.get("effective")
    legacy = explanation.get("proposed")
    if not isinstance(rows, list):
        rows, legacy = legacy, rows
    if not isinstance(rows, list):
        raise ValueError("Missing native assignment evidence")
    if not isinstance(legacy, list):
        incomplete = True
    elif rows != legacy:
        errors.append("Conflicting proposed and effective CI assignments")
    valid = []
    complete = True
    for row in rows:
        if not isinstance(row, dict) or not isinstance(row.get("suite"), str):
            complete = False
        elif row["suite"] in native:
            if all(
                isinstance(row.get(k), str) for k in ("provider", "environment", "job")
            ):
                valid.append(row)
            else:
                complete = False
    # An unreadable row might contain a missing assignment, but cannot
    # excuse an ineligible provider or an omission proven elsewhere.
    incomplete |= not complete
    errors.extend(
        assignment_errors(
            valid, (selected | focused) if complete else (), native, catalog, focused
        )
    )
    if filtered:
        for name in sorted({row["suite"] for row in valid} - selected):
            errors.append(f"Missing selection for {name} in CI assignment")
    if incomplete and not errors:
        raise ValueError("Incomplete native assignment evidence")
    return errors
