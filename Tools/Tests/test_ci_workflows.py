"""Guard required checks and the boundary before expensive runner allocation."""

import ast
import json
import itertools
import re
from pathlib import Path
import tempfile
import subprocess
import unittest

from Tools.repository import repository_root


class CIWorkflowTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = repository_root(__file__)
        cls.validation_jobs = json.loads(
            (root / "Tools/ci-validation-jobs.json").read_text()
        )
        cls.web_lock = json.loads((root / "package-lock.json").read_text())
        cls.github, cls.setup, cls.continued, cls.distribution = json.loads(
            subprocess.check_output(
                [
                    "ruby",
                    "-ryaml",
                    "-rjson",
                    "-e",
                    "puts JSON.generate(ARGV.map { |path| YAML.load_file(path) })",
                    str(root / ".github/workflows/ci.yml"),
                    str(root / ".circleci/config.yml"),
                    str(root / ".circleci/continue.yml"),
                    str(root / ".github/workflows/installer-distribute-app.yml"),
                ],
                text=True,
            )
        )
        cls.native_workflow = cls.continued["workflows"][
            cls.validation_jobs["circleci"]["workflow"]
        ]

    def test_github_keeps_workflow_triggers(self):
        triggers = self.github.get("on", self.github.get("true"))
        self.assertEqual(set(triggers), {"push", "pull_request", "workflow_dispatch"})
        self.assertEqual(triggers["pull_request"], {"branches": ["main"]})
        self.assertEqual(triggers["push"], {"branches": ["main"]})

    def test_ci_web_install_excludes_the_backlog_cli(self):
        self.assertFalse(
            any(
                f"/{path}".endswith("/node_modules/@schpet/linear-cli")
                for path in self.web_lock["packages"]
            )
        )

    def test_manifest_matches_github_classifier_and_all_workers(self):
        jobs = self.github["jobs"]
        expected = self.validation_jobs["github_actions"]
        self.assertEqual(jobs["changes"]["name"], expected["classifier"])
        self.assertEqual(len({job["name"] for job in jobs.values()}), len(jobs))
        self.assertEqual(
            sorted(job["name"] for key, job in jobs.items() if key != "changes"),
            sorted(expected["workers"]),
        )

    def test_manifest_matches_all_native_validation_jobs(self):
        jobs = [
            (key, options["name"])
            for item in self.native_workflow["jobs"]
            for key, options in item.items()
        ]
        self.assertEqual(len({name for _, name in jobs}), len(jobs))
        focused = {
            "validation-skipped": "skipped_job",
            "mr-review-ios": "mr_review_job",
            "where-core-ios": "where_core_job",
        }
        for job, field in focused.items():
            self.assertEqual(
                [name for key, name in jobs if key == job],
                [self.validation_jobs["circleci"][field]],
            )
        full_names = [name for key, name in jobs if key not in focused]
        self.assertEqual(
            sorted(full_names), sorted(self.validation_jobs["circleci"]["jobs"])
        )

    def test_snapshot_inventory_runs_once_after_exporting_unit_results(self):
        jobs = self.continued["jobs"]
        owners = [
            (job, index)
            for job, config in jobs.items()
            for index, step in enumerate(config["steps"])
            if isinstance(step, dict)
            and isinstance(step.get("run"), dict)
            and step["run"].get("command")
            == "bash .circleci/validate_snapshot_inventory.sh"
        ]
        self.assertEqual([job for job, _ in owners], ["test-ios"])
        steps = jobs["test-ios"]["steps"]
        _, gate = owners[0]
        self.assertTrue(any("export_test_results" in step for step in steps[:gate]))
        self.assertTrue(
            any("collect_diagnostics" in step for step in steps[gate + 1 :])
        )

    def test_every_github_worker_uses_the_same_fail_safe_selection(self):
        jobs = self.github["jobs"]
        for key, job in jobs.items():
            if key == "changes":
                continue
            with self.subTest(job=key):
                self.assertEqual(job["needs"], "changes")
                self.assertIn("!cancelled()", job["if"])
                self.assertIn("needs.changes.result != 'success'", job["if"])
                self.assertIn(
                    "needs.changes.outputs.skip_validation != 'true'", job["if"]
                )
                self.assertIn(
                    "!contains(github.event.pull_request.title, 'NO-CI')", job["if"]
                )
        classifier = jobs["changes"]
        self.assertEqual(classifier["runs-on"], "ubuntu-latest")
        self.assertEqual(classifier["steps"][0]["with"]["fetch-depth"], 0)
        command = classifier["steps"][1]
        self.assertIn("Tools.ci_changes", command["run"])
        self.assertEqual(
            command["env"]["CI_HEAD_SHA"],
            "${{ github.event.pull_request.head.sha || github.sha }}",
        )
        self.assertEqual(
            command["env"]["CI_BASE_SHA"],
            "${{ github.event_name == 'push' && github.event.before || github.event.pull_request.base.sha }}",
        )

    def test_web_ci_uses_a_node_only_toolchain_and_headless_browser_install(self):
        job = self.github["jobs"]["test-web"]
        self.assertEqual(job["env"]["MISE_ENABLE_TOOLS"], "node")
        setup = next(
            step for step in job["steps"] if step.get("uses") == "jdx/mise-action@v3"
        )
        self.assertEqual(setup["with"]["install_args"], "node")
        browsers = next(
            step["run"]
            for step in job["steps"]
            if step.get("name") == "Install browsers"
        )
        self.assertIn("playwright install --only-shell chromium webkit", browsers)

    def test_web_job_selects_mosaic_checks_only_after_successful_classification(self):
        job = self.github["jobs"]["test-web"]
        self.assertEqual(
            self.github["jobs"]["changes"]["outputs"]["run_mosaic_browser"],
            "${{ steps.classify.outputs.run_mosaic_browser }}",
        )
        for result, mosaic, browser in (
            ("success", "true", "true"),
            ("success", "false", "true"),
            ("success", "false", "false"),
            ("success", "", ""),
            ("failure", "true", "false"),
        ):
            with self.subTest(result=result, mosaic=mosaic, browser=browser):
                values = {
                    "needs.changes.result": result,
                    "needs.changes.outputs.subway_mosaic_only": mosaic,
                    "needs.changes.outputs.run_mosaic_browser": browser,
                }
                focused = self.condition(
                    job["env"]["SUBWAY_MOSAIC_ONLY"],
                    values,
                )
                self.assertEqual(focused, result == "success" and mosaic == "true")
                values["env.SUBWAY_MOSAIC_ONLY"] = str(focused).lower()
                commands = "\n".join(
                    step["run"]
                    for step in job["steps"]
                    if "run" in step
                    and ("if" not in step or self.condition(step["if"], values))
                )
                self.assertIn("playwright install", commands)
                for command in (
                    "./prototype build SubwayMosaic",
                    "test:browser --workspace stuff-subway-mosaic",
                ):
                    self.assertEqual(
                        command in commands,
                        result != "success" or browser != "false",
                        command,
                    )
                for command in (
                    "eslint SubwayMosaic",
                    "stylelint 'SubwayMosaic/src/",
                    "./prototype check SubwayMosaic",
                    "test:unit --workspace stuff-subway-mosaic",
                    "test_published_catalog_command_builds_an_empty_site_before_first_publication",
                    "test_editor_uses_the_feed_directory_on_a_custom_domain",
                ):
                    self.assertEqual(command in commands, focused, command)
                for command in (
                    "check --workspaces",
                    "test:unit --workspaces",
                    "test:browser --workspace stuff-flyover-site",
                ):
                    self.assertEqual(command in commands, not focused, command)

    def test_boundary_fixtures_run_in_tool_tests_unless_classified_as_unrelated(self):
        jobs = self.github["jobs"]
        self.assertEqual(
            jobs["changes"]["outputs"]["run_boundary_tests"],
            "${{ steps.classify.outputs.run_boundary_tests }}",
        )
        step = next(
            step
            for step in jobs["test-tools"]["steps"]
            if "unittest discover -s Where/RegionKit/Tools " in step.get("run", "")
        )
        self.assertIn("Where/RegionKit/Tools/requirements-boundaries.txt", step["run"])
        self.assertEqual(
            step["if"],
            "${{ needs.changes.result != 'success' || needs.changes.outputs.run_boundary_tests != 'false' }}",
        )

    def test_mac_jobs_require_the_review_runner(self):
        steps = self.github["jobs"]["test-macos"]["steps"]
        commands = [
            s["run"]
            for s in steps
            if s.get("if") == "hashFiles('MrReview/Tools/test.rb') != ''"
        ]
        self.assertIn("mise exec -- ruby MrReview/Tools/test.rb", commands)
        self.assertIn("-scheme MrReview", "\n".join(commands))

    def test_installer_preflight_uses_main_controller_and_exact_pr_source(self):
        jobs = self.github["jobs"]
        self.assertEqual(
            jobs["changes"]["outputs"]["run_installer_preflight"],
            "${{ steps.classify.outputs.run_installer_preflight }}",
        )
        job = jobs["test-macos"]
        self.assertEqual(
            job["env"]["RUN_INSTALLER_PREFLIGHT"],
            "${{ needs.changes.result != 'success' || needs.changes.outputs.run_installer_preflight != 'false' }}",
        )
        steps = {step.get("name"): step for step in job["steps"]}
        source = steps["Check out installer source"]
        controller = steps["Check out the deployed signing controller"]
        self.assertEqual(
            source["with"]["ref"],
            "${{ github.event.pull_request.head.sha || github.sha }}",
        )
        self.assertEqual(controller["with"]["ref"], "main")
        self.assertFalse(source["with"]["persist-credentials"])
        self.assertFalse(controller["with"]["persist-credentials"])
        generate = steps["Generate the installer source project"]
        self.assertEqual(generate["working-directory"], source["with"]["path"])
        self.assertIn("./ide --no-open", generate["run"])
        verify = steps["Verify the unsigned installer handoff"]
        self.assertIn(
            "signing_preflight.rb installer-controller installer-source", verify["run"]
        )
        self.assertIn(
            "signing_preflight.rb installer-source installer-source", verify["run"]
        )
        for step in (source, controller, generate, verify):
            self.assertEqual(step["if"], "env.RUN_INSTALLER_PREFLIGHT == 'true'")

    def test_github_reads_evidence_only_on_main_pushes_and_same_repo_prs(self):
        classifier = self.github["jobs"]["changes"]
        command = classifier["steps"][1]
        self.assertEqual(
            classifier["permissions"],
            {
                key: "read"
                for key in (
                    "contents",
                    "actions",
                    "pull-requests",
                    "statuses",
                )
            },
        )
        for event, source, expected in (
            ("push", "", "read-token"),
            ("pull_request", "owner/Stuff", "read-token"),
            ("pull_request", "fork/Stuff", ""),
            ("workflow_dispatch", "", ""),
        ):
            token = self.condition(
                command["env"]["GH_TOKEN"],
                {
                    "github.event_name": event,
                    "github.event.pull_request.head.repo.full_name": source,
                    "github.repository": "owner/Stuff",
                    "github.token": "read-token",
                },
            )
            self.assertEqual(token, expected, (event, source))
        self.assertEqual(
            command["env"]["CI_PR_NUMBER"], "${{ github.event.pull_request.number }}"
        )
        self.assertIn('--pr-number "$CI_PR_NUMBER"', command["run"])
        base = next(
            step
            for step in classifier["steps"]
            if step.get("name") == "PR base ${{ github.event.pull_request.base.sha }}"
        )
        self.assertEqual(base["if"], "github.event_name == 'pull_request'")
        self.assertNotIn("continue-on-error", base)
        self.assertEqual(
            command["env"]["CI_PUSH_FORCED"], "${{ toJSON(github.event.forced) }}"
        )
        self.assertIn('--push-forced "$CI_PUSH_FORCED"', command["run"])
        self.assertIn('--branch "$GITHUB_REF_NAME"', command["run"])
        self.assertIn('--repository "$GITHUB_REPOSITORY"', command["run"])

    def test_circleci_continues_once_and_inherits_original_parameters(self):
        self.assertTrue(self.setup["setup"])
        self.assertNotIn("setup", self.continued)
        self.assertEqual(len(self.setup["workflows"]), 1)
        parameters = dict(self.continued["parameters"])
        self.assertEqual(
            parameters.pop("validation_scope"),
            {
                "type": "enum",
                "enum": ["full", "skip", "mr_review", "where_core"],
                "default": "full",
            },
        )
        self.assertEqual(parameters, self.setup["parameters"])
        job = self.setup["jobs"]["select-workflows"]
        self.assertIn("docker", job)
        self.assertNotIn("context", job)
        self.assertIn("Tools.ci_circleci", job["steps"][-1]["run"]["command"])
        for key, suffix in (
            ("CI_BASE_SHA", "base.sha"),
            ("CI_HEAD_SHA", "head.sha"),
            ("CI_PR_NUMBER", "number"),
        ):
            self.assertEqual(
                job["environment"][key],
                f"<< pipeline.event.github.pull_request.{suffix} >>",
            )

        self.assertEqual(
            job["environment"]["CI_CHECKOUT_SHA"], "<< pipeline.git.revision >>"
        )
        self.assertEqual(job["environment"]["CI_BRANCH"], "<< pipeline.git.branch >>")
        self.assertEqual(
            job["environment"]["CI_REPOSITORY"],
            "<< pipeline.event.github.repository.owner.login >>/<< pipeline.event.github.repository.name >>",
        )

    def test_guidance_checks_the_pr_checkout_tree_and_runs_again_in_required_lint(self):
        jobs = self.github["jobs"]
        classifier = jobs["changes"]
        checkout = classifier["steps"][0]["with"]
        self.assertNotIn("sparse-checkout", checkout)
        self.assertFalse(checkout["lfs"])
        self.assertEqual(self.github["env"]["MISE_NO_HOOKS"], "1")
        setup = next(
            step
            for step in classifier["steps"]
            if step.get("uses") == "jdx/mise-action@v3"
        )
        self.assertEqual(setup["with"]["install_args"], "ruby")
        classify_step = next(
            step for step in classifier["steps"] if step.get("id") == "classify"
        )
        self.assertIn("git rev-parse 'HEAD^{tree}'", classify_step["run"])
        proof_name = (
            "${{ github.event_name == 'pull_request' && "
            "format('Check agent guidance for PR #{0} on tree {1}', github.event.number, steps.classify.outputs.tree) "
            "|| 'Agent guidance check' }}"
        )
        for job, name in (
            (classifier, proof_name),
            (jobs["format"], "Agent guidance check"),
        ):
            check = next(step for step in job["steps"] if step.get("name") == name)
            self.assertEqual(check["run"], "mise exec ruby -- ./sync-agents --check")
            self.assertNotIn("if", check)
            self.assertNotIn("continue-on-error", check)
            self.assertNotIn("continue-on-error", job)
        self.assertNotIn("skip_validation", classifier["if"])
        self.assertIn("needs.changes.result != 'success'", jobs["format"]["if"])

    @staticmethod
    def condition(expression, substitutions):
        expression = expression.removeprefix("${{").removesuffix("}}")
        for source, value in substitutions.items():
            expression = expression.replace(source, repr(value))
        expression = expression.replace("&&", "and").replace("||", "or")
        expression = re.sub(r"!(?!=)", "not ", expression).strip()
        tree = ast.parse(expression, mode="eval")
        allowed = (
            ast.Expression,
            ast.BoolOp,
            ast.UnaryOp,
            ast.Compare,
            ast.Constant,
            ast.And,
            ast.Or,
            ast.Not,
            ast.Eq,
            ast.NotEq,
        )
        if not all(isinstance(node, allowed) for node in ast.walk(tree)):
            raise AssertionError(expression)
        return eval(compile(tree, "<job condition>", "eval"), {"__builtins__": {}})

    def test_required_workers_only_narrow_after_successful_classification(self):
        jobs = self.github["jobs"]
        catalog = self.validation_jobs["github_actions"]
        classifier = jobs["changes"]
        workers = set(catalog["workers"])
        skipped_workers = {"skip_validation": workers}
        for scope, skipped in {
            "mr_review": {"Tool Tests", "Web Checks & Tests"},
            "subway_mosaic": workers - {"Web Checks & Tests"},
            "where_core": {"Tool Tests", "Web Checks & Tests", "Build & Test (macOS)"},
            "tla": workers,
        }.items():
            output = f"{scope}_only"
            skipped_workers[output] = skipped
            self.assertEqual(set(catalog[f"{scope}_skipped_workers"]), skipped)
            self.assertEqual(
                classifier["outputs"][output],
                "${{ steps.classify.outputs." + output + " }}",
            )
            marker = next(
                step
                for step in classifier["steps"]
                if step.get("name") == catalog[f"{scope}_step"]
            )
            self.assertEqual(marker["if"], f"steps.classify.outputs.{output} == 'true'")
            self.assertNotIn("continue-on-error", marker)
        combinations = itertools.product(
            ("true", "false", ""), repeat=len(skipped_workers)
        )
        for result, outputs in itertools.product(("success", "failure"), combinations):
            selected = dict(zip(skipped_workers, outputs))
            # Each positive marker checks the other outputs before the job can succeed.
            if result == "success" and outputs.count("true") > 1:
                continue
            values = {
                "contains(github.event.pull_request.title, 'NO-CI')": False,
                "cancelled()": False,
                "github.event_name": "pull_request",
                "needs.changes.result": result,
            }
            for name, flag in selected.items():
                values[f"needs.changes.outputs.{name}"] = flag
            with self.subTest(result=result, **selected):
                skipped = {
                    job["name"]
                    for key, job in jobs.items()
                    if key != "changes" and not self.condition(job["if"], values)
                }
                expected = set()
                if result == "success":
                    for output, flag in selected.items():
                        if flag == "true":
                            expected = skipped_workers[output]
                self.assertEqual(skipped, expected)

                def step(job, name):
                    return next(s for s in jobs[job]["steps"] if s.get("name") == name)

                review = result == "success" and selected["mr_review_only"] == "true"
                where = result == "success" and selected["where_core_only"] == "true"
                host = step("test-macos", "Host-side regression tests")
                self.assertEqual(self.condition(host["if"], values), not review)
                lint = step("format", "Test lint rules")
                self.assertEqual(
                    self.condition(lint["if"], values), not (review or where)
                )
                arch = step("architecture", "Validate and enforce architecture")
                flags = arch["run"].removeprefix("./test --architecture-only ")
                self.assertEqual(
                    self.condition(flags, values),
                    "--skip-rule-tests" if review or where else "",
                )

    def test_linux_checks_every_affected_spec_even_for_mixed_changes(self):
        classifier = self.github["jobs"]["changes"]
        step = next(s for s in classifier["steps"] if s.get("id") == "tla")
        catalog = self.validation_jobs["github_actions"]
        self.assertEqual(
            step["name"],
            catalog["tla_check_step"] + " ${{ steps.classify.outputs.tla_specs }}",
        )
        marker = next(
            s for s in classifier["steps"] if s.get("name") == catalog["tla_step"]
        )
        self.assertIn('test "${{ steps.tla.outcome }}" = success', marker["run"])
        self.assertNotIn("continue-on-error", step)
        self.assertLess(step["timeout-minutes"], classifier["timeout-minutes"])
        # The launcher gets the pinned Java toolchain through mise.
        self.assertNotIn("TLA_JAVA", step["env"])
        self.assertIn(
            "jdx/mise-action@v3",
            [
                s.get("uses")
                for s in classifier["steps"][: classifier["steps"].index(step)]
            ],
        )
        self.assertEqual(
            step["env"]["TLA_SPECS"], "${{ steps.classify.outputs.tla_specs }}"
        )
        specs = "LaunchLifecycle LogRouting"
        for names in ("", specs):
            self.assertEqual(
                self.condition(step["if"], {"steps.classify.outputs.tla_specs": names}),
                bool(names),
            )
        with tempfile.TemporaryDirectory() as directory:
            checker = Path(directory) / "tla-check"
            checker.write_text('#!/bin/bash\nprintf "%s\\n" "$@"\nexit 42\n')
            checker.chmod(0o755)
            result = subprocess.run(
                ["bash", "-e", "-c", step["run"]],
                env={**step["env"], "TLA_SPECS": specs},
                cwd=directory,
                text=True,
                capture_output=True,
            )
            self.assertEqual(result.stdout.splitlines(), ["--", *specs.split()])
            self.assertEqual(result.returncode, 42, result.stderr)

    def test_required_lint_propagates_tla_failures_when_all_workers_run(self):
        jobs = self.github["jobs"]
        output = jobs["changes"]["outputs"]["tla_failed"]
        gate = next(
            step
            for step in jobs["format"]["steps"]
            if step.get("name") == "Require successful TLA+ checks"
        )
        self.assertNotIn("continue-on-error", gate)
        for tla_only, specs, outcome, expected in (
            ("false", "", "skipped", False),
            ("true", "", "skipped", True),
            ("true", "LogRouting", "success", False),
            ("true", "LogRouting", "failure", True),
            ("false", "LogRouting", "failure", True),
            ("false", "LogRouting", "cancelled", True),
        ):
            failed = self.condition(
                output,
                {
                    "steps.classify.outputs.tla_only": tla_only,
                    "steps.classify.outputs.tla_specs": specs,
                    "steps.tla.outcome": outcome,
                },
            )
            blocked = self.condition(
                gate["if"], {"needs.changes.outputs.tla_failed": str(failed).lower()}
            )
            self.assertEqual(blocked, expected, (tla_only, specs, outcome))
        result = subprocess.run(["bash", "-e", "-c", gate["run"]], capture_output=True)
        self.assertNotEqual(result.returncode, 0)

    def test_full_ci_discovers_the_review_coverage_guards(self):
        steps = self.github["jobs"]["test-tools"]["steps"]
        self.assertTrue(
            any(
                "unittest discover -s .circleci/Tests" in step.get("run", "")
                for step in steps
            )
        )

    def test_focused_ios_jobs_keep_swift_checks_from_tool_tests_and_builder(self):
        checks = self.continued["commands"]["check_swift_inputs"]["steps"]
        command = "\n".join(step["run"]["command"] for step in checks)
        for check in (
            "python3 -m unittest Tools.Tests.test_direct_imports",
            "python3 -m Tools.swift_layout_lint",
            "tuist inspect dependencies --only implicit",
        ):
            self.assertIn(check, command)
        for job in ("mr-review-ios", "where-core-ios"):
            self.assertIn("check_swift_inputs", self.continued["jobs"][job]["steps"])

    def test_review_job_runs_all_and_only_product_bundles(self):
        names = {
            "MrReviewCoreTests",
            "MrReviewUITests",
            "MrReviewTests",
            "MrReviewUISnapshotTests",
        }
        steps = self.continued["jobs"]["mr-review-ios"]["steps"]
        command = next(
            step["run_with_timeout"]["command"]
            for step in steps
            if "run_with_timeout" in step
        )
        self.assertEqual(command.split()[0], "./test")
        self.assertTrue(names)
        self.assertEqual(set(command.split(" --", 1)[0].split()[1:]), names)
        self.assertIn("--record never", command)
        self.assertIn("--skip-host-tests", command)
        for check in ("mr_review_tests.py hydrate", "mr_review_tests.py verify"):
            self.assertIn(check, json.dumps(steps))

    def test_where_core_job_runs_only_where_core_tests(self):
        steps = self.continued["jobs"]["where-core-ios"]["steps"]
        self.assertFalse(steps[0]["prepare_builder"]["require_site_dependencies"])
        commands = [
            step["run_with_timeout"]["command"]
            for step in steps
            if "run_with_timeout" in step
        ]
        self.assertEqual(len(commands), 1)
        command = commands[0]
        self.assertEqual(command.split(" --", 1)[0], "./test WhereCoreTests")
        self.assertIn("--skip-architecture", command)
        self.assertIn("--skip-host-tests", command)
        self.assertTrue(any("export_test_results" in step for step in steps))

    def test_circleci_only_allocates_workers_for_the_selected_scope(self):
        workflow = self.native_workflow
        self.assertIn(
            'pipeline.parameters.manual_full_gate == "true"', workflow["when"]
        )
        self.assertIn('pipeline.git.branch == "main"', workflow["when"])
        self.assertIn("NO-CI", workflow["when"])
        jobs = {
            "full": {"build-ios-tests", "test-ios", "snapshot"},
            "skip": {"validation-skipped"},
            "mr_review": {"mr-review-ios"},
            "where_core": {"where-core-ios"},
        }
        for manual, scope in itertools.product((False, True), jobs):
            values = {
                "pipeline.parameters.manual_full_gate": str(manual).lower(),
                "pipeline.parameters.validation_scope": scope,
            }
            selected = {
                key
                for item in workflow["jobs"]
                for key, options in item.items()
                if self.condition(options["filters"], values)
            }
            expected = jobs["full" if manual else scope]
            self.assertEqual(selected, expected, values)
        job = self.continued["jobs"]["validation-skipped"]
        self.assertIn("docker", self.continued["executors"][job["executor"]])
        self.assertEqual(len(job["steps"]), 1)
        self.assertIn("echo", job["steps"][0]["run"])

    def test_where_release_builds_run_only_in_the_daily_main_workflow(self):
        daily = self.validation_jobs["daily_where_audiences"]
        workflows = self.continued["workflows"]
        audience_jobs = [
            (name, item["build-where-audiences"])
            for name, workflow in workflows.items()
            for item in workflow["jobs"]
            if "build-where-audiences" in item
        ]
        self.assertEqual(audience_jobs, [(daily["workflow"], {"name": daily["job"]})])
        conditions = {
            'pipeline.event.name == "schedule"',
            'pipeline.git.branch == "main"',
            'pipeline.config.ref == "refs/heads/main"',
        }
        workflow_condition = workflows[daily["workflow"]]["when"]
        self.assertEqual(set(workflow_condition.split(" and ")), conditions)
        self.assertIn(
            f"({workflow_condition})",
            self.setup["workflows"]["Select workflows"]["when"],
        )
        audience = self.continued["jobs"]["build-where-audiences"]
        self.assertIn("macos", self.continued["executors"][audience["executor"]])
        self.assertEqual(audience["parallelism"], 2)
        commands = "\n".join(
            step["run"]["command"] for step in audience["steps"] if "run" in step
        )
        self.assertIn('0) scheme="Where Beta"', commands)
        self.assertIn('1) scheme="Where App Store"', commands)

    def test_schedule_halts_before_continuation_only_after_verified_success(self):
        steps = self.setup["jobs"]["select-workflows"]["steps"]
        gate = next(step["when"] for step in steps[:-1] if "when" in step)
        self.assertEqual(
            gate["condition"],
            {
                "and": [
                    {"equal": ["schedule", "<< pipeline.event.name >>"]},
                    {"equal": ["false", "<< pipeline.parameters.manual_full_gate >>"]},
                ]
            },
        )
        command = gate["steps"][0]["run"]["command"]
        shell = """
            proof_status="$1"
            python3() { [[ "$*" == "-m Tools.ci_daily_audiences" ]] || exit 99; return "$proof_status"; }
            circleci-agent() { [[ "$*" == "step halt" ]] || exit 99; echo halted; }
        """
        for proof_status, expected in ((0, "halted"), (1, ""), (2, "")):
            with self.subTest(proof_status=proof_status):
                result = subprocess.check_output(
                    [
                        "bash",
                        "-eu",
                        "-c",
                        shell + command,
                        "selector",
                        str(proof_status),
                    ],
                    text=True,
                )
                self.assertEqual(result.strip(), expected)

    def test_superseded_main_halts_only_after_uploading_its_marker(self):
        steps = self.continued["jobs"]["archive-app"]["steps"]
        upload = next(
            i
            for i, step in enumerate(steps)
            if isinstance(step, dict) and "store_artifacts" in step
        )
        marker_dir = steps[upload]["store_artifacts"]
        self.assertEqual(
            marker_dir,
            {"path": "/tmp/installer-archive/eligibility", "destination": "installer"},
        )
        prepare = steps[upload - 1]["run"]["command"]
        self.assertIn('mkdir -p "$RUNNER_TEMP/eligibility"', prepare)
        self.assertIn(
            '--superseded-marker "$RUNNER_TEMP/eligibility/superseded-main"', prepare
        )
        halt = steps[upload + 1]["run"]["command"]
        self.assertTrue(
            any(
                "Install temporary signing material" in str(step)
                for step in steps[upload + 2 :]
            )
        )
        for stale in (False, True):
            with self.subTest(stale=stale), tempfile.TemporaryDirectory() as temporary:
                directory = Path(temporary) / "eligibility"
                directory.mkdir()
                if stale:
                    (directory / "superseded-main").write_text("superseded commit")
                output = subprocess.check_output(
                    [
                        "bash",
                        "-eu",
                        "-c",
                        'RUNNER_TEMP=$1; circleci-agent() { [[ "$*" == "step halt" ]] && echo halted; }; '
                        + halt,
                        "test",
                        temporary,
                    ],
                    text=True,
                )
                self.assertEqual(output.strip(), "halted" if stale else "")

    def test_archive_handoff_routes_ready_skipped_and_failed_jobs(self):
        jobs = self.distribution["jobs"]
        archive = jobs["archive"]
        steps = archive["steps"]
        self.assertEqual(
            archive["outputs"]["outcome"], "${{ steps.archive.outputs.outcome }}"
        )
        controller = next(step for step in steps if step.get("id") == "archive")
        self.assertIn('--github-output "$GITHUB_OUTPUT"', controller["run"])
        cleanup = next(
            step for step in steps if "--clear-superseded" in step.get("run", "")
        )
        upload = next(
            step for step in steps if "upload-artifact" in step.get("uses", "")
        )
        self.assertEqual(cleanup["if"], "steps.archive.outputs.outcome == 'superseded'")
        self.assertEqual(upload["if"], "steps.archive.outputs.outcome == 'archived'")
        self.assertEqual(upload["with"]["if-no-files-found"], "error")
        # Ruby and these Actions gates share the same boolean and comparison operators.
        script = f"""
            def always; true; end
            needs = JSON.parse(ARGV.fetch(0), object_class: OpenStruct)
            puts JSON.generate([{jobs["publish"]["if"]}, {jobs["publication-failed"]["if"]}])
        """
        for action, result, outcome, publish, expected in (
            ("publish", "success", "archived", "success", [True, False]),
            ("publish", "success", "archived", "failure", [True, True]),
            ("publish", "success", "superseded", "skipped", [False, False]),
            ("publish", "failure", "superseded", "skipped", [False, True]),
            ("publish", "failure", "", "skipped", [False, True]),
            ("publish", "success", "", "skipped", [False, True]),
            ("retire", "skipped", "", "success", [True, False]),
        ):
            with self.subTest(
                action=action, result=result, outcome=outcome, publish=publish
            ):
                needs = {
                    "plan": {"result": "success", "outputs": {"action": action}},
                    "archive": {"result": result, "outputs": {"outcome": outcome}},
                    "publish": {"result": publish},
                }
                actual = subprocess.check_output(
                    ["ruby", "-rjson", "-rostruct", "-e", script, json.dumps(needs)],
                    text=True,
                )
                self.assertEqual(json.loads(actual), expected)

    def test_publication_workflows_remain_separate_from_validation_selection(self):
        for name in ("Flyover Export", "Installer Archive"):
            workflow = self.continued["workflows"][name]
            self.assertNotIn("skip_validation", json.dumps(workflow))
            self.assertNotIn("validation_scope", json.dumps(workflow))
            self.assertIn('pipeline.event.name == "api"', workflow["when"])
            self.assertIn('pipeline.config.ref == "refs/heads/main"', workflow["when"])
        archive = self.continued["workflows"]["Installer Archive"]["jobs"][0]
        self.assertEqual(
            archive["archive-app"]["context"], "where-distribution-signing"
        )
