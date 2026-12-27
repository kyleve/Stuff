"""Run a standalone Python suite and reject empty or entirely skipped discovery."""

import argparse
import sys
import unittest


class SuiteResult(unittest.TextTestResult):
    passed = False

    def addSuccess(self, test):
        self.passed = True
        super().addSuccess(test)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory")
    suite = unittest.TestLoader().discover(parser.parse_args().directory)
    result = unittest.TextTestRunner(resultclass=SuiteResult).run(suite)
    if not result.wasSuccessful():
        sys.exit(1)
    if not result.passed:
        sys.exit("error: no passing tests in this suite")
