"""Decode bounded, contiguous TLC state differences for a human-readable recording."""

from __future__ import annotations

import re

IDENT = r"[A-Za-z_][A-Za-z0-9_]*"
STATE = re.compile(r"^State (\d+): (.+)$")
ASSIGNMENT = re.compile(r"^(?:/\\ )?(" + IDENT + r") = (.*)$")
LOCATION = re.compile(
    r"<(.*?) line (\d+), col \d+ to line \d+, col \d+ of module (" + IDENT + r")>"
)
LIMIT = 128


def _source_action(line, name, module, source, generated, raw):
    if module != name or not (1 <= line <= len(generated)):
        return None, None
    if raw:
        return None, line
    # TLC points inside the translation. Only a unique authored PlusCal label
    # with the exact enclosing generated operator name can supply an authored line.
    definition = re.compile(r"^(" + IDENT + r")(?:\([^)]*\))?\s*==")
    for text in reversed(generated[:line]):
        match = definition.match(text)
        if match:
            label = match[1]
            places = [
                idx
                for idx, s in enumerate(source, 1)
                if re.match(r"^\s*" + re.escape(label) + r":[+\-]?\s*(?:\\\*.*)?$", s)
            ]
            if len(places) == 1:
                return label, places[0]
            # The translator inlines a single control label into its process.
            # Map only a unique named process with exactly one authored label.
            declarations = [
                (i, m[1])
                for i, text in enumerate(source)
                if (
                    m := re.match(
                        r"^\s*(?:fair\s+)?process\s*\(\s*(" + IDENT + r")\b", text
                    )
                )
            ]
            processes = [
                i for i, (_, process) in enumerate(declarations) if process == label
            ]
            if len(processes) == 1:
                pos = processes[0]
                begin = declarations[pos][0]
                end = (
                    declarations[pos + 1][0]
                    if pos + 1 < len(declarations)
                    else len(source)
                )
                labels = [
                    (i + 1, m[1])
                    for i in range(begin, end)
                    if (
                        m := re.match(
                            r"^\s*(" + IDENT + r"):[+\-]?\s*(?:\\\*.*)?$", source[i]
                        )
                    )
                ]
                if len(labels) == 1:
                    return labels[0][1], labels[0][0]
            break
    return None, None


def states(log, name, source, generated, raw):
    lines = log.splitlines()
    result = []
    values = {}
    index = 0
    while index < len(lines):
        text = lines[index]
        index += 1
        loop = re.fullmatch(r"Back to state (\d+)(?::.*)?\.?", text, re.I)
        if loop and result:
            target = int(loop[1])
            if 1 <= target <= len(result):
                result[-1]["loopTo"] = target
            else:
                return result, "The loop refers to a missing state."
            break
        match = STATE.fullmatch(text)
        if not match:
            continue
        number = int(match[1])
        if number != len(result) + 1 or number > LIMIT:
            return result, "Playback stops at the last contiguous recorded state."
        desc = match[2]
        location = LOCATION.fullmatch(desc)
        stutter = desc.strip(" <>").lower() == "stuttering"
        if number == 1 and desc != "<Initial predicate>":
            return [], "The initial state is unavailable."
        action = (
            "Initial state"
            if number == 1
            else "Stuttering"
            if stutter
            else "Recorded step"
        )
        generated_line = source_line = actor = None
        if location:
            generated_line = int(location[2]) if location[3] == name else None
            label, source_line = _source_action(
                int(location[2]), name, location[3], source, generated, raw
            )
            action = label or location[1][:180]
            if (
                label
                and sum(
                    bool(
                        re.match(
                            r"^\s*(?:fair\s+)?process\s*\(\s*"
                            + re.escape(location[1])
                            + r"\s*=",
                            text,
                        )
                    )
                    for text in source
                )
                == 1
            ):
                actor = location[1]
        updates = {}
        while index < len(lines) and lines[index].strip():
            entry = ASSIGNMENT.match(lines[index])
            if entry:
                key, value = entry.groups()
                if key in updates:
                    return result, "A state variable appeared twice."
                updates[key] = value
            elif lines[index][0].isspace() and updates:
                updates[key] += "\n" + lines[index].strip()
            elif STATE.fullmatch(lines[index]) or lines[index].startswith(
                "Back to state "
            ):
                break
            else:
                return result, "A state contains an unreadable value."
            if len(updates) > 64 or len(updates[key]) > 4096:
                return result, "A state exceeds the playback size limit."
            index += 1
        if any(not value.strip() for value in updates.values()):
            return result, "A state is missing a variable value."
        if (not updates and not stutter) or (values and updates.keys() - values.keys()):
            return result, "A state difference could not be decoded."
        changed = sorted(k for k, v in updates.items() if values.get(k) != v)
        values.update(updates)
        result.append(
            dict(
                number=number,
                action=action,
                actor=actor,
                values=values.copy(),
                changed=changed,
                sourceLine=source_line,
                generatedLine=generated_line,
                loopTo=None,
                stuttering=stutter,
            )
        )
    return result, None
