"""Describe the suites behind CI steps. Predictions never authorize a skip."""

from __future__ import annotations

import json
from Tools.CI.web_selection import (
    playwright_projects as playwright_projects,
    workspaces as workspaces,
)


def _command(suite: str) -> str:
    if suite.startswith("npm:"):
        _, name, script = suite.split(":", 2)
        workspace = "" if name == "stuff-web-tooling" else f" --workspace {name}"
        script, _, project = script.partition("test:browser:")
        command = f"npm run {script or 'test:browser'}{workspace}"
        return f"{command} -- --project {project}" if project else command
    if suite in {"python:Tools/Tests", "ruby:Tools/Tests"}:
        language = suite.split(":")[0]
        return f"python3 -m Tools.Testing.tool_tests --language {language}"
    if suite.startswith("python:"):
        name = suite.removeprefix("python:")
        return (
            f"python3 -m unittest discover -s {name}"
            if "/" in name
            else f"python3 -m unittest {name}"
        )
    return {
        "guidance": "./sync-agents --check",
        "shellcheck": "./shellcheck",
        "swiftformat": "./swiftformat --lint",
        "sf-symbols": "./sf-symbols --lint",
        "xcstrings": "./xcstrings --lint",
        "attribution": "./attribution --check",
        "snapshot-shards:check": "./snapshot-shards check",
        "mosaic:eslint": "eslint Web/SubwayMosaic",
        "mosaic:stylelint": "stylelint 'Web/SubwayMosaic/src/**/*.css'",
        "flyover:command": "bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh",
        "flyover:load-atlas": "bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh",
        "attribution:generator": "ruby Apple/Shared/CreditKit/Tools/Tests/generate_attribution_test.rb",
        "backup:upgrader": "ruby Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb",
        "PeriscopeMacrosTests": "./test --skip-architecture PeriscopeMacrosTests",
        "architecture:config": "swift run bumper config .",
        "architecture:rules": "swift run bumper test .",
        "architecture:lint": "swift run bumper lint . --timings",
        "installer:deployed": "ruby Tools/InstallerKit/signing_preflight.rb installer-controller installer-source",
        "installer:proposed": "ruby Tools/InstallerKit/signing_preflight.rb installer-source installer-source",
        "MrReviewHostTests": "ruby MrReview/Tools/test.rb",
        "MrReviewCatalyst": "tuist xcodebuild build -scheme MrReview (Mac Catalyst)",
    }[suite]


