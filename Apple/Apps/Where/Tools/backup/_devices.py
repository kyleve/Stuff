"""Resolve missing device roles from the original records before filling any of them."""

from collections import defaultdict
from copy import deepcopy
from dataclasses import dataclass
from typing import Optional

from ._legacy import registrations
from ._format import (
    BackupError,
    DEVICE_PREFIX,
    HISTORY,
    PROFILES,
    device,
    one_case,
    timestamp,
    uuid,
)


IDENTITY_FIELDS = {
    "id",
    "kind",
    "systemName",
    "registeredAt",
    "registrationGenerationID",
}


def _identity(profile):
    kind, payload = one_case(profile["kind"])
    if (
        kind not in ("phone", "tablet", "computer", "watch", "other")
        or not isinstance(payload, dict)
        or not isinstance(profile["systemName"], str)
    ):
        raise BackupError("Invalid recording device profile.")
    return (
        profile["systemName"],
        profile["kind"],
        timestamp(profile["registeredAt"]),
        uuid(profile["registrationGenerationID"]["rawValue"]),
    )


def _agree(values, key, value, description):
    if key in values and values[key] != value:
        raise BackupError(f"Conflicting {description} for the same identity.")
    values[key] = value


def _selection(profile, profiles, known):
    if profile is None:
        return next(iter(known)) if len(known) == 1 else None
    selected = device(profile["id"])
    if set(profile) == {"id"}:
        if selected not in known:
            raise BackupError(
                "Selected installation is absent. Supply its full original profile."
            )
    else:
        if set(profile) != IDENTITY_FIELDS:
            raise BackupError(
                "Supply the five immutable fields of the original phone profile."
            )
        identity = _identity(profile)
        if selected not in profiles and not profile["systemName"].strip():
            raise BackupError("A new source profile requires a nonempty system name.")
        if selected in profiles and profiles[selected] != identity:
            raise BackupError(
                "Supplied profile conflicts with the original registration."
            )
    return selected


@dataclass(frozen=True)
class _Role:
    field: str
    required_since: int
    group: tuple
    fallback: str = None


def _sample_roles(sample):
    key = uuid(sample["id"])
    kind, payload = one_case(sample["source"])
    capture = sample.get("recordingDeviceID")
    if kind in ("gpsVisit", "gpsSignificantChange"):
        if sample.get("assertedByDeviceID") is not None:
            raise BackupError("A GPS observation cannot also be a manual assertion.")
        yield _Role("recordingDeviceID", 9, ("capture", key))
        return
    # An old capture tag on a manual point is a separate fact. Only a manual
    # assertion can use it as a fallback for its missing author.
    if capture is not None:
        yield _Role("recordingDeviceID", 9, ("capture", key))
    if kind == "manual":
        yield _Role("assertedByDeviceID", 11, ("assertion", key), capture)
    elif kind == "evidenceImplied":
        yield _Role("assertedByDeviceID", 11, ("evidence", uuid(payload["id"])))
    else:
        raise BackupError("Unknown location sample source.")


def _roles(manifest):
    for i, sample in enumerate(manifest["samples"]):
        for role in _sample_roles(sample):
            yield "samples", i, role
    for table, field, since in (
        ("sampleAttributionRevisions", "changedByDeviceID", 9),
        ("evidence", "addedByDeviceID", 11),
        ("plannedStayRecords", "changedByDeviceID", 11),
        ("homeRegionRecords", "changedByDeviceID", 11),
    ):
        for i, row in enumerate(manifest[table]):
            yield table, i, _Role(field, since, (table, uuid(row["id"])))
    # Mutable snapshots can record separate edits to the same day or region.
    for table, field in (
        ("manualDays", "changedByDeviceID"),
        ("dismissedIssues", "dismissedByDeviceID"),
        ("primaryRegions", "changedByDeviceID"),
    ):
        for i in range(len(manifest[table])):
            yield table, i, _Role(field, 11, (table, i))


def _model(value):
    if not isinstance(value, str) or not value.replace("\u200b", "").strip():
        raise BackupError("Expected a nonblank hardware model identifier.")
    return value


