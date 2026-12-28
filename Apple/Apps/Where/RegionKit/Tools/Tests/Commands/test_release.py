"""Verify release evidence separately from the reviewed bundle comparison."""

import gzip
import json

from Apple.Apps.Where.RegionKit.Tools import bundle
from Apple.Apps.Where.RegionKit.Tools import release_format as fmt
from Apple.Apps.Where.RegionKit.Tools.Tests.Support import fixtures


class ReleaseTests(fixtures.BundleInputs):
    def setUp(self):
        super().setUp()
        self.lock = self.release / fmt.LOCK
        self.report = self.release / fmt.REPORT

    def rejected(self, reason):
        with self.assertRaisesRegex(ValueError, reason):
            bundle.build(self.root, self.release, self.root / "output")

    def test_rejects_unpinned_source_bytes(self):
        (self.tools / "source/europe/fr.tracking.twkb").write_bytes(b"changed")
        self.rejected("European tracking")
        self.report.write_text("{}")
        self.rejected("Hash mismatch")

    def test_source_identity_settings_and_publisher_requests_are_checked(self):
        original = self.lock.read_bytes()
        for reason, mutate in (
            ("version", lambda lock: lock.update(version=3)),
            ("license", lambda lock: lock["sources"]["statcanDigital"].pop("license")),
            ("GEOS", lambda lock: lock["toolchain"].pop("GEOS")),
            (
                "projection pins",
                lambda lock: lock["toolchain"].update(projectionNetworkEnabled=0),
            ),
            (
                "projections",
                lambda lock: lock["conversion"]["canadianRequest"].update(
                    serverReprojects=1
                ),
            ),
            (
                "simplification",
                lambda lock: lock["conversion"]["tracking"].update(
                    maximumDisplacementMetres=26
                ),
            ),
            ("checksum or size", lambda lock: lock["inputs"][0].update(bytes=True)),
            ("input pins", lambda lock: lock["inputs"].pop()),
            (
                "publisher URL",
                lambda lock: lock["inputs"][0].update(
                    url="https://example.org/elsewhere"
                ),
            ),
        ):
            with self.subTest(reason=reason):
                lock = json.loads(original)
                mutate(lock)
                fixtures.write_json(self.lock, lock)
                self.rejected(reason)

        lock = json.loads(original)
        pin = next(pin for pin in lock["inputs"] if pin["key"] == "statcanDigital-35")
        pin["url"] += "&outSR=4326"
        fixtures.write_json(self.lock, lock)
        self.rejected("publisher URL for statcanDigital-35")

    def test_certificate_binds_the_exact_source_members_and_emitted_tracking_bytes(
        self,
    ):
        original = self.report.read_bytes()
        for reason, mutate in (
            ("US source inventory", lambda rows, cert: rows["tracking"].pop(0)),
            (
                "Canadian source member",
                lambda rows, cert: rows["display"][-1].update(catalogID="ca-XX"),
            ),
            ("displacement cap", lambda rows, cert: cert.update(capMetres=50)),
            (
                "source hashes for ca-ON",
                lambda rows, cert: cert["members"]["ca-ON"]["sourceSHA256"].pop(
                    "statcanDigital-35-topology"
                ),
            ),
            (
                "source hashes for us-NY",
                lambda rows, cert: cert["members"]["us-NY"].update(sourceSHA256={}),
            ),
            ("certificate membership", lambda rows, cert: cert["members"].pop("ca-ON")),
            (
                "accuracy certificate",
                lambda rows, cert: cert["members"]["ca-ON"].update(
                    upperBoundMetres=25.001
                ),
            ),
            (
                "maximum tracking",
                lambda rows, cert: cert.update(maximumUpperBoundMetres=1),
            ),
            (
                "Uncertified tracking",
                lambda rows, cert: cert["members"]["us-CA"].update(sha256="0" * 64),
            ),
        ):
            with self.subTest(reason=reason):
                report = json.loads(original)
                mutate(report["sourceMembership"], report["trackingAccuracy"])
                fixtures.write_json(self.report, report)
                fixtures.pin(self.release, fmt.read_json(self.lock))
                self.rejected(reason)

    def test_subdivisions_must_have_matching_products_and_members(self):
        path = self.release / fmt.NORMALIZED["display"]
        original = gzip.decompress(path.read_bytes())
        for reason, mutate in (
            (
                "Wrong display product",
                lambda rows: rows[0]["properties"].update(source="censusTIGER"),
            ),
            ("Duplicate display", lambda rows: rows.append(rows[0])),
            ("Missing display", lambda rows: rows.pop()),
            (
                "Unexpected display",
                lambda rows: rows[0]["properties"].update(id="canada", kind="country"),
            ),
            (
                "logging eligibility",
                lambda rows: rows[0]["properties"].update(isLoggable=1),
            ),
        ):
            with self.subTest(reason=reason):
                data = json.loads(original)
                mutate(data["features"])
                path.write_bytes(gzip.compress(json.dumps(data).encode()))
                fixtures.pin(self.release, fmt.read_json(self.lock))
                self.rejected(reason)

    def test_a_new_canadian_vintage_needs_independent_cartographic_topology_pins(self):
        lock = fmt.read_json(self.lock)
        old = str(lock["caYear"])
        lock["caYear"] = 2031
        for product in ("statcanCartographic", "statcanDigital"):
            lock["sources"][product]["referenceDate"] = "2031-01-01"
        for pin in list(lock["inputs"]):
            if pin["key"].startswith("statcan"):
                pin["url"] = pin["url"].replace(f"/{old}/", "/2031/")
                if pin["key"].endswith("-topology") and pin["key"].startswith(
                    "statcanDigital"
                ):
                    lock["inputs"].append(
                        dict(
                            pin,
                            key=pin["key"].replace("Digital", "Cartographic"),
                            url=pin["url"].replace("Digital", "Cartographic"),
                        )
                    )
        report = fmt.read_json(self.report)
        for members in report["sourceMembership"].values():
            for row in members:
                if row["countryID"] == "canada":
                    row["DGUID"] = "2031A0002" + row["PRUID"]
        fixtures.write_json(self.report, report)
        fixtures.pin(self.release, lock)
        bundle.build(self.root, self.release, self.release / "resources")
        lock["inputs"].pop()
        fixtures.write_json(self.lock, lock)
        self.rejected("input pins")
