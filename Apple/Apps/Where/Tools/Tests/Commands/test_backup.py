"""Regressions for legacy Where records and device attribution."""

from copy import deepcopy
import unittest

from Apple.Apps.Where.Tools.backup import BackupError, convert
from Apple.Apps.Where.Tools.Tests.backup_examples import (
    FIRST,
    SECOND,
    PHONE,
    PHONE_ID,
    PROFILE,
    MODELS,
    TABLET,
    actions,
    gps,
    manifest,
)


REGIONS = {"us-CA", "us-NY", "canada", "ca-ON"}


def upgrade(source, profile=None, models=None):
    return convert(
        source, regions=REGIONS, source_profile=profile, device_models=models
    ).manifest


class LegacyTests(unittest.TestCase):
    def test_days_dismissals_dates_and_primary_selections(self):
        source = manifest(
            1,
            exportedAt="2023-11-14T22:13:20Z",
            samples=[gps(timestamp="2023-11-14T17:15:00.5-05:00")],
            manualDays=[{"date": "2024-02-28T19:00:00Z", "regions": ["california"]}],
            evidence=[{"id": FIRST, "region": "newYork"}],
            dismissedIssues=[
                {"key": "abruptChange:0:86400", "dismissedAt": "1970-01-02T00:00:00Z"}
            ],
            trackedRegions=["newYork", "california"],
            recordingDeviceCheckIns=[{}],
            recordingPolicyChanges=[{}],
            recordingDevices=[{}],
        )
        result = upgrade(source, PROFILE, MODELS)
        self.assertEqual(
            result,
            manifest(
                exportedAt=1700000000,
                samples=[
                    gps(timestamp=1700000100.5, motion=None, recordingDeviceID=PHONE)
                ],
                manualDays=[
                    {
                        "day": {"year": 2024, "month": 2, "day": 29},
                        "regions": ["us-CA"],
                        "isAuthoritative": False,
                        "changedByDeviceID": PHONE,
                    }
                ],
                evidence=[{"id": FIRST, "region": "us-NY", "addedByDeviceID": PHONE}],
                dismissedIssues=[
                    {
                        "id": "store://issues/abruptChange?earlier=1970-01-01&later=1970-01-02",
                        "dismissedAt": 86400,
                        "dismissedByDeviceID": PHONE,
                    }
                ],
                trackedRegions=["us-NY", "us-CA"],
                primaryRegions=[
                    {
                        "region": region,
                        "appearance": None,
                        "order": i,
                        "changedByDeviceID": PHONE,
                    }
                    for i, region in enumerate(("us-NY", "us-CA"))
                ],
                recordingDeviceProfiles=[
                    dict(PROFILE, hardwareModelIdentifier="iPhone16,1")
                ],
            ),
        )
        self.assertEqual(source["trackedRegions"], ["newYork", "california"])
        self.assertIn("date", source["manualDays"][0])

    def test_legacy_device_roles_and_reused_v7(self):
        for version in range(1, 9):
            with self.subTest(version=version):
                source = manifest(version, samples=[gps()])
                restored = upgrade(source, PROFILE)
                self.assertEqual(restored["samples"][0]["recordingDeviceID"], PHONE)
                self.assertEqual(upgrade(restored), restored)
        prototype = manifest(1, formatVersion=7, trackedRegions=["california"])
        self.assertEqual(upgrade(prototype, PROFILE)["trackedRegions"], ["us-CA"])
        for version in (2, 7, 8):
            primary = {"region": "ca-ON", "appearance": {"emoji": "🍁"}, "order": 0}
            release = manifest(version, primaryRegions=[primary])
            self.assertEqual(
                upgrade(release, PROFILE)["primaryRegions"],
                [dict(primary, changedByDeviceID=PHONE)],
            )

    def test_v3_profile_moves_to_generation_and_name(self):
        legacy = dict(PROFILE, kind="phone")
        legacy["registrationEpochID"] = legacy.pop("registrationGenerationID")
        rename = {
            "id": FIRST,
            "field": "nickname",
            "nickname": "Phone",
            "revision": 1,
            "deviceID": PHONE,
            "changedByDeviceID": PHONE,
        }
        source = manifest(
            3, recordingDeviceProfiles=[legacy], recordingDeviceMetadataChanges=[rename]
        )
        self.assertEqual(
            upgrade(source),
            manifest(recordingDeviceProfiles=[dict(PROFILE, nickname="Phone")]),
        )

    def test_singular_stay_identity_and_arrival_survive_overlapping_backups(self):
        day = {"year": 1504, "month": 2, "day": 29}
        stay = {
            "id": FIRST,
            "value": {"through": day, "region": "us-CA"},
            "updatedAt": "1504-02-29T01:00:00+02:00",
        }
        removed = {"id": SECOND, "updatedAt": 42}
        source = manifest(5, plannedStayRecords=[stay, removed])
        restored = upgrade(source, PROFILE)
        first, tombstone = restored["plannedStayRecords"]
        self.assertEqual(
            tombstone, dict(removed, stayID=first["stayID"], changedByDeviceID=PHONE)
        )
        self.assertEqual(first["stayID"], "9D6B2F5A-2C8E-4B91-9D43-E7F41A0916C0")
        self.assertEqual(first["value"]["id"], first["stayID"])
        window = {"earliest": day, "latest": day}
        earlier = dict(day, day=28)
        self.assertEqual(
            first["value"]["arrival"], {"earliest": earlier, "latest": earlier}
        )
        self.assertEqual(first["value"]["departure"], window)
        self.assertEqual(
            upgrade({**source, "exportedAt": 300}, PROFILE),
            {**restored, "exportedAt": 300},
        )
        stay["updatedAt"] = 1789343999.9999998
        day.update(year=2026, month=9, day=15)
        self.assertEqual(
            upgrade(source, PROFILE)["plannedStayRecords"][0]["value"]["arrival"][
                "earliest"
            ],
            dict(day, day=13),
        )
        day.update(year=1504, month=2, day=29)
        stay["updatedAt"] = 1234
        self.assertEqual(
            upgrade(source, PROFILE)["plannedStayRecords"][0]["value"]["arrival"],
            window,
        )
        day["year"] = 1500
        with self.assertRaises(BackupError):
            upgrade(source, PROFILE)

    def test_v6_itinerary_windows_home_history_and_motion_are_retained(self):
        first = {"year": 2026, "month": 2, "day": 10}
        window = {"earliest": first, "latest": dict(first, day=12)}
        stay = {
            "id": FIRST,
            "stayID": SECOND,
            "updatedAt": 0,
            "value": {
                "id": SECOND,
                "region": "us-NY",
                "arrival": window,
                "departure": window,
            },
        }
        home = [
            {"id": FIRST, "region": "us-CA", "updatedAt": 0},
            {"id": SECOND, "updatedAt": 1},
        ]
        sample = gps(motion={"speed": {"metersPerSecond": 12, "accuracy": 0}})
        source = manifest(
            6, samples=[sample], plannedStayRecords=[stay], homeRegionRecords=home
        )
        result = upgrade(source, PROFILE)
        self.assertEqual(result["samples"], [dict(sample, recordingDeviceID=PHONE)])
        self.assertEqual(
            result["plannedStayRecords"], [dict(stay, changedByDeviceID=PHONE)]
        )
        self.assertEqual(
            result["homeRegionRecords"],
            [dict(row, changedByDeviceID=PHONE) for row in home],
        )

    def test_version_and_required_collections_are_strict(self):
        for malformed in (
            manifest(1, trackedRegions={"us-NY": "lost"}),
            manifest(1, manualDays=[{"date": "2026-01-01", "regions": "other"}]),
        ):
            with self.assertRaises(BackupError):
                upgrade(malformed, PROFILE)
        for version in (True, 0, 13, 1.5, "7"):
            with self.subTest(version=version), self.assertRaises(BackupError):
                upgrade(manifest(formatVersion=version))
        for table in (
            "homeRegionRecords",
            "manualDays",
            "assets",
            "recordingDeviceMetadataChanges",
        ):
            source = manifest(9)
            del source[table]
            with self.subTest(table=table), self.assertRaises(BackupError):
                upgrade(source)


