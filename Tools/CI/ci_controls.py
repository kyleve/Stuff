"""Explain CI work outside the suite counts. No row here is execution evidence."""

import re

from Tools.CI.ci_actions_evidence import step_flags
from Tools.CI.ci_paths import MR_REVIEW_RUNNER


RUNTIME = "27.2"


def controls(root, jobs, decision):
    """List the effective route's setup and gates, keeping conditional work explicit."""
    rows = []

    def worker(provider, job, environment, **pins):
        def step(role, name, command, **details):
            rows.append(
                dict(
                    provider=provider,
                    job=job,
                    environment=environment,
                    role=role,
                    step=name,
                    command=command,
                    **pins,
                    **details,
                )
            )

        return step

    _actions(worker, root, jobs["github_actions"], decision)
    _circle(worker, root, jobs, decision)
    return rows


def _actions(worker, root, github, decision):
    flags = step_flags(decision.outputs())
    nightly = decision.selection == "nightly"
    classify = worker("github_actions", github["classifier"], "Linux")
    classify(
        "selection",
        "Select validation for this checkout",
        "python3 -m Tools.CI.ci_nightly"
        if nightly
        else "python3 -m Tools.CI.ci_changes",
    )
    history = "python3 -m Tools.CI.ci_review_history"
    classify(
        "verification",
        "Verify published Mr Review history",
        history + (" --linux --test" if decision.run_native else " --linux"),
    )
    classify(
        "verification",
        github["selection_step"],
        "python3 -m Tools.CI.ci_changes --verify",
    )
    # This Linux check survives a documentation skip. The Mac lint suite
    # repeats it with a different toolchain only when lint is selected.
    classify(
        "verification",
        "Agent guidance check",
        "mise exec ruby -- ./sync-agents --check",
    )
    for key, job in github["job_names"].items():
        if flags[github["workers"][job]] != "true":
            continue
        if key == "test-web":
            worker("github_actions", job, "Linux")(
                "verification",
                "Verify CircleCI web assignment",
                "python3 -m Tools.CI.ci_web_verifier",
            )
            continue
        mac = worker("github_actions", job, "macOS")
        if key == "test-macos":
            mac(
                "verification",
                "Compare native ownership",
                "python3 -m Tools.CI.ci_actions_ownership",
            )
            if (root / MR_REVIEW_RUNNER).is_file():
                mac(
                    "installation",
                    "Install Mr Review renderer dependencies",
                    "mise exec -- npm ci --workspaces=false",
                )
        if key == "format":
            mac("verification", "Verify published Mr Review history", history)
        if key == "test-tools":
            mac(
                "selection",
                "Select tool dependencies",
                "python3 -m Tools.CI.ci_observation setup",
            )
        if key in {"format", "test-tools"}:
            mac(
                "installation",
                "Install web lint dependencies"
                if key == "format"
                else "Install site dependencies",
                "mise exec -- npm ci",
            )
        if key == "test-tools":
            mac(
                "installation",
                "Install locked Ruby dependencies",
                "mise exec -- bundle install",
            )
        for name, step in github["steps"].items():
            if step["job"] == job and name.startswith("Verify ") and "suites" in name:
                mac("verification", name, "python3 -m Tools.CI.ci_observation verify")

    if nightly:
        controller = worker(
            "github_actions", github["nightly_jobs"]["nightly-native"], "Linux"
        )
        controller(
            "orchestration",
            github["nightly_native_step"],
            "python3 -m Tools.CI.ci_nightly_native",
        )
        complete = worker(
            "github_actions", github["nightly_jobs"]["nightly-complete"], "Linux"
        )
        complete(
            "verification",
            github["nightly_complete_step"],
            "printf 'Full GitHub and CircleCI validation passed for %s.\\n'",
            when="all nightly jobs succeeded",
        )