def _github(root, decision, steps):
    from Tools.CI.ci_observation import by_step

    flags = decision.outputs()
    flags["run_review_tests"] = str(
        decision.run_native and (root / "MrReview/Tools/test.rb").is_file()
    ).lower()
    for step, children in by_step(root, flags).items():
        for suite in children:
            yield {
                "provider": "github_actions",
                "environment": "macOS",
                "suite": suite,
                "job": steps[step]["job"],
                "step": step,
                "command": "./prototype check Web/SubwayMosaic"
                if decision.selection == "mosaic"
                and suite == "npm:stuff-subway-mosaic:check"
                else _command(suite),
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


def assignment_errors(rows, required, ios, catalog):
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
            eligible = {expected}
            if key[0].startswith("MrReview"):
                eligible.add(catalog["mr_review_job"])
            if (
                row["provider"] != "circleci"
                or key[1] != "iOS simulator"
                or row["job"] not in eligible
            ):
                errors.append(f"Expected CircleCI iOS execution for {key[0]}")
    for suite in sorted(set(required) - {s for s, _ in seen}):
        errors.append(f"Missing assignment for {suite}")
    return errors


def assignments(root, report, trace, unsafe, *, audit):
    from Tools.CI.ci_changes import full, path_inputs
    from Tools.CI.ci_controls import controls
    from Tools.CI.ci_declarations import ownership_input
    from Tools.CI.ci_observation import FLYOVER

    jobs = json.loads((root / "Tools/CI/ci-validation-jobs.json").read_text())
    github, circle = jobs["github_actions"], jobs["circleci"]
    baseline = path_inputs(trace, unsafe=unsafe)
    if audit or any(
        ownership_input(path) or data.get("declarations")
        for path, data in trace.items()
    ):
        baseline = full("Inventory or policy", nightly=audit)
    if (
        baseline.selection == "review"
        and not (root / "MrReview/Tools/test.rb").is_file()
    ):
        baseline = full("Unavailable focused runner")
    if report["mode"] == "full" and not baseline.run_native:
        baseline = full("Widened selection")

    def actions(decision):
        return list(_github(root, decision, github["steps"]))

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
    if baseline.run_native:
        if review:
            actual = [name for name in all_ios if name.startswith("MrReview")]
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

    # Only compare narrower combinations where *every* contributing input
    # has an established independent route. Keep today's workers in force.
    independent = (
        bool(trace)
        and report["mode"] != "full"
        and all(
            entry["kind"] in {"documentation", "independent", "model"}
            for entry in trace.values()
        )
    )
    if independent:
        routes = {}
        for path, entry in trace.items():
            if route := entry.get("route"):
                routes.setdefault(route, path)
        candidates = [
            row for path in routes.values() for row in actions(path_inputs([path]))
        ]
        candidates.extend(models)
    else:
        candidates = effective
    proposed = {}
    for row in candidates:
        proposed.setdefault((row["suite"], row["environment"]), row)
    required = {row["suite"] for row in candidates}
    required.update(report["selected"])
    required.update(report["host_tests"])
    projects = playwright_projects(root)
    work = workspaces(root)
    for item in trace.values():
        required.update(item["chains"])
        for bundles in item.get("declarations", {}).values():
            required.update(bundles)
        if item["kind"] != "documentation":
            for site in item.get("workspaces", ()):
                for script in ("check", "test:unit"):
                    if script in work[site]["scripts"]:
                        required.add(f"npm:{site}:{script}")
                for project in projects.get(site, ()):
                    required.add(f"npm:{site}:test:browser:{project}")
        for check in item["checks"]:
            required.update(
                {
                    "flyover command": (*FLYOVER, "npm:stuff-flyover-site:test:unit"),
                    "Python tool tests": ("python:Tools/Tests",),
                    "Ruby tool tests": ("ruby:Tools/Tests",),
                    "CircleCI helper tests": ("python:.circleci/Tests",),
                    "architecture": ("architecture:lint",),
                    "architecture rules": ("architecture:rules",),
                    "subway mosaic": ("npm:stuff-subway-mosaic:test:unit",),
                }.get(check, ())
            )
    # A package fixture or a future host test without a registered CI command
    # cannot be represented by an arbitrary macOS job.
    errors = assignment_errors(proposed.values(), required, set(all_ios), circle)
    # Count actual invocations separately from the proposed union of input reasons.
    from collections import Counter

    repeats = Counter(row["suite"] for row in effective)
    return {
        "baseline": baseline.selection,
        "controls": controls(root, jobs, baseline),
        "proposed": list(proposed.values()),
        "effective": effective,
        "repeated": {key: n for key, n in repeats.items() if n > 1},
        "omitted": sorted(repeats.keys() - {key[0] for key in proposed}),
        "errors": errors,
    }


def _tool_rows(rows, tools):
    """Keep the existing step and worker, narrowing only a proven group list."""
    import shlex

    from Tools.CI.ci_observation import PUBLICATION

    if tools["fallback"] or not tools["omitted"]:
        yield from rows
        return
    for row in rows:
        suite = row["suite"]
        if suite in PUBLICATION and "InstallerKit" not in tools["groups"]:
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


def project_consumers(root, suites, trace, *, revision, full):
    """Project tool groups and web consumers without changing active workers."""
    from Tools.CI.ci_observation import FLYOVER
    from Tools.CI.tool_consumers import projected_groups
    from Tools.CI.web_evidence import JOB
    from Tools.CI.web_selection import web_comparison

    tools = suites["tools"]
    retained = [
        row for row in _tool_rows(suites["proposed"], tools) if row["job"] != JOB
    ]
    steps = {row["step"] for row in retained}
    web = web_comparison(
        root,
        trace,
        tools,
        revision=revision,
        full=full,
        host="Host-side regression tests" in steps,
        publication="Python tool tests" in steps and "InstallerKit" in tools["groups"],
        lint="Python, TypeScript, and CSS lint" in steps,
    )
    # The Flyover shell is nested under the host job today. A native edit
    # without a web consumer would omit both it and the separate browser job.
    retained = [
        row
        for row in retained
        if row["suite"] not in FLYOVER or row["suite"] in web["elsewhere"]
    ]
    proposed = retained + web["proposed"]
    errors = projected_groups(
        tools,
        proposed,
        required=any(
            check in ("Python tool tests", "Ruby tool tests")
            for entry in trace.values()
            for check in entry["checks"]
        ),
    )
    expected = {row["suite"] for row in proposed}
    suites.update(
        web=web,
        proposed=proposed,
        omitted=sorted({row["suite"] for row in suites["effective"]} - expected),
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
    catalog = json.loads(
        (repository_root(__file__) / "Tools/CI/ci-validation-jobs.json").read_text()
    )["circleci"]
    for stage in ("proposed", "effective"):
        rows = explanation.get(stage)
        if not isinstance(rows, list):
            incomplete = True
            continue
        valid = []
        complete = True
        for row in rows:
            if not isinstance(row, dict) or not isinstance(row.get("suite"), str):
                complete = False
            elif row["suite"] in native:
                if all(
                    isinstance(row.get(k), str)
                    for k in ("provider", "environment", "job")
                ):
                    valid.append(row)
                else:
                    complete = False
        # An unreadable row might contain a missing assignment, but cannot
        # excuse an ineligible provider or an omission proven elsewhere.
        incomplete |= not complete
        errors.extend(
            assignment_errors(valid, selected if complete else (), native, catalog)
        )
        if filtered:
            for name in sorted({row["suite"] for row in valid} - selected):
                errors.append(f"Missing selection for {name} in {stage} assignment")
    if incomplete and not errors:
        raise ValueError("Incomplete native assignment evidence")
    return errors
