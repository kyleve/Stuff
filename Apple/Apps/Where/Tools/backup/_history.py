"""Detect conflicting immutable identities without discarding duplicate observations."""

from ._format import BackupError, device, one_case, timestamp, uuid


def _sample(row):
    kind, payload = one_case(row["source"])
    capture = row.get("recordingDeviceID")
    origin = (kind, device(capture) if capture is not None else None)
    if kind == "evidenceImplied":
        # Match LocationSample.hasSameOrigin. A display label on 'other' can
        # change without changing which evidence produced the observation.
        evidence_kind, _ = one_case(payload["kind"])
        origin += (uuid(payload["id"]), evidence_kind)
    return origin


def _correction(row):
    regions = row.get("replacementRegions")
    if regions is not None:
        if not isinstance(regions, list) or not all(
            isinstance(r, str) for r in regions
        ):
            raise BackupError("Invalid replacement regions on a correction.")
        # A reset (null) and an exclusion (the empty set) have different meanings.
        regions = frozenset(regions)
    return (
        uuid(row["sampleID"]),
        timestamp(row["updatedAt"]),
        device(row["changedByDeviceID"]),
        regions,
    )


def _removal(row):
    return (
        device(row["deviceID"]),
        timestamp(row["removedAt"]),
        device(row["removedByDeviceID"]),
    )


def _home(row):
    return (
        device(row["changedByDeviceID"]),
        timestamp(row["updatedAt"]),
        row.get("region"),
    )


def _stay(row):
    key = device(row["changedByDeviceID"]), timestamp(row["updatedAt"])
    value = row.get("value")
    if value is not None:
        value = (
            uuid(value["id"]),
            value["region"],
            value["arrival"],
            value["departure"],
        )
    return key + (uuid(row["stayID"]), value)


def check_history(manifest):
    for table, identity in (
        ("samples", _sample),
        ("recordingDeviceRemovals", _removal),
        ("sampleAttributionRevisions", _correction),
        ("plannedStayRecords", _stay),
        ("homeRegionRecords", _home),
    ):
        seen = {}
        for row in manifest[table]:
            key = uuid(row["id"])
            if table in ("sampleAttributionRevisions", "recordingDeviceRemovals"):
                identity(row)
            first = seen.setdefault(key, row)
            if first is not row and identity(first) != identity(row):
                raise BackupError(f"Conflicting {table} records share an identity.")
