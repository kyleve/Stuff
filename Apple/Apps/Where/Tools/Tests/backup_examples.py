"""Small synthetic Where archives. Keep wire expectations independent of the converter."""

PHONE_ID = "65000000-0000-0000-0000-000000000001"
PHONE = "store://devices/" + PHONE_ID
TABLET = "store://devices/65000000-0000-0000-0000-000000000002"
FIRST = "70000000-0000-0000-0000-000000000001"
SECOND = "70000000-0000-0000-0000-000000000002"
PROFILE = {
    "id": PHONE,
    "systemName": "Original iPhone",
    "kind": {"phone": {}},
    "registeredAt": 0,
    "registrationGenerationID": {"rawValue": "00000000-0000-0000-0000-0000000000E0"},
}
MODELS = {PHONE_ID: "iPhone16,1"}


def manifest(version=12, **fields):
    source = {
        "formatVersion": version,
        "exportedAt": 0,
        "samples": [],
        "evidence": [],
        "manualDays": [],
        "assets": [],
    }
    if version >= 7:
        source.update(
            dismissedIssues=[],
            trackedRegions=[],
            primaryRegions=[],
            recordingDeviceProfiles=[],
            recordingDeviceRemovals=[],
            plannedStayRecords=[],
            homeRegionRecords=[],
            sampleAttributionRevisions=[],
        )
        if version < 10:
            source["recordingDeviceMetadataChanges"] = []
    return {**source, **fields}


def gps(**fields):
    return {
        "id": FIRST,
        "timestamp": 0,
        "horizontalAccuracy": 5,
        "coordinate": {"latitude": 40, "longitude": -100},
        "source": {"gpsVisit": {}},
        **fields,
    }


def actions():
    day = {"year": 2026, "month": 11, "day": 20}
    return manifest(
        10,
        samples=[
            gps(source={"manual": {}}),
            gps(
                id=SECOND,
                source={"evidenceImplied": {"id": FIRST, "kind": {"document": {}}}},
            ),
        ],
        evidence=[
            {
                "id": FIRST,
                "kind": {"document": {}},
                "capturedAt": 123.5,
                "contentType": {"plainText": {}},
            }
        ],
        manualDays=[{"day": day, "regions": ["ca-ON"], "isAuthoritative": False}],
        dismissedIssues=[
            {"id": "store://issues/missingDays?start=2026-11-20", "dismissedAt": 2}
        ],
        plannedStayRecords=[{"id": FIRST, "stayID": SECOND, "updatedAt": 3}],
        homeRegionRecords=[{"id": FIRST, "updatedAt": 4}],
        primaryRegions=[{"region": "ca-ON", "order": 0}],
        trackedRegions=["ca-ON"],
    )
