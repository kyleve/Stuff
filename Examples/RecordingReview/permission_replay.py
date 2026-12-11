"""Replay the standing demo’s three recording events with Python 3."""

import hashlib
from dataclasses import dataclass


@dataclass
class Recorder:
    generation: int = 0
    status: str = "off"

    def enable(self) -> int:
        self.generation += 1
        self.status = "waiting"
        return self.generation

    def disable(self) -> None:
        self.generation += 1
        self.status = "off"

    def permission_returned(self, generation: int, granted: bool) -> None:
        # Turning recording off invalidates even an outstanding successful request.
        if generation == self.generation and self.status == "waiting":
            self.status = "recording" if granted else "off"


def replay() -> str:
    recorder = Recorder()
    pending = recorder.enable()
    rows = ["Enable → " + recorder.status]
    recorder.disable()
    rows.append("Disable → " + recorder.status)
    recorder.permission_returned(pending, granted=True)
    assert recorder.status == "off", "A late grant restarted recording."
    rows.append("Late permission → " + recorder.status)

    current = recorder.enable()
    recorder.permission_returned(pending, granted=True)
    assert recorder.status == "waiting", "An earlier grant completed the new request."
    recorder.permission_returned(current, granted=True)
    assert recorder.status == "recording", "The current grant should start recording."
    return "\n".join(rows)


if __name__ == "__main__":
    transcript = replay()
    expected_sha256 = "009313eca95c1a62933872a6dc866adc9a6230ba69ccfb4ee072c2743b1b0385"
    assert hashlib.sha256(transcript.encode()).hexdigest() == expected_sha256
    print(transcript)