def _circle(worker, root, jobs, decision):
    circle = jobs["circleci"]
    setup = worker("circleci", "select-workflows", "Linux")
    setup(
        "selection", "Select validation and continue", "python3 -m Tools.CI.ci_circleci"
    )
    if not decision.run_native:
        skipped = worker("circleci", circle["skipped_job"], "Linux")
        skipped(
            "skip",
            "Verify the skipped validation decision",
            "python3 -m Tools.CI.ci_circleci_policy skip",
        )
        return

    pin = root / ".xcode-version"
    if pin.is_symlink() or not pin.is_file():
        raise ValueError("Missing regular Xcode pin")
    xcode = pin.read_text().strip()
    if not re.fullmatch(r"[0-9]+\.[0-9]+", xcode):
        raise ValueError("Invalid Xcode pin")
    pins = {"xcode": xcode, "runtime": RUNTIME}
    builder, units, snapshots, verifier = circle["jobs"]
    review = decision.selection == "review"
    build = worker(
        "circleci", circle["mr_review_job"] if review else builder, "macOS", **pins
    )
    if not review:
        build(
            "verification",
            "Check setup ownership before installing tools",
            "python3 .circleci/selection.py preflight",
        )
    build("installation", "Install pinned tools", "mise install")
    build("setup", "Generate project and resolve Swift packages", "./ide --no-open")
    if review:
        build(
            "verification",
            "Verify the focused validation decision",
            "python3 -m Tools.CI.ci_circleci_policy mr_review",
        )
    else:
        build(
            "selection",
            "Preview affected tests against the pinned PR",
            "python3 .circleci/selection.py prepare",
        )
    for command in (
        "python3 -m unittest Tools.Architecture.Tests.test_direct_imports",
        "python3 -m Tools.Architecture.swift_layout_lint",
        "mise exec -- tuist inspect dependencies --only implicit",
    ):
        build(
            "verification",
            "Check Swift imports, layout and implicit project dependencies",
            command,
        )
    if review:
        build(
            "setup",
            "Hydrate Mr Review snapshot references",
            "python3 .circleci/mr_review_tests.py hydrate",
        )
        build(
            "verification",
            "Check Mr Review bundle and snapshot coverage",
            "python3 .circleci/mr_review_tests.py verify",
        )
        return

    # Enumeration alone may require the snapshot scheme even if the preview
    # assigned no snapshot bundles. Only the pinned builder can decide.
    build(
        "fixture",
        "Prepare installer-site snapshot fixture",
        "python3 .circleci/installer_snapshot_fixture.py prepare",
        when="snapshot scheme required",
        output="InstallerSiteSnapshots.json",
        consumer="ToolsSnapshotTests",
    )
    build("build", "Run tests", "python3 .circleci/selection.py build")
    build(
        "verification",
        "Associate the selection with the completed test build",
        "python3 .circleci/selection.py bind",
    )
    for job, kind in ((units, "units"), (snapshots, "snapshots")):
        run = worker("circleci", job, "macOS", **pins)
        run(
            "selection",
            "Validate the build and select assigned tests",
            f"python3 .circleci/selection.py assign {kind}",
        )
        run(
            "verification",
            "Compare actual coverage with the Mac preview",
            f"python3 .circleci/selection.py {kind}",
            when="nonempty assignment",
        )
        if kind == "units":
            run(
                "enumeration",
                "Validate changed snapshot inventory with Xcode",
                "bash .circleci/validate_snapshot_inventory.sh",
                when="unless the pinned PR proves the inventory unchanged",
            )
        else:
            run(
                "setup",
                "Hydrate assigned snapshot references",
                "./snapshot-shards hydrate",
                when="nonempty shard",
            )
            run(
                "verification",
                "Validate snapshot shard execution",
                "./snapshot-shards verify-execution",
                when="nonempty shard",
            )
    verify = worker("circleci", verifier, "Linux")
    verify(
        "verification",
        "Verify the builder and every worker on this workflow",
        "python3 .circleci/verify_coverage.py",
    )
    if decision.selection == "nightly":
        # The full inventory includes independently gated workflows. A nightly
        # test run alone never authorizes a capture or signed build.
        audiences = worker(
            "circleci", jobs["daily_where_audiences"]["job"], "macOS", xcode=xcode
        )
        audiences(
            "build",
            "Build selected Where audience",
            "mise exec -- tuist xcodebuild build",
            when="separate Where audience schedule on main",
        )
        capture = worker("circleci", "Export Flyover", "macOS", **pins)
        capture(
            "publication",
            "Capture registered Flyover apps",
            "python3 -m Tools.Flyover.flyover_ci",
            when="separate flyover_export request on main",
        )
        archive = worker("circleci", "Archive App", "macOS", xcode=xcode)
        archive(
            "publication",
            "Archive and export selected app",
            "./signing archive",
            when="separate installer_archive request on main",
        )


def select_tool_setup(root, rows, selection, *, revision=None):
    from Tools.CI.tool_consumers import tool_setup

    setup = tool_setup(root, selection, revision=revision)
    steps = {
        "Install site dependencies": setup["npm"],
        "Install locked Ruby dependencies": setup["bundler"],
    }
    return [row for row in rows if steps.get(row["step"], True)]


def web_controls(worker):
    if not worker:
        return
    common = dict(
        provider="circleci",
        job=worker["job"],
        environment="macOS",
        resource_class=worker["resource_class"],
    )
    yield dict(
        **common,
        role="installation",
        step="Install site dependencies",
        command="mise exec -- npm ci",
    )
    if worker["browser_workspaces"]:
        yield dict(
            **common,
            role="installation",
            step="Install browsers",
            command="mise exec -- npx playwright install --only-shell chromium webkit",
        )
