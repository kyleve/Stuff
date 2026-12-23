"""Read publication metadata without importing the Pages builder."""

import unittest

from Tools.Pages.SiteRegistry.Sources.sites import publication_sites


GUIDE = {"pages": "guide/", "scripts": {"build": "node build.mjs"}}


class RegistrationTests(unittest.TestCase):
    def test_only_standalone_workspace_builds_may_publish(self):
        site = {**GUIDE, "path": "Web/Guide"}
        for scripts in (
            {},
            {"build": "npm test"},
            {"build": "npm publish"},
            {"build": "node build.mjs && npm test"},
            {"build": "node build.mjs", "prebuild": "npm test"},
            {"build": "node build.mjs", "postbuild": "npm publish"},
        ):
            with (
                self.subTest(scripts=scripts),
                self.assertRaisesRegex(ValueError, "build script"),
            ):
                publication_sites({"guide": {**site, "scripts": scripts}})

    def test_unsafe_and_overlapping_directories_fail_registration(self):
        site = {**GUIDE, "path": "Web/Guide"}
        for mount in (
            None,
            "",
            "/",
            "/notes/",
            "../notes/",
            "notes/../",
            "notes%2f/",
            "guide/",
            "guide/chapter/",
            "apps/",
            "assets/",
            "manifests/",
            "_astro/",
            "flyover/",
        ):
            with (
                self.subTest(mount=mount),
                self.assertRaisesRegex(ValueError, "directory"),
            ):
                publication_sites(
                    {
                        "guide": site,
                        "other": {**site, "path": "Web/Notes", "pages": mount},
                    }
                )
