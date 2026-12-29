"""The daily export must select the Where recorder that writes the requested atlas."""

import unittest

from Tools.Flyover.flyover_apps import load_app


class WhereFlyoverTests(unittest.TestCase):
    def test_registration_selects_the_requested_atlas(self):
        # The smoke test also runs successfully, but writes its own small sample.
        self.assertEqual(
            load_app("where").test_identifier,
            "WhereUISnapshotTests/WhereFlyoverWebExportTests/exportsRequestedAtlas()",
        )
