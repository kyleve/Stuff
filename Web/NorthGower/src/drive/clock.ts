// Signals keep cycling between parked frames. Physics only integrates consecutive
// driving frames, so waking the renderer never applies a long gap to the car.
export function driveClock(start: number) {
    let pausedAt: number | undefined;
    let previous: number | undefined;
    const seconds = (now: number) => Math.max(0, ((pausedAt ?? now) - start) / 1000);
    return {
        seconds,
        pause(now: number) {
            pausedAt ??= now;
        },
        resume(now: number) {
            if (pausedAt !== undefined) start += now - pausedAt;
            pausedAt = undefined;
            previous = undefined;
        },
        rest() {
            previous = undefined;
        },
        frame(now: number) {
            const time = pausedAt ?? now;
            const dt = previous === undefined ? 0 : Math.max(0, Math.min(0.15, (time - previous) / 1000));
            previous = time;
            return { dt, seconds: seconds(now) };
        },
    };
}
