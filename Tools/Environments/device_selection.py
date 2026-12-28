"""Select one physical Apple mobile device from a devicectl inventory."""

from dataclasses import dataclass


@dataclass(frozen=True)
class Device:
    identifier: str
    name: str
    connection: str


def _text(value, *, default=None):
    if value is None or value == "":
        return default
    if not isinstance(value, str) or not value.strip() or "\0" in value:
        raise ValueError("Invalid devicectl device property.")
    return value.strip()


def select_device(inventory, requested=None):
    """Refuse incomplete inventories, even if one of the other devices matches."""
    try:
        rows = inventory["result"]["devices"]
        if not isinstance(rows, list):
            raise ValueError("devicectl's result has no devices array.")
        wanted = requested.strip().casefold() if requested else ""
        candidates = []
        seen = set()
        for row in rows:
            properties = row["properties"]
            hardware = properties["hardware"]
            platform = _text(hardware["platform"])
            reality = _text(hardware["reality"])
            if not platform or not reality:
                raise ValueError("Missing devicectl platform or device reality.")
            if (
                platform.casefold() not in ("ios", "ipados")
                or reality.casefold() != "physical"
            ):
                continue
            udid = _text(hardware.get("udid"))
            identifier = _text(row.get("identifier"), default=udid)
            if not identifier:
                raise ValueError(
                    "Physical device has neither an identifier nor a hardware UDID."
                )
            identifiers = {value.casefold() for value in (identifier, udid) if value}
            if identifiers & seen:
                raise ValueError(
                    "Repeated physical device identifier in devicectl inventory."
                )
            seen.update(identifiers)
            name = _text(properties.get("state", {}).get("name"))
            connection = _text(
                properties.get("connection", {}).get("state"), default="unknown"
            )
            if not wanted or any(
                wanted == value.casefold()
                for value in (name, udid, identifier)
                if value
            ):
                candidates.append(Device(identifier, name or "(unnamed)", connection))
    except (KeyError, TypeError, AttributeError) as error:
        raise ValueError(
            "Unexpected devicectl inventory. Check xcrun devicectl list devices."
        ) from error
    if not candidates:
        detail = f" matching {requested!r}" if requested else ""
        raise ValueError(
            f"No physical iOS device{detail}. Pair, unlock and trust an iPhone or iPad."
        )
    if len(candidates) > 1:
        listing = "\n".join(
            f"  - {d.name} ({d.identifier}) [{d.connection}]" for d in candidates
        )
        raise ValueError(
            f"Multiple physical iOS devices. Pass --device with one exact name or ID.\n{listing}"
        )
    return candidates[0]
