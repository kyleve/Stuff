// These milestones describe completed work, not elapsed time. Even a cached
// map needs its terrain, reflections and first camera frame before driving.
const stages = {
    files: [5, 'Loading scenery'],
    terrain: [60, 'Shaping the terrain'],
    village: [68, 'Building the village'],
    lighting: [76, 'Lighting the streets'],
    view: [90, 'Rendering Michelangelo Court'],
} as const;

export function loadingScreen(signal: AbortSignal) {
    const screen = document.querySelector<HTMLElement>('#loading')!;
    const meter = screen.querySelector('progress')!;
    const percent = screen.querySelector<HTMLElement>('#percent')!;
    const status = screen.querySelector('#status')!;
    const retry = screen.querySelector<HTMLButtonElement>('#retry')!;
    retry.addEventListener('click', () => location.reload());

    function show(value: number) {
        meter.value = value;
        percent.textContent = value + '%';
    }

    let total = 0;
    let ready = 0;
    // All startup requests are registered together. Count a file only after
    // its decoder succeeds, even when the responses arrive out of order.
    async function track<T>(request: Promise<T>) {
        total++;
        const result = await request;
        if (!signal.aborted) {
            const span = stages.terrain[0] - stages.files[0];
            ready++;
            show(stages.files[0] + Math.floor(span * ready / total));
        }
        return result;
    }

    async function stage(name: keyof typeof stages) {
        signal.throwIfAborted();
        const [value, label] = stages[name];
        show(value);
        status.textContent = label;
        // A frame callback runs before paint. Resume the heavy work in a
        // separate task so the new milestone makes it onto the screen.
        if (!document.hidden) {
            await new Promise<void>(resolve => requestAnimationFrame(() => window.setTimeout(resolve, 0)));
        }
        signal.throwIfAborted();
    }

    return {
        stage, track,
        finish() {
            show(100);
            screen.hidden = true;
        },
        fail(reason: string) {
            meter.hidden = percent.hidden = true;
            status.textContent = reason;
            retry.hidden = false;
            screen.hidden = false;
        },
    };
}
