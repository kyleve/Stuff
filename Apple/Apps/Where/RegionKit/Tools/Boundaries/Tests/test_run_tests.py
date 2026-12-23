"""A successful process alone cannot prove the converter fixtures ran."""

from contextlib import redirect_stderr
import io
import unittest

from run_tests import verify


class BoundaryRunnerTests(unittest.TestCase):
    def test_no_discovered_cases(self):
        with self.assertRaisesRegex(ValueError, "nonempty"):
            verify(unittest.TestSuite())

    def test_successful_partial_run(self):
        class Partial(unittest.TestSuite):
            def run(self, result, debug=False):
                return next(iter(self)).run(result)

        class Fixture(unittest.TestCase):
            def test_first(self):
                pass

            def test_second(self):
                pass

        suite = Partial([Fixture("test_first"), Fixture("test_second")])
        with (
            redirect_stderr(io.StringIO()),
            self.assertRaisesRegex(ValueError, "did not complete"),
        ):
            verify(suite)