class DeviceTests(unittest.TestCase):
    def test_one_missing_recorder_can_use_a_known_observation_but_removals_also_count(
        self,
    ):
        first = gps(recordingDeviceID=PHONE)
        source = manifest(8, samples=[first, gps(id=SECOND)])
        self.assertEqual(upgrade(source)["samples"], [first, dict(first, id=SECOND)])
        source["recordingDeviceRemovals"] = [
            {
                "id": FIRST,
                "deviceID": TABLET,
                "removedAt": 0,
                "removedByDeviceID": PHONE,
            }
        ]
        with self.assertRaisesRegex(BackupError, "source-profile"):
            upgrade(source)
        restored = upgrade(source, {"id": TABLET})
        self.assertEqual(
            restored["samples"], [first, gps(id=SECOND, recordingDeviceID=TABLET)]
        )
        self.assertEqual(restored["recordingDeviceProfiles"], [])
        source["samples"] = [gps(), first]
        self.assertEqual(upgrade(source, {"id": TABLET})["samples"], [first, first])

    def test_rejects_incomplete_unknown_and_conflicting_profiles(self):
        for profile in (
            {"id": PHONE},
            dict(PROFILE, systemName=" "),
            dict(PROFILE, id="bogus"),
            dict(PROFILE, registeredAt=True),
        ):
            with self.subTest(profile=profile), self.assertRaises(BackupError):
                upgrade(manifest(8, samples=[gps()]), profile)
        source = manifest(8, recordingDeviceProfiles=[PROFILE])
        with self.assertRaisesRegex(BackupError, "conflicts"):
            upgrade(source, dict(PROFILE, registeredAt=1))
        self.assertEqual(upgrade(manifest(), PROFILE), manifest())

    def test_history_uses_revision_and_uuid_including_a_winning_clear(self):
        name = {
            "id": FIRST,
            "deviceID": PHONE,
            "changedByDeviceID": TABLET,
            "revision": 2,
            "payload": {"field": "nickname", "nickname": "Old"},
        }
        clear = dict(name, id=SECOND, payload={"field": "nickname"})
        fact = dict(
            name,
            id="80000000-0000-0000-0000-000000000000",
            payload={
                "field": "hardwareModelIdentifier",
                "hardwareModelIdentifier": "iPhone16,1",
            },
        )
        events = [
            clear,
            dict(name, id="90000000-0000-0000-0000-000000000000", revision=1),
            name,
            fact,
        ]
        source = manifest(9, recordingDeviceMetadataChanges=events)
        with self.assertRaisesRegex(BackupError, "history"):
            upgrade(source)
        expected = manifest(
            recordingDeviceProfiles=[
                dict(PROFILE, nickname=None, hardwareModelIdentifier="iPhone16,1")
            ]
        )
        for history in (events, events[::-1]):
            self.assertEqual(
                upgrade(dict(source, recordingDeviceMetadataChanges=history), PROFILE),
                expected,
            )
        for models in (
            {PHONE: "iPhone16,1"},
            {PHONE_ID: "\u200b \n"},
            {PHONE_ID: "Other"},
        ):
            with self.subTest(models=models), self.assertRaises(BackupError):
                upgrade(source, PROFILE, models)
        events.append(dict(clear, payload=name["payload"]))
        with self.assertRaisesRegex(BackupError, "nicknames"):
            upgrade(source, PROFILE)

    def test_required_fields_cannot_be_invented_even_with_an_original_profile(self):
        for source in (
            manifest(9, samples=[gps()]),
            manifest(
                9,
                sampleAttributionRevisions=[
                    {"id": FIRST, "sampleID": SECOND, "updatedAt": 5}
                ],
            ),
            manifest(samples=[gps(recordingDeviceID=PHONE, assertedByDeviceID=TABLET)]),
            manifest(samples=[gps(recordingDeviceID="wrong")]),
        ):
            with self.subTest(source=source), self.assertRaises(BackupError):
                upgrade(source, PROFILE)
        with self.assertRaisesRegex(BackupError, "source-profile"):
            upgrade(actions())
        for table, field in (
            ("samples", "assertedByDeviceID"),
            ("evidence", "addedByDeviceID"),
            ("manualDays", "changedByDeviceID"),
            ("dismissedIssues", "dismissedByDeviceID"),
            ("plannedStayRecords", "changedByDeviceID"),
            ("homeRegionRecords", "changedByDeviceID"),
            ("primaryRegions", "changedByDeviceID"),
        ):
            data = actions()
            current = upgrade(data, PROFILE)
            self.assertEqual(
                current[table], [dict(row, **{field: PHONE}) for row in data[table]]
            )
            current["formatVersion"] = 11
            del current[table][0][field]
            with self.subTest(table=table), self.assertRaises(BackupError):
                upgrade(current, PROFILE)

    def test_evidence_and_implied_points_share_an_author_even_when_mapping_says_otherwise(
        self,
    ):
        for table, index, key in (
            ("evidence", 0, "addedByDeviceID"),
            ("samples", 1, "assertedByDeviceID"),
        ):
            data = actions()
            data[table][index][key] = TABLET
            data["samples"][0]["recordingDeviceID"] = TABLET
            data["manualDays"][0]["changedByDeviceID"] = PHONE
            with self.assertRaises(BackupError):
                upgrade(data)
            result = upgrade(data, {"id": PHONE})
            self.assertEqual(result["evidence"][0]["addedByDeviceID"], TABLET)
            self.assertEqual(
                [row["assertedByDeviceID"] for row in result["samples"]],
                [TABLET, TABLET],
            )
            self.assertEqual(result["dismissedIssues"][0]["dismissedByDeviceID"], PHONE)
            result["samples"][1]["assertedByDeviceID"] = PHONE
            with self.assertRaises(BackupError):
                upgrade(result)

    def test_duplicate_identity_includes_immutable_origin_but_not_display_values(self):
        sample = gps(recordingDeviceID=PHONE)
        compatible = [sample, dict(sample, timestamp=10)]
        self.assertEqual(upgrade(manifest(samples=compatible))["samples"], compatible)
        for change in (
            {"recordingDeviceID": TABLET},
            {"source": {"gpsSignificantChange": {}}},
        ):
            with self.subTest(change=change), self.assertRaises(BackupError):
                upgrade(manifest(samples=[sample, {**sample, **change}]))
        point = actions()["samples"][1]
        for evidence in (
            {"id": SECOND, "kind": {"document": {}}},
            {"id": FIRST, "kind": {"photo": {}}},
        ):
            other = dict(point, source={"evidenceImplied": evidence})
            with self.subTest(evidence=evidence), self.assertRaises(BackupError):
                upgrade(manifest(10, samples=[point, other]), PROFILE)
        data = upgrade(actions(), PROFILE)
        data["manualDays"].append(dict(data["manualDays"][0], changedByDeviceID=TABLET))
        self.assertEqual(upgrade(data), data)
        removed = {
            "id": FIRST,
            "deviceID": TABLET,
            "removedByDeviceID": PHONE,
            "removedAt": 1,
        }
        known = manifest(recordingDeviceRemovals=[removed, removed.copy()])
        self.assertEqual(upgrade(known), known)
        for change in (
            {"deviceID": PHONE},
            {"removedByDeviceID": TABLET},
            {"removedAt": 2},
        ):
            with self.subTest(change=change), self.assertRaises(BackupError):
                upgrade(
                    manifest(recordingDeviceRemovals=[removed, {**removed, **change}])
                )
        for table in ("plannedStayRecords", "homeRegionRecords"):
            row = data[table][0]
            with self.subTest(table=table), self.assertRaises(BackupError):
                upgrade({**data, table: [row, dict(row, updatedAt=55)]})

    def test_correction_set_exclusion_and_reset_remain_distinct(self):
        revision = {
            "id": FIRST,
            "sampleID": SECOND,
            "updatedAt": 5,
            "changedByDeviceID": TABLET,
        }
        legacy = {k: v for k, v in revision.items() if k != "changedByDeviceID"}
        self.assertEqual(
            upgrade(manifest(8, sampleAttributionRevisions=[legacy, revision]))[
                "sampleAttributionRevisions"
            ],
            [revision, revision],
        )
        regions = dict(revision, replacementRegions=["us-CA", "ca-ON"])
        same = dict(revision, replacementRegions=["ca-ON", "us-CA", "ca-ON"])
        source = manifest(
            6,
            sampleAttributionRevisions=[
                revision,
                dict(regions, id=SECOND),
                dict(same, id=SECOND),
            ],
        )
        self.assertEqual(
            upgrade(source)["sampleAttributionRevisions"],
            source["sampleAttributionRevisions"],
        )
        for change in (
            {"replacementRegions": []},
            {"changedByDeviceID": PHONE},
            {"sampleID": FIRST},
            {"updatedAt": 6},
        ):
            with self.subTest(change=change), self.assertRaises(BackupError):
                upgrade(
                    manifest(
                        sampleAttributionRevisions=[revision, {**revision, **change}]
                    )
                )

    def test_original_actor_audit_and_profile_must_survive_even_when_counts_match(self):
        original = actions()
        original["manualDays"][0]["audit"] = {"recordedAt": 1}
        conversion = convert(
            original, regions=REGIONS, source_profile=PROFILE, device_models=MODELS
        )
        for table, key, wrong in (
            ("manualDays", "audit", {"recordedAt": True}),
            ("samples", "assertedByDeviceID", TABLET),
            ("recordingDeviceProfiles", "nickname", "new"),
        ):
            # A transformation defect agrees with its serialized output. Only
            # comparison with the original can distinguish it from a good copy.
            changed = deepcopy(conversion)
            changed.manifest[table][0][key] = wrong
            with self.subTest(table=table), self.assertRaises(BackupError):
                changed.verify(original, changed.manifest)

    def test_profile_count_and_name_come_from_the_original_registration_and_history(
        self,
    ):
        name = {
            "id": FIRST,
            "deviceID": PHONE,
            "changedByDeviceID": PHONE,
            "revision": 1,
            "payload": {"field": "nickname", "nickname": "Phone"},
        }
        source = manifest(
            9, recordingDeviceProfiles=[PROFILE], recordingDeviceMetadataChanges=[name]
        )
        for changes in (
            {"recordingDeviceProfiles": [], "recordingDeviceMetadataChanges": []},
            {"recordingDeviceProfiles": [dict(PROFILE, registeredAt=10)]},
            {"recordingDeviceMetadataChanges": []},
        ):
            changed = convert({**source, **changes}, regions=REGIONS)
            with self.subTest(changes=changes), self.assertRaises(BackupError):
                changed.verify(source, changed.manifest)
