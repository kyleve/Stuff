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
    steer: (step: -1 | 1) => void,
    wake: () => void,
    signal: AbortSignal,
) {
    const keys = new Set<string>();
    const presses = new Map<number, Button>();
    const fingers = new Map<number, PointerEvent>();
    function release() {
        keys.clear();
        presses.clear();
        fingers.clear();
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
        else {
            keys.add(key);
            if (bindings[key] === 'left') steer(-1);
            if (bindings[key] === 'right') steer(1);
        }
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
            if (pedal === 'left') steer(-1);
            if (pedal === 'right') steer(1);
            button.classList.add('held');
            wake();
        }, { signal });
        // Assistive and keyboard activations can click an arrow without
        // a pointer press. A real tap has already thrown the switch.
        if (pedal === 'left' || pedal === 'right') {
            button.addEventListener('click', event => {
                if (event.detail === 0 && !menu.open) steer(pedal === 'left' ? -1 : 1);
            }, { signal });
        }
        button.addEventListener('lostpointercapture', event => {
            presses.delete(event.pointerId);
            if (![...presses.values()].includes(pedal)) button.classList.remove('held');
            wake();
        }, { signal });
    }
    // Only contacts that start on the view take part in a pinch. A
    // finger still on a pedal can never resize the view or spin it.
    canvas.addEventListener('pointerdown', event => {
        if (event.button !== 0 || fingers.size >= 2 || menu.open) return;
        canvas.setPointerCapture(event.pointerId);
        fingers.set(event.pointerId, event);
        view.drag(true);
    }, { signal });
    canvas.addEventListener('pointermove', event => {
        const prior = fingers.get(event.pointerId);
        if (!prior) return;
        const other = [...fingers.values()].find(p => p.pointerId !== event.pointerId);
        if (other) {
            const span = (p: PointerEvent) => Math.max(1, Math.hypot(p.clientX - other.clientX, p.clientY - other.clientY));
            view.magnify(span(event) / span(prior));
        } else {
            view.rotate(event.clientX - prior.clientX, event.clientY - prior.clientY);
        }
        fingers.set(event.pointerId, event);
        wake();
    }, { signal });
    canvas.addEventListener('lostpointercapture', event => {
        if (fingers.delete(event.pointerId) && fingers.size === 0) view.drag(false);
    }, { signal });
    canvas.addEventListener('wheel', event => {
        event.preventDefault();
        view.zoomBy(event.deltaY * (event.deltaMode === WheelEvent.DOM_DELTA_LINE ? 20 : 1));
        wake();
    }, { passive: false, signal });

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
