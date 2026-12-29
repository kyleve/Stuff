import type { Origin, View } from '../mosaic/layout.ts';
import { byId } from '../rendering/painting.ts';

const scale = 3;
const center = { x: .5, y: .5 };
const unit = { x: 0, y: 0, width: 1, height: 1 };
const clamp = (value: number) => Math.min(1, Math.max(0, value));

interface Focus { point: Origin; at: Origin }
type Drag = { id: number; x: number; y: number; moved: boolean };
export type FrameChange = 'crop' | 'layout';

export function setupZoom(canvas: HTMLCanvasElement, wall: HTMLElement, paint: (x: number, y: number) => boolean, fit: () => void) {
    const button = byId<HTMLButtonElement>('zoom');
    const stage = byId('preview');
    let view: View = unit;
    let tablet = center;
    let focus: Focus | undefined;
    let drag: Drag | undefined;

    // Keep the chosen point in wall coordinates. A change of crop can
    // move it to a different part of the canvas, even at the same zoom.
    function wallPoint(x: number, y: number) {
        return { x: view.x + view.width * x, y: view.y + view.height * y };
    }

    function origin() {
        if (!focus) return center;
        const { point: target, at } = focus;
        // Scaling about o moves a canvas fraction u to scale*u - (scale-1)*o.
        return {
            x: clamp((scale * (target.x - view.x) / view.width - at.x) / (scale - 1)),
            y: clamp((scale * (target.y - view.y) / view.height - at.y) / (scale - 1)),
        };
    }

    function position() {
        const { x, y } = origin();
        canvas.style.transformOrigin = 100 * x + '% ' + 100 * y + '%';
        canvas.style.transform = focus ? 'scale(' + scale + ')' : '';
    }

    function setFocus(next?: Focus) {
        focus = next;
        drag = undefined;
        stage.classList.toggle('zoomed', !!focus);
        button.title = focus ? 'Zoom out' : 'Zoom in';
        button.setAttribute('aria-label', button.title);
        button.querySelector('span')!.textContent = focus ? 'Zoom out' : 'Zoom';
        button.setAttribute('aria-pressed', String(!!focus));
        position();
    }

    function zoom(next?: Focus) {
        setFocus(next);
        fit();
    }

    function pan(x: number, y: number) {
        const middle = (value: number) => (.5 + (scale - 1) * clamp(value)) / scale;
        focus = { point: wallPoint(middle(x), middle(y)), at: center };
        position();
    }

    button.onclick = () => zoom(focus ? undefined : { point: tablet, at: center });
    button.onkeydown = (event) => {
        if (!focus) return;
        if (event.key === 'Escape') zoom();
        if (!event.key.startsWith('Arrow')) return;
        event.preventDefault();
        const { x, y } = origin();
        pan(
            x + (event.key === 'ArrowRight' ? .1 : event.key === 'ArrowLeft' ? -.1 : 0),
            y + (event.key === 'ArrowDown' ? .1 : event.key === 'ArrowUp' ? -.1 : 0),
        );
    };

    canvas.onpointerdown = (event) => {
        if (!event.isPrimary || event.button !== 0) return;
        canvas.setPointerCapture(event.pointerId);
        drag = { id: event.pointerId, x: event.clientX, y: event.clientY, moved: false };
    };
    canvas.onpointermove = (event) => {
        if (!focus || !drag || drag.id !== event.pointerId) return;
        const dx = event.clientX - drag.x;
        const dy = event.clientY - drag.y;
        if (!drag.moved && Math.hypot(dx, dy) < 5) return;
        drag.moved = true;
        drag.x = event.clientX;
        drag.y = event.clientY;
        const { x, y } = origin();
        pan(
            x - dx / ((scale - 1) * wall.clientWidth),
            y - dy / ((scale - 1) * wall.clientHeight),
        );
    };
    canvas.onpointerup = (event) => {
        if (!drag || drag.id !== event.pointerId) return;
        const { clientX, clientY } = event;
        const tap = !drag.moved && Math.hypot(clientX - drag.x, clientY - drag.y) < 5;
        drag = undefined;
        if (!tap) return;
        const rect = canvas.getBoundingClientRect();
        const x = (clientX - rect.left) / rect.width;
        const y = (clientY - rect.top) / rect.height;
        if (!paint(x, y)) zoom(focus ? undefined : { point: wallPoint(x, y), at: { x, y } });
    };
    canvas.onlostpointercapture = () => { drag = undefined; };

    return {
        get active() { return !!focus; },
        reframe(map: { view: View; tablet: Origin } | undefined, change?: FrameChange) {
            view = map?.view ?? unit;
            tablet = map?.tablet ?? center;
            // A drag can follow the same wall into a new crop. A tap that
            // started on the old image must never paint its replacement.
            if (change === 'layout') setFocus();
            else {
                if (change === 'crop' && !drag?.moved) drag = undefined;
                if (focus) position();
            }
        },
    };
}
