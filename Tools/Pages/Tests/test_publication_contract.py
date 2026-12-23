"""Guard existing publication behaviors independently of the discovered results."""

import unittest
from unittest.mock import patch

from Tools.Pages.Tests import test_publication
from Tools.repository import repository_root
from Tools.Testing.ToolRunner.Sources.tool_tests import cases


def missing_publication_cases():
    # A case deleted before discovery cannot be caught by comparing the
    # selected suite with the cases that reported results.
    required = {
        "test_published_catalog_command_builds_an_empty_site_before_first_publication",
        "test_editor_uses_the_feed_directory_on_a_custom_domain",
        "test_incomplete_editor_stops_publication_before_exposing_the_installer",
    }
    suite = unittest.TestLoader().loadTestsFromModule(test_publication)
    observed = {case.id().rsplit(".", 1)[-1] for case in cases(suite)}
    return required - observed


class PublicationContractTests(unittest.TestCase):
    def test_required_publication_behaviors_are_still_discovered(self):
        self.assertEqual(missing_publication_cases(), set())

    def test_a_module_hook_cannot_silently_remove_a_required_behavior(self):
        omitted = "test_editor_uses_the_feed_directory_on_a_custom_domain"

        def filtered(loader, suite, pattern):
            return unittest.TestSuite(
                case for case in cases(suite) if not case.id().endswith("." + omitted)
            )

        with patch.object(test_publication, "load_tests", filtered, create=True):
            self.assertEqual(missing_publication_cases(), {omitted})

    def test_deployment_builds_once_then_composes_before_upload(self):
        path = repository_root(__file__) / ".github/workflows/installer-pages.yml"
        workflow = path.read_text()
        for step in (
            "mise exec node -- npm ci",
            "python3 -m Tools.Pages.Sources.build",
            "--published-catalog",
            "python3 -m Tools.Flyover.Sources.flyover_pages",
            "actions/upload-pages-artifact",
        ):
            self.assertEqual(workflow.count(step), 1, step)
        self.assertNotIn(
            "Tools.InstallerKit.Website.Sources.installer_update_site", workflow
        )
        self.assertLess(
            workflow.index("npm ci"), workflow.index("Tools.Pages.Sources.build")
        )
        self.assertLess(
            workflow.index("Tools.Pages.Sources.build"),
            workflow.index("Tools.Flyover.Sources.flyover_pages"),
        )
        self.assertLess(
            workflow.index("Tools.Flyover.Sources.flyover_pages"),
            workflow.index("actions/upload-pages-artifact"),
        )
        self.assertNotIn("continue-on-error", workflow)
