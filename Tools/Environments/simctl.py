"""Read simctl's JSON and run simulator operations in the caller's foreground group."""

import json
import subprocess
import sys

from .simulator_registry import Device, checked_id


def _list(kind):
    raw = subprocess.run(
        ["xcrun", "simctl", "list", kind, "--json"], stdout=subprocess.PIPE, check=True
    ).stdout
    try:
        return json.loads(raw)[kind]
    except (ValueError, TypeError, KeyError) as error:
        raise ValueError(f"Could not read simctl {kind}.") from error


def _name(value):
    if not isinstance(value, str) or not value.strip() or "\0" in value:
        raise ValueError("Missing or invalid simctl name.")
    return value


def devices():
    # The full inventory carries availability. Comparing it to a second,
    # filtered snapshot can make a disappearing device look unclaimed.
    inventory = _list("devices")
    if not isinstance(inventory, dict):
        raise ValueError("Expected devices grouped by runtime.")
    seen = {}
    for runtime, rows in inventory.items():
        _name(runtime)
        if not isinstance(rows, list):
            raise ValueError("Expected a device list for each runtime.")
        for row in rows:
            if not isinstance(row, dict) or type(row.get("isAvailable")) is not bool:
                raise ValueError("Missing or invalid simulator availability.")
            udid = checked_id(row.get("udid"))
            if udid in seen:
                raise ValueError(f"Duplicate simctl UDID {udid}.")
            seen[udid] = Device(
                udid,
                _name(row.get("name")),
                runtime,
                row["isAvailable"],
                _name(row.get("state")),
            )
    return tuple(seen.values())


def _rows(kind):
    rows = _list(kind)
    if not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows):
        raise ValueError(f"Expected a list of simctl {kind}.")
    return rows


def device_type(owner):
    matches = [
        row.get("identifier")
        for row in _rows("devicetypes")
        if row.get("name") == owner.device
    ]
    if len(matches) != 1:
        raise ValueError(f"Expected one installed {owner.device!r} device type.")
    runtimes = [
        row for row in _rows("runtimes") if row.get("identifier") == owner.runtime
    ]
    if len(runtimes) != 1 or runtimes[0].get("isAvailable") is not True:
        raise ValueError(f"The iOS {owner.version} runtime is not installed or usable.")
    return _name(matches[0])


def create(owner, type_id, lock_fd):
    print(f"==> Creating {owner.name} for {owner.checkout}", file=sys.stderr)
    result = subprocess.run(
        ["xcrun", "simctl", "create", owner.name, type_id, owner.runtime],
        pass_fds=(lock_fd,),
        stdout=subprocess.PIPE,
        check=True,
    )
    return checked_id(result.stdout.decode().strip())


def delete(claim, lock_fd):
    print(f"==> Deleting {claim.owner.name} ({claim.udid})", file=sys.stderr)
    subprocess.run(
        ["xcrun", "simctl", "delete", claim.udid],
        pass_fds=(lock_fd,),
        stdout=sys.stderr,
        check=True,
    )


def boot(udid):
    print(f"==> Booting simulator {udid}", file=sys.stderr)
    subprocess.run(
        ["xcrun", "simctl", "bootstatus", udid, "-b"], check=True, stdout=sys.stderr
    )
