// Only resize the 3D drawing buffer after sustained slow driving. A
// different threshold and longer window for recovery avoid bouncing
// between two sizes as the same stretch of road gets cheaper to draw.
export function drivingResolution() {
    const full = 2_600_000, reduced = 1_800_000;
    let pixels = full;
    let canRetry = true;
    let frames = 0, seconds = 0;

    function reset() {
        pixels = full;
        canRetry = true;
        frames = seconds = 0;
    }
    return {
        reset,
        get pixels() { return pixels; },
        update(dt: number, driving: boolean) {
            const previous = pixels;
            if (!driving || dt <= 0) {
                reset();
                return pixels !== previous;
            }
            // A display can run at 60 fps here but miss every other
            // refresh at full size. Try full detail once per drive.
            if (pixels === reduced && !canRetry) return false;
            // A shader compilation or loading a new block can take far
            // longer than an ordinary frame on the same hardware.
            seconds += Math.min(dt, 0.05);
            frames++;
            if (seconds < (pixels === full ? 1.5 : 6)) return false;
            const fps = frames / seconds;
            if (fps < 40) pixels = reduced;
            if (fps > 58 && pixels === reduced) {
                pixels = full;
                canRetry = false;
            }
            frames = seconds = 0;
            return pixels !== previous;
        },
    };
}
