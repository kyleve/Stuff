"""Convert Where records and check the saved result against the untouched input."""

from copy import deepcopy
from dataclasses import dataclass, field

from ._devices import DeviceChanges, device_changes
from ._format import (
    BackupError,
    COLLECTIONS,
    CURRENT_VERSION,
    HISTORY,
    OBSOLETE,
    PROFILES,
    version_of,
)
from ._history import check_history
from ._legacy import normalize


def _same(left, right):
    # Wire types matter. Python considers a boolean equal to 0 or 1.
    if left is right:
        return True
    if type(left) is not type(right):
        return False
    if isinstance(left, dict):
        return left.keys() == right.keys() and all(
            _same(v, right[k]) for k, v in left.items()
        )
    if isinstance(left, list):
        return len(left) == len(right) and all(_same(a, b) for a, b in zip(left, right))
    return left == right


def _counts(manifest, *, require_all=True):
    counts = {}
    for table in COLLECTIONS:
        if not require_all and table not in manifest:
            continue
        rows = manifest.get(table)
        if not isinstance(rows, list):
            raise BackupError(f"Missing or invalid {table} array.")
        counts[table] = len(rows)
    return counts


@dataclass(frozen=True)
class Conversion:
    manifest: dict = field(repr=False)
    warnings: tuple
    _changes: DeviceChanges = field(repr=False)

    def verify(self, source, saved):
        """Allow only the planned new roles and profile changes on portable records."""
        if version_of(saved) != CURRENT_VERSION or any(
            k in saved for k in (*OBSOLETE, HISTORY)
        ):
            raise BackupError("The saved manifest does not have the current format.")
        counts = _counts(saved)
        for table, count in counts.items():
            original = source.get(table, [])
            if table == "primaryRegions" and table not in source:
                original = source.get("trackedRegions", [])
            expected = len(original)
            if table == PROFILES and self._changes.extra_profile is not None:
                expected += 1
            if count != expected:
                raise BackupError(
                    f"The number of {table} records changed during migration."
                )
        if not _same(saved[PROFILES], self._changes.profiles(source)):
            raise BackupError(
                "The saved device registrations or names changed during migration."
            )
        if source["formatVersion"] >= 9:
            self._check_portable_records(source, saved)
        if not _same(saved, self.manifest):
            raise BackupError("The saved manifest differs from the conversion.")
        return counts

    def _check_portable_records(self, source, saved):
        excluded = {*OBSOLETE, HISTORY, PROFILES, "formatVersion"}
        expected = {k: v for k, v in source.items() if k not in excluded}
        for (table, index, key), actor in self._changes.additions.items():
            if expected[table] is source[table]:
                expected[table] = source[table].copy()
            row = expected[table][index]
            if row.get(key) is not None:
                raise BackupError(f"A known {table} author cannot change.")
            expected[table][index] = {**row, key: actor}
        if not _same(expected, {k: v for k, v in saved.items() if k not in excluded}):
            raise BackupError(
                "Original backup values or record order changed during migration."
            )


def convert(source, *, regions, source_profile=None, device_models=None):
    """Upgrade an in-memory manifest without changing any caller-owned values."""
    if not isinstance(source, dict):
        raise BackupError("Expected a backup manifest.")
    version = version_of(source)
    # A mapping could otherwise be silently converted into a list of keys.
    _counts(source, require_all=False)
    if HISTORY in source and not isinstance(source[HISTORY], list):
        raise BackupError("Expected an array of device metadata changes.")
    if source_profile is not None and not isinstance(source_profile, dict):
        raise BackupError("Expected a source profile object.")
    if device_models is not None and not isinstance(device_models, dict):
        raise BackupError("Expected device models keyed by installation UUID.")
    try:
        manifest = deepcopy({k: v for k, v in source.items() if k not in OBSOLETE})
        warnings = normalize(manifest, version, regions)
        _counts(manifest)
        if version < 10 and HISTORY not in manifest:
            raise BackupError("Missing or invalid device metadata history.")
        changes = device_changes(manifest, source_profile, device_models or {})
        for (table, index, key), actor in changes.additions.items():
            manifest[table][index][key] = actor
        check_history(manifest)
        manifest[PROFILES] = changes.profiles(manifest)
        manifest.pop(HISTORY, None)
        manifest["formatVersion"] = CURRENT_VERSION
        return Conversion(manifest, warnings, changes)
    except BackupError:
        raise
    except (
        KeyError,
        TypeError,
        AttributeError,
        ValueError,
        OSError,
        OverflowError,
        RecursionError,
    ) as error:
        raise BackupError(
            "Missing or invalid backup record or device mapping."
        ) from error
