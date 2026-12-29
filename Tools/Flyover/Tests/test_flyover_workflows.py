import unittest

from Tools.repository import repository_root
from Tools.Testing.workflows import load_workflows


class FlyoverWorkflowTests(unittest.TestCase):
    def test_credential_diagnostic_does_not_read_header_values(self):
        text = (repository_root(__file__) / ".circleci/continue.yml").read_text()
        diagnostic = text.split("  validate_build_environment:", 1)[1].split(
            "  validate_simulator_environment:", 1
        )[0]
        self.assertIn(
            "git config --local --name-only --get-regexp 'credential|extraheader'",
            diagnostic,
        )
        self.assertNotIn("sed -E", diagnostic)

    def test_publication_jobs_never_restore_or_save_shared_caches(self):
        setup, config = load_workflows(".circleci/config.yml", ".circleci/continue.yml")
        self.assertNotIn("cache", str(setup["jobs"]))
        self.assertNotIn("context", str(setup))

        def cache_steps(steps, parameters):
            found = []
            for step in steps:
                if isinstance(step, str):
                    step = {step: {}}
                for name, value in step.items():
                    if name in ("restore_cache", "save_cache"):
                        found.append(name)
                    elif name in ("when", "unless"):
                        # Only the literal cache switch can prove a step is
                        # unreachable. Inspect both sides of other conditions.
                        if value["condition"] == "<< parameters.use_caches >>" and (
                            parameters["use_caches"] == (name == "unless")
                        ):
                            continue
                        found.extend(cache_steps(value["steps"], parameters))
                    elif name in config["commands"]:
                        command = config["commands"][name]
                        arguments = {
                            key: item.get("default")
                            for key, item in command.get("parameters", {}).items()
                        }
                        arguments.update(value or {})
                        found.extend(cache_steps(command["steps"], arguments))
            return found

        for job in ("export-flyover", "archive-app"):
            self.assertEqual(cache_steps(config["jobs"][job]["steps"], {}), [], job)
        for job in ("build-where-audiences", "build-ios-tests"):
            steps = cache_steps(config["jobs"][job]["steps"], {})
            self.assertEqual(steps.count("restore_cache"), 3, job)
            self.assertEqual(steps.count("save_cache"), 3, job)

    def test_daily_controller_and_shared_pages_are_wired(self):
        root = repository_root(__file__)
        daily = (root / ".github/workflows/flyover-daily.yml").read_text()
        self.assertIn("cron: '23 9 * * *'", daily)
        self.assertIn("github.ref == 'refs/heads/main'", daily)
        self.assertIn("persist-credentials: false", daily)
        self.assertIn("Tools.Flyover.flyover_distribution", daily)
        self.assertNotIn("deploy-pages", daily)
        pages = (root / ".github/workflows/installer-pages.yml").read_text()
        self.assertLess(
            pages.index("Tools.Flyover.flyover_pages"),
            pages.index("actions/upload-pages-artifact"),
        )
