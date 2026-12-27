"""Bring early field shapes up to the common device and action migration."""

from copy import deepcopy
from datetime import date, datetime, timedelta, timezone
import math
import re

from ._format import BackupError, HISTORY, PROFILES, timestamp


# Tombstones in overlapping exports must still clear the same original stay.
LEGACY_STAY = "9D6B2F5A-2C8E-4B91-9D43-E7F41A0916C0"
DATE_FIELDS = {
    "exportedAt",
    "timestamp",
    "capturedAt",
    "dismissedAt",
    "registeredAt",
    "changedAt",
    "removedAt",
    "recordedAt",
    "lastSeenAt",
    "auditRecordedAt",
    "auditLocationTimestamp",
    "updatedAt",
}
ISSUES = {
    "missingDays": ("start",),
    "borderDrift": ("day",),
    "abruptChange": ("earlier", "later"),
}


def _seconds(text):
    # Python 3.9 accepts only three or six fractional digits in fromisoformat.
    # Keep the original precision when turning a wire timestamp into seconds.
    match = re.fullmatch(
        r"(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(\.\d+)?(Z|[+-]\d{2}:?\d{2})?", text
    )
    if not match:
        raise BackupError("Invalid ISO timestamp in a legacy record.")
    whole, fraction, zone = match.groups()
    instant = datetime.strptime(whole + (zone or "Z"), "%Y-%m-%dT%H:%M:%S%z")
    return instant.timestamp() + float(fraction or 0)


def _normalize_dates(value):
    if isinstance(value, list):
        for item in value:
            _normalize_dates(item)
    elif isinstance(value, dict):
        for key, child in value.items():
            if key in DATE_FIELDS and isinstance(child, str):
                value[key] = _seconds(child)
            else:
                _normalize_dates(child)


def _day(value):
    if isinstance(value, str) and re.fullmatch(r"\d{4}-\d{2}-\d{2}", value):
        return date.fromisoformat(value)
    if isinstance(value, str):
        value = (
            float(value) if re.fullmatch(r"-?\d+(?:\.\d+)?", value) else _seconds(value)
        )
    # A day in the earliest archives was an instant at local midnight.
    return (
        datetime.fromtimestamp(math.floor(timestamp(value)), timezone.utc)
        + timedelta(hours=12)
    ).date()


def _wire_day(day):
    return {"year": day.year, "month": day.month, "day": day.day}


def _issue_url(key):
    kind, *days = key.split(":")
    fields = ISSUES.get(kind)
    if not fields or len(days) != len(fields):
        raise BackupError("Invalid legacy dismissal key.")
    query = "&".join(
        f"{name}={_day(value).isoformat()}" for name, value in zip(fields, days)
    )
    return f"store://issues/{kind}?{query}"


def _stay(record):
    # The itinerary prototype used v6 and already stored independent stays.
    if "stayID" in record:
        return
    record["stayID"] = LEGACY_STAY
    value = record.get("value")
    if value is None:
        return
    through = value["through"]
    departure = date(through["year"], through["month"], through["day"])
    # A revision has one UTC day across exports, even if the export date changes.
    # Rounding a sub-microsecond instant up to midnight would change this day.
    updated = datetime.fromtimestamp(
        math.floor(timestamp(record["updatedAt"])), timezone.utc
    )
    arrival = _wire_day(min(updated.date(), departure))
    record["value"] = {
        "id": LEGACY_STAY,
        "region": value["region"],
        "arrival": {"earliest": arrival, "latest": arrival.copy()},
        "departure": {"earliest": through, "latest": through.copy()},
    }


def registrations(source):
    """Read the two device collections without altering the source archive."""
    profiles = source.get(PROFILES, [])
    events = source.get(HISTORY, [])
    version = source["formatVersion"]
    if version < 7 or (version == 7 and "homeRegionRecords" not in source):
        profiles, events = deepcopy(profiles), deepcopy(events)
        _normalize_dates(profiles)
        _normalize_dates(events)
    if version < 4:
        for profile in profiles:
            if isinstance(profile["kind"], str):
                profile["kind"] = {profile["kind"]: {}}
            if "registrationEpochID" in profile:
                profile["registrationGenerationID"] = profile.pop("registrationEpochID")
        for event in events:
            if "payload" not in event:
                event["payload"] = {
                    k: event.pop(k)
                    for k in ("field", "nickname", "hardwareModelIdentifier")
                    if k in event
                }
    return profiles, events


def normalize(manifest, version, regions):
    """Only the early v7 prototype lacks the forecast Home register."""
    if version > 7 or (version == 7 and "homeRegionRecords" in manifest):
        return ()

    warnings = set()

    def region(value):
        mapped = {"california": "us-CA", "newYork": "us-NY"}.get(value, value)
        if mapped not in regions and mapped not in (None, "other"):
            warnings.add(
                "The legacy manifest includes unknown regions. Where may reject it."
            )
        return mapped

    for name in (
        "dismissedIssues",
        "trackedRegions",
        PROFILES,
        HISTORY,
        "recordingDeviceRemovals",
        "plannedStayRecords",
        "homeRegionRecords",
        "sampleAttributionRevisions",
    ):
        manifest.setdefault(name, [])
    for item in manifest["evidence"]:
        if "region" in item:
            item["region"] = region(item["region"])
    for day in manifest["manualDays"]:
        if "day" not in day:
            day["day"] = _wire_day(_day(day.pop("date")))
        if not isinstance(day.get("regions", []), list):
            raise BackupError("Expected an array of regions for a manual day.")
        day["regions"] = [region(key) for key in day.get("regions", [])]
        day.setdefault("isAuthoritative", False)
    for dismissal in manifest["dismissedIssues"]:
        if "id" not in dismissal:
            dismissal["id"] = _issue_url(dismissal.pop("key"))
    manifest[PROFILES], manifest[HISTORY] = registrations(manifest)
    _normalize_dates(manifest)
    manifest["trackedRegions"] = [region(key) for key in manifest["trackedRegions"]]
    if "primaryRegions" not in manifest:
        manifest["primaryRegions"] = [
            {"region": key, "appearance": None, "order": order}
            for order, key in enumerate(manifest["trackedRegions"])
        ]
    for sample in manifest["samples"]:
        sample.setdefault("recordingDeviceID", None)
        sample.setdefault("motion", None)
    if version < 7:
        for record in manifest["plannedStayRecords"]:
            _stay(record)
    return tuple(warnings)