def _profile_with_history(profile, history, supplied):
    models = set()
    if supplied is not None:
        models.add(supplied)
    if profile.get("hardwareModelIdentifier") is not None:
        models.add(_model(profile["hardwareModelIdentifier"]))
    if profile.get("nickname") is not None and not isinstance(profile["nickname"], str):
        raise BackupError("Invalid stored nickname.")
    names = {}
    for change in history:
        payload = change["payload"]
        if payload["field"] == "nickname":
            revision = change["revision"]
            name = payload.get("nickname")
            if (
                type(revision) is not int
                or not 0 <= revision < 2**63
                or (name is not None and not isinstance(name, str))
            ):
                raise BackupError("Invalid nickname revision.")
            _agree(names, (revision, uuid(change["id"])), name, "nicknames")
        elif payload["field"] == "hardwareModelIdentifier":
            models.add(_model(payload["hardwareModelIdentifier"]))
        else:
            raise BackupError("Unknown device history field.")
    if len(models) > 1:
        raise BackupError("Conflicting hardware identifiers for one installation.")
    result = deepcopy(profile)
    if models:
        result["hardwareModelIdentifier"] = models.pop()
    if names:
        # The latest revision wins, with its event UUID as the tie-breaker.
        # A winning null explicitly clears the nickname.
        result["nickname"] = names[max(names)]
    return result


@dataclass(frozen=True)
class DeviceChanges:
    additions: dict
    extra_profile: Optional[dict]
    models: dict

    def profiles(self, source):
        # Derive the allowed name and model edits from the original events.
        # Preserve the order, identity and other fields of each registration.
        profiles, changes = registrations(source)
        if self.extra_profile is not None:
            profiles = [*profiles, self.extra_profile]
        events = defaultdict(list)
        for event in changes:
            events[device(event["deviceID"])].append(event)
        result = []
        for profile in profiles:
            key = device(profile["id"])
            result.append(
                _profile_with_history(
                    profile, events.get(key, ()), self.models.get(key)
                )
            )
        if events.keys() - {device(row["id"]) for row in profiles}:
            raise BackupError(
                "Device history requires the original profile. Pass --source-profile FILE."
            )
        return result


def device_changes(manifest, source_profile, device_models):
    models = {}
    for key, value in device_models.items():
        _agree(models, DEVICE_PREFIX + uuid(key), _model(value), "hardware identifiers")
    identities = {}
    for profile in manifest[PROFILES]:
        _agree(
            identities, device(profile["id"]), _identity(profile), "immutable profiles"
        )
    known = set(identities)
    targets = set()
    for event in manifest.get(HISTORY, []):
        target = device(event["deviceID"])
        known.update((target, device(event["changedByDeviceID"])))
        targets.add(target)
    for removal in manifest["recordingDeviceRemovals"]:
        known.update(
            (device(removal["deviceID"]), device(removal["removedByDeviceID"]))
        )

    originals, missing = {}, []
    for table, index, role in _roles(manifest):
        raw = manifest[table][index].get(role.field)
        if raw is not None:
            actor = device(raw)
            _agree(originals, role.group, actor, "authors or origins")
            known.add(actor)
        elif manifest["formatVersion"] >= role.required_since:
            raise BackupError(
                f"Missing required {table}.{role.field} in the original backup."
            )
        else:
            missing.append((table, index, role))

    selected = _selection(source_profile, identities, known)
    additions = {}
    for table, index, role in missing:
        actor = originals.get(role.group)
        if actor is None and role.fallback is not None:
            actor = device(role.fallback)
        if actor is None:
            actor = selected
        if actor is None:
            raise BackupError(
                "Cannot identify the original installation. Pass --source-profile FILE."
            )
        additions[table, index, role.field] = actor

    extra_profile = None
    if (
        source_profile
        and set(source_profile) == IDENTITY_FIELDS
        and selected not in identities
        and (selected in additions.values() or selected in targets)
    ):
        extra_profile = deepcopy(source_profile)
    return DeviceChanges(additions, extra_profile, models)
