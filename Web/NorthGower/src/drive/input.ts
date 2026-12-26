import type { Controls } from './car.ts';
import type { drivingView } from './view.ts';

type Button = keyof Controls | 'backwards';
const bindings: Record<string, Button> = {
    KeyW: 'throttle', ArrowUp: 'throttle',
    KeyS: 'brake', ArrowDown: 'brake',
    KeyA: 'left', ArrowLeft: 'left',
    KeyD: 'right', ArrowRight: 'right',
    Space: 'handbrake', KeyB: 'backwards',
};

export function driverInput(
    canvas: HTMLCanvasElement,
    view: ReturnType<typeof drivingView>,
    menu: HTMLDialogElement,
    shortcuts: Record<string, () => void>,
    wake: () => void,
    signal: AbortSignal,
) {
    const keys = new Set<string>();
    const presses = new Map<number, Button>();
    let drag: PointerEvent | undefined;
    function release() {
        keys.clear();
        presses.clear();
        drag = undefined;
        view.drag(false);
        for (const button of document.querySelectorAll('.held')) button.classList.remove('held');
        wake();
    }
    window.addEventListener('keydown', event => {
        const key = event.code;
        if (event.altKey || event.metaKey || event.ctrlKey) return;
        // M and P are also the first letters of destinations in the native picker.
        if (menu.open && (event.target instanceof HTMLSelectElement || (key !== 'KeyM' && key !== 'KeyP' && key !== 'KeyT' && key !== 'KeyG'))) return;
        if (key === 'Space' && event.target instanceof HTMLButtonElement) return;
        if (!bindings[key] && !shortcuts[key]) return;
        event.preventDefault();
        if (event.repeat) return;
        if (shortcuts[key]) shortcuts[key]();
        else keys.add(key);
        wake();
    }, { signal });
    window.addEventListener('keyup', event => {
        if (keys.delete(event.code)) wake();
    }, { signal });

    // Keep each finger separate. Releasing the steering must not release the accelerator.
    const pedals: Button[] = ['left', 'right', 'backwards', 'brake', 'throttle', 'handbrake'];
    for (const pedal of pedals) {
        const button = document.querySelector<HTMLButtonElement>('#' + pedal)!;
        // Cancel the browser's double-tap gesture separately from pointerdown.
        // Pointer capture still tracks each finger, even during rapid taps.
        button.addEventListener('touchstart', event => event.preventDefault(), { passive: false, signal });
        button.addEventListener('pointerdown', event => {
            if (event.button !== 0 || menu.open) return;
            event.preventDefault();
            button.setPointerCapture(event.pointerId);
            presses.set(event.pointerId, pedal);
            button.classList.add('held');
            wake();
        });
        button.addEventListener('lostpointercapture', event => {
            presses.delete(event.pointerId);
            if (![...presses.values()].includes(pedal)) button.classList.remove('held');
            wake();
        });
    }
    canvas.addEventListener('pointerdown', event => {
        if (event.button !== 0 || drag) return;
        canvas.setPointerCapture(event.pointerId);
        drag = event;
        view.drag(true);
    });
    canvas.addEventListener('pointermove', event => {
        if (drag?.pointerId !== event.pointerId) return;
        view.rotate(event.clientX - drag.clientX, event.clientY - drag.clientY);
        drag = event;
        wake();
    });
    canvas.addEventListener('lostpointercapture', event => {
        if (drag?.pointerId !== event.pointerId) return;
        drag = undefined;
        view.drag(false);
    });
    canvas.addEventListener('wheel', event => {
        event.preventDefault();
        view.zoomBy(event.deltaY * (event.deltaMode === WheelEvent.DOM_DELTA_LINE ? 20 : 1));
        wake();
    }, { passive: false });

    return {
        release,
        read() {
            const input = {
                left: false, right: false, brake: false, throttle: false, handbrake: false, backwards: false,
            };
            for (const key of keys) input[bindings[key]] = true;
            for (const pedal of presses.values()) input[pedal] = true;
            return input;
        },
    };
}
