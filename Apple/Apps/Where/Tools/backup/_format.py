"""Where's supported backup wire formats."""

import math
import re


CURRENT_VERSION = 12
COLLECTIONS = (
    "samples",
    "evidence",
    "manualDays",
    "dismissedIssues",
    "trackedRegions",
    "primaryRegions",
    "recordingDeviceProfiles",
    "recordingDeviceRemovals",
    "plannedStayRecords",
    "homeRegionRecords",
    "sampleAttributionRevisions",
    "assets",
)
HISTORY = "recordingDeviceMetadataChanges"
PROFILES = "recordingDeviceProfiles"
OBSOLETE = ("recordingDevices", "recordingDeviceCheckIns", "recordingPolicyChanges")
UUID = re.compile(r"[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}")
DEVICE_PREFIX = "store://devices/"


class BackupError(ValueError):
    """An actionable diagnostic that may be displayed without exposing user records."""


def version_of(manifest):
    version = manifest.get("formatVersion")
    if type(version) is not int or not 1 <= version <= CURRENT_VERSION:
        raise BackupError(
            f"Expected an integer formatVersion from 1 through {CURRENT_VERSION}."
        )
    return version


def uuid(value):
    if not isinstance(value, str) or not UUID.fullmatch(value):
        raise BackupError("Expected a UUID record identity.")
    return value.lower()


def device(value):
    if not isinstance(value, str) or not value.startswith(DEVICE_PREFIX):
        raise BackupError("Expected a store://devices/<uuid> installation ID.")
    return DEVICE_PREFIX + uuid(value[len(DEVICE_PREFIX) :])


def timestamp(value):
    if type(value) not in (int, float) or not math.isfinite(value):
        raise BackupError("Expected a finite timestamp.")
    return value


def one_case(value):
    if not isinstance(value, dict) or len(value) != 1:
        raise BackupError("Expected a single record kind.")
    return next(iter(value.items()))
