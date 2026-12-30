import { byId } from '../../rendering/painting.ts';
import { drawGeography, geography, project, screen, type Frame, type Point } from './geography.ts';
import { mapPins } from './pins.ts';
import { places, type City, type Place } from './places.ts';

const clamp = (value: number, min: number, max: number) => Math.max(min, Math.min(max, value));

function bounds(city: City, items: Place[]) {
    const projected = items.map(item => project(city, item));
    const xs = projected.map(p => p.x), ys = projected.map(p => p.y);
    const x = Math.min(...xs), y = Math.min(...ys);
    return { x, y, width: Math.max(...xs) - x, height: Math.max(...ys) - y };
}

export function streetMap(select: (place: Place) => void) {
    const root = byId('street-plot');
    const canvas = byId<HTMLCanvasElement>('street-geography');
    const ctx = canvas.getContext('2d')!;
    const status = byId('street-map-status');
    const scale = byId('street-scale');
    const frame: Frame = { center: { x: 0, y: 0 }, width: 0, height: 0, scale: 1 };
    const pointers = new Map<number, Point>();
    let city: City = 'nyc', matches: Place[] = [], selected: Place | undefined;
    let data: Awaited<ReturnType<typeof geography>> | undefined;
    let loading: AbortController | undefined;
    let painting = 0, ratio = 1, fitting = true;
    const pins = mapPins(byId('street-pins'), items => {
        // A search or city switch updates the list before the next frame
        // can replace the old buttons.
        if (!items.every(item => matches.includes(item))) return;
        if (items.length === 1) select(items[0]);
        else {
            if (!selected || !items.includes(selected)) select(items[0]);
            fit(items);
        }
    });

    function paint() {
        painting = 0;
        ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
        const focus = document.activeElement;
        const boxes = pins(city, matches, selected, frame, ctx);
        // Keep the keyboard on the map when panning hides a focused pin.
        if (focus instanceof HTMLButtonElement && focus.hidden && root.contains(focus)) root.focus({ preventScroll: true });
        if (data) drawGeography(ctx, city, data, frame, boxes);
        const feet = 100 / frame.scale * 3.65;
        const span = [50, 100, 200, 500, 1000, 2640, 5280, 10560, 26400].filter(n => n <= feet).at(-1) ?? 50;
        scale.textContent = span < 2640 ? span + ' ft' : span === 2640 ? '½ mi' : span / 5280 + ' mi';
        scale.style.width = Math.round(span * frame.scale / 3.65) + 'px';
    }

    function redraw() {
        if (!painting && frame.width) painting = requestAnimationFrame(paint);
    }

    function fitScale(items: Place[]) {
        const box = bounds(city, items);
        const usableHeight = frame.height - Math.min(128, frame.height * .34);
        const scale = Math.min(Math.max(100, frame.width - 124) / box.width, Math.max(75, usableHeight) / box.height, .72);
        return { ...box, scale };
    }

    function fit(items = matches.length ? matches : places[city]) {
        const box = fitScale(items);
        frame.center = { x: box.x + box.width / 2, y: box.y + box.height / 2 };
        frame.scale = box.scale;
        fitting = items === matches || !matches.length;
        redraw();
    }

    function move(x: number, y: number, scale: number) {
        fitting = false;
        const area = fitScale(places[city]);
        frame.scale = clamp(scale, area.scale * .82, 1.8);
        const dx = frame.width * .4 / frame.scale, dy = frame.height * .4 / frame.scale;
        frame.center = {
            x: clamp(x, area.x - dx, area.x + area.width + dx),
            y: clamp(y, area.y - dy, area.y + area.height + dy),
        };
        redraw();
    }

    function zoom(factor: number, x = frame.width / 2, y = frame.height / 2) {
        const scale = clamp(frame.scale * factor, fitScale(places[city]).scale * .82, 1.8);
        const delta = 1 / frame.scale - 1 / scale;
        move(frame.center.x + (x - frame.width / 2) * delta, frame.center.y + (y - frame.height / 2) * delta, scale);
    }

    const resize = new ResizeObserver(() => {
        if (!root.clientWidth || !root.clientHeight) return;
        // Reopening the photo panel shrinks the plot. Keep a visible
        // selection on screen without undoing a deliberate pan away.
        if (!fitting && selected) {
            const point = project(city, selected);
            const { x, y } = screen(point, frame);
            if (x > 0 && y > 0 && x < frame.width && y < frame.height
                && (Math.abs(x - frame.width / 2) + 18 > root.clientWidth / 2
                    || Math.abs(y - frame.height / 2) + 18 > root.clientHeight / 2)) frame.center = point;
        }
        frame.width = root.clientWidth;
        frame.height = root.clientHeight;
        ratio = Math.min(devicePixelRatio, 2);
        canvas.width = frame.width * ratio;
        canvas.height = frame.height * ratio;
        if (fitting) fit();
        else redraw();
    });
    byId('street-fit').onclick = () => fit();
    byId('street-closer').onclick = () => zoom(1.8);
    byId('street-wider').onclick = () => zoom(1 / 1.8);

    root.onkeydown = event => {
        if (event.ctrlKey || event.metaKey || event.altKey) return;
        const { x, y } = frame.center;
        const delta = 75 / frame.scale;
        switch (event.key) {
            case 'ArrowUp': move(x, y - delta, frame.scale); break;
            case 'ArrowDown': move(x, y + delta, frame.scale); break;
            case 'ArrowLeft': move(x - delta, y, frame.scale); break;
            case 'ArrowRight': move(x + delta, y, frame.scale); break;
            case 'Home': case '0': fit(); break;
            case '+': case '=': zoom(1.8); break;
            case '-': zoom(1 / 1.8); break;
            default: return;
        }
        event.preventDefault();
    };

    function point(e: MouseEvent) {
        const area = root.getBoundingClientRect();
        return { x: e.clientX - area.left, y: e.clientY - area.top };
    }
    root.addEventListener('wheel', event => {
        if (event.metaKey) return;
        event.preventDefault();
        const delta = event.deltaY * (event.deltaMode === WheelEvent.DOM_DELTA_PIXEL ? 1 : 16);
        const { x, y } = point(event);
        zoom(Math.exp(-clamp(delta, -140, 140) * .005), x, y);
    }, { passive: false });
    root.ondblclick = event => {
        if (event.target instanceof Element && event.target.closest('button')) return;
        const { x, y } = point(event);
        zoom(2, x, y);
    };

    let dragging = false;
    root.onpointerdown = e => {
        if (e.button !== 0 || pointers.size === 2) return;
        pointers.set(e.pointerId, point(e));
        dragging = pointers.size === 2;
        if (dragging) for (const id of pointers.keys()) root.setPointerCapture(id);
    };
    root.onpointermove = e => {
        const before = pointers.get(e.pointerId);
        if (!before) return;
        const p = point(e);
        const dx = before.x - p.x, dy = before.y - p.y;
        if (!dragging && Math.hypot(dx, dy) < 5) return;
        // Capture only once the gesture becomes a drag. A tap on a pin
        // must still dispatch the button's native click.
        if (!dragging) root.setPointerCapture(e.pointerId);
        dragging = true;
        pointers.set(e.pointerId, p);
        const other = [...pointers.values()].find(q => q !== p);
        if (other) {
            const distance = (q: Point) => Math.max(1, Math.hypot(q.x - other.x, q.y - other.y));
            zoom(distance(p) / distance(before), other.x, other.y);
        } else move(frame.center.x + dx / frame.scale, frame.center.y + dy / frame.scale, frame.scale);
    };
    root.onpointerup = root.onpointercancel = e => { pointers.delete(e.pointerId); };
    // A touch starts with implicit capture on a pin or the canvas. Its
    // lost capture bubbles here when the plot takes over the drag.
    root.onlostpointercapture = e => { if (e.target === root) pointers.delete(e.pointerId); };
    root.onpointerleave = e => { if (!root.hasPointerCapture(e.pointerId)) pointers.delete(e.pointerId); };

    async function load() {
        loading?.abort();
        const request = new AbortController();
        loading = request;
        data = undefined;
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        status.textContent = 'Loading streets…';
        try {
            const result = await geography(city, request.signal);
            if (request.signal.aborted) return;
            data = result;
            status.textContent = '';
            redraw();
        } catch {
            if (!request.signal.aborted) status.textContent = 'Street detail unavailable. Use the pins or list.';
        }
    }

    return {
        show(next: City) {
            resize.observe(root);
            if (next !== city || !data) {
                city = next;
                void load();
            }
        },
        update(items: Place[], place: Place | undefined, action: 'fit' | 'focus' | 'keep') {
            matches = items;
            selected = place;
            if (action === 'fit') fit();
            else if (action === 'focus' && place) {
                const { x, y } = project(city, place);
                move(x, y, Math.max(frame.scale, .25));
            } else redraw();
        },
        hide() {
            resize.disconnect();
            loading?.abort();
            pointers.clear();
            cancelAnimationFrame(painting);
            painting = 0;
            canvas.width = frame.width = 0;
        },
    };
}
