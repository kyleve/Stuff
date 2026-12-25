import unittest


from Tools.Testing.Sources.profile_results import build_report, test_report


class ProfileResultsTests(unittest.TestCase):
    def test_build_report_orders_phases_and_typecheck_sites(self):
        log = """SwiftCompile (2 tasks) | 4.0 seconds
Link (1 task) | 1.0 seconds
/tmp/repo/Where/Feature/File.swift:2:3: warning: expression took 250ms to type-check
/tmp/repo/Shared/Core/File.swift:4:5: warning: function took 125ms to type-check
"""

        report = build_report(log, 100)

        self.assertLess(report.index("SwiftCompile"), report.index("Link"))
        self.assertIn("80%  SwiftCompile", report)
        self.assertLess(report.index("250ms"), report.index("125ms"))
        self.assertIn("Where/Feature/File.swift:2:3", report)

    def test_build_report_keeps_apple_roots(self):
        for path in (
            "Apple/Apps/Where/WhereUI/Test.swift",
            "Apple/Shared/JournalKit/Entry.swift",
        ):
            for prefix in ("", "/tmp/repo/", "/Users/Shared/checkout/"):
                with self.subTest(prefix=prefix, path=path):
                    log = f"{prefix}{path}:2:3: warning: expression took 250ms to type-check"
                    result = build_report(log, 100)
                    self.assertIn(f"  {path}:2:3", result)

    def test_test_report_merges_documents_and_excludes_skipped_cases(self):
        documents = [
            self.document("CoreTests", "fast()", "Passed", 0.05),
            self.document("UITests", "slow()", "Failed", 0.5),
            self.document("UITests", "skipped()", "Skipped", 10),
        ]

        report = test_report(documents, top=2, threshold=0.1)

        self.assertIn("2 tests, summed execution time 0.55s", report)
        self.assertLess(report.index("slow()"), report.index("fast()"))
        self.assertNotIn("skipped()", report)
        self.assertIn("UITests (1 tests)", report)
        self.assertIn("1 test(s) at/over the 0.1s threshold", report)

    def test_parameterized_work_is_ranked_by_total_not_average_duration(self):
        document = self.document("CoreTests", "allConfigurations(_:)", "Passed", 0.2)
        document["testNodes"][0]["children"][0]["children"] = [
            {"nodeType": "Arguments", "durationInSeconds": 0.1},
            {"nodeType": "Arguments", "durationInSeconds": 0.3},
        ]
        other = self.document("CoreTests", "single()", "Passed", 0.25)

        report = test_report([document, other], top=2, threshold=0.3)

        self.assertIn("2 tests, summed execution time 0.65s", report)
        self.assertLess(report.index("allConfigurations(_:)"), report.index("single()"))
        self.assertIn("1 test(s) at/over the 0.3s threshold", report)

    def document(self, bundle, name, result, duration):
        return {
            "testNodes": [
                {
                    "nodeType": "Unit test bundle",
                    "name": bundle,
                    "children": [
                        {
                            "nodeType": "Test Case",
                            "name": name,
                            "result": result,
                            "durationInSeconds": duration,
                        }
                    ],
                }
            ]
        }


if __name__ == "__main__":
    unittest.main()
