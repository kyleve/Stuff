import { byId } from '../rendering/painting.ts';
import type { SubwayStation } from './inventory.ts';
import type { Point } from './diagram.ts';
import { positionAt, type Position } from './landscape.ts';
import type { Network, Platform } from './network.ts';
import { cartography, type Hit } from './cartography.ts';
import { blend, clamp, coveredByControl, fitViews, follow, maxScale, refit, toScreen, type Camera, type Views } from './projection.ts';
import { captions } from './labels.ts';
import { transition } from './history/transition.ts';

export type MapAction = 'fit' | 'reveal' | 'center' | 'keep' | 'date';

export function stationMap(select: (station: SubwayStation) => void, present: Network, camera?: Camera) {
    const root = byId('archive-map');
    const switcher = byId('archive-projection');
    const nearby = byId('archive-nearby');
    const canvas = document.createElement('canvas');
    canvas.className = 'station-map';
    canvas.setAttribute('aria-hidden', 'true');
    const ctx = canvas.getContext('2d')!;
    const dots = [...present.platforms.values()];
    const paint = cartography(ctx);
    const label = captions(ctx);
    let data = present;
    let change: ReturnType<typeof transition> | undefined;
    let hidden = true;
    const motion = matchMedia('(prefers-reduced-motion: reduce)');
    const controls = document.createElement('div');
    controls.className = 'station-map-controls';
    root.replaceChildren(canvas, controls);
    const button = (text: string, label: string, run: () => void, parent: HTMLElement = controls) => {
        const b = document.createElement('button');
        b.type = 'button';
        b.textContent = text;
        b.title = label;
        b.setAttribute('aria-label', label);
        b.addEventListener('click', run);
        parent.append(b);
        return b;
    };
    const zoomIn = button('+', 'Zoom in', () => zoom(1.7));
    const zoomOut = button('−', 'Zoom out', () => zoom(1 / 1.7));
    button('Fit', 'Fit stations', () => fit());
    const locate = button('◎', 'Center on selected station', () => reveal('center'));
    const diagram = button('Diagram', 'Diagram', () => choose('diagram'), switcher);
    const geographic = button('Geographic', 'Geographic', () => choose('geographic'), switcher);

    let width = 0, height = 0, frame = 0;
    let corner = 60;
    let layout = camera?.layout ?? 'diagram';
    let phase = layout === 'diagram' ? 0 : 1;
    let mix = phase;
    let previousTime = 0;
    let framing = camera?.framing ?? 'results';
    let fitted: Views;
    let fitting: ReturnType<typeof refit> | undefined;
    let view = typeof framing === 'string' ? { center: { x: 0, y: 0 }, scale: 1 } : blend(framing, mix);
    let initial = !camera;
    let pending: 'reveal' | 'center' | undefined;
    let city: Views;
    let route = '';
    let visible = dots;
    let matches = new Set<string>();
    let selected: Platform | undefined;
    let hover: Platform | undefined;
    let hits: Hit[] = [];
    const minimum = () => blend(city, mix).scale;
    const screen = (p: Position) => toScreen(positionAt(p, mix), { ...view, width, height });

    function refresh() {
        if (hidden || !width || !height || frame) return;
        frame = requestAnimationFrame(draw);
    }

    function fit(scope: 'results' | 'city' = 'results', animate = false) {
        framing = scope;
        fitting = undefined;
        if (!width || !height) return;
        const target = scope === 'city' || !visible.length || visible.length === dots.length
            ? city : fitViews(visible, width, height, selected, corner);
        if (animate && change) fitting = refit(fitted, target);
        else {
            fitted = target;
            view = blend(fitted, mix);
        }
        refresh();
    }

    function nearCenter() {
        if (selected) {
            const p = screen(selected);
            if (p.x >= 0 && p.x <= width && p.y >= 0 && p.y <= height) return selected;
        }
        const distance = (point: Position) => {
            const p = positionAt(point, mix);
            return Math.hypot(p.x - view.center.x, p.y - view.center.y);
        };
        let nearest = data.platforms.values().next().value!;
        for (const stop of data.platforms.values()) if (distance(stop) < distance(nearest)) nearest = stop;
        return nearest;
    }

    function pan() {
        fitting = undefined;
        const next = follow(view, nearCenter(), mix, city);
        if (next === 'city') fit(next);
        else framing = next;
    }

    function selectedInView() {
        if (!selected || !width || !height) return false;
        const p = screen(selected);
        return p.x >= 12 && p.y >= 12 && p.x <= width - 12 && p.y <= height - 12 && !coveredByControl(p, width, corner);
    }

    function reveal(action: 'reveal' | 'center') {
        if (!selected) return;
        if (!width || !height) {
            pending = action;
            return;
        }
        if (action === 'center') {
            view = { center: positionAt(selected, mix), scale: Math.max(view.scale, 9 + mix * 19) };
        } else if (!selectedInView()) view.center = positionAt(selected, mix);
        else if (framing === 'city' || framing === 'results' && visible.length > 8) return;
        pan();
        refresh();
    }

    function zoom(factor: number, at?: Point) {
        if (!width || !height) return;
        at ??= selected ? screen(selected) : { x: width / 2, y: height / 2 };
        if (at.x < 0 || at.x > width || at.y < 0 || at.y > height) at = { x: width / 2, y: height / 2 };
        const next = clamp(view.scale * factor, Math.min(view.scale, minimum()), maxScale(mix));
        if (next === view.scale) return;
        view.center.x += (at.x - width / 2) * (1 / view.scale - 1 / next);
        view.center.y += (at.y - height / 2) * (1 / view.scale - 1 / next);
        view.scale = next;
        pan();
        refresh();
    }

    function pressed() {
        diagram.setAttribute('aria-pressed', String(layout === 'diagram'));
        geographic.setAttribute('aria-pressed', String(layout === 'geographic'));
    }
    pressed();

    function choose(next: keyof Position) {
        if (layout === next) return;
        layout = next;
        pressed();
        hover = undefined;
        previousTime = performance.now();
        refresh();
    }

    function draw(time: number) {
        frame = 0;
        const opacity = motion.matches ? undefined : change?.(time);
        if (fitting) {
            fitted = fitting(opacity?.progress ?? 1);
            view = blend(fitted, mix);
            if (!opacity) fitting = undefined;
        }
        if (opacity) refresh();
        else change = undefined;
        const target = layout === 'diagram' ? 0 : 1;
        if (phase !== target) {
            const elapsed = Math.max(0, time - previousTime);
            // Reversing midway simply runs the same timeline backwards.
            phase = motion.matches ? target : clamp(phase + (target ? 1 : -1) * elapsed / 740, 0, 1);
            previousTime = time;
            mix = phase * phase * (3 - 2 * phase);
            view = blend(typeof framing === 'string' ? fitted : framing, mix);
            if (phase !== target) refresh();
        }
        const bounds = blend(city, mix);
        const w = width / (2 * bounds.scale), h = height / (2 * bounds.scale);
        view.center.x = clamp(view.center.x, bounds.center.x - w, bounds.center.x + w);
        view.center.y = clamp(view.center.y, bounds.center.y - h, bounds.center.y + h);
        const current = { ...view, width, height, selected, matches, mix, route, hover, network: data, opacity };
        ctx.setTransform(canvas.width / width, 0, 0, canvas.height / height, 0, 0);
        ctx.clearRect(0, 0, width, height);
        hits = label(current, paint(current), corner);
        locate.disabled = !selected;
        zoomIn.disabled = view.scale >= maxScale(mix);
        zoomOut.disabled = view.scale <= bounds.scale;
    }

    function nearest(point: Point) {
        let distance = 13, closest = Infinity, match: SubwayStation | undefined;
        for (const { x, y, w, h, stop } of hits) {
            const d = Math.hypot(Math.max(0, Math.abs(point.x - x) - w / 2), Math.max(0, Math.abs(point.y - y) - h / 2));
            const fromCenter = Math.hypot(point.x - x, point.y - y);
            if (d < distance || d === distance && fromCenter <= closest) {
                distance = d;
                closest = fromCenter;
                match = stop.station;
            }
        }
        return match;
    }

    const pointers = new Map<number, Point>();
    let tap: (Point & { target?: SubwayStation }) | undefined;
    const position = (e: PointerEvent) => ({ x: e.offsetX, y: e.offsetY });
    canvas.addEventListener('pointerdown', e => {
        if (e.button !== 0) return;
        canvas.setPointerCapture(e.pointerId);
        pointers.set(e.pointerId, position(e));
        tap = pointers.size === 1 ? { ...position(e), target: nearest(position(e)) } : undefined;
        hover = undefined;
        canvas.style.cursor = 'grabbing';
        refresh();
    });
    canvas.addEventListener('pointermove', e => {
        const before = pointers.get(e.pointerId), p = position(e);
        if (!before) {
            const station = nearest(p);
            if (station !== hover?.station) {
                hover = station ? data.platforms.get(station.gtfs) : undefined;
                canvas.style.cursor = hover ? 'pointer' : 'grab';
                refresh();
            }
            return;
        }
        if (tap && Math.hypot(tap.x - p.x, tap.y - p.y) < 5) return;
        tap = undefined;
        pointers.set(e.pointerId, p);
        if (pointers.size === 2) {
            const other = [...pointers.values()].find(q => q !== p)!;
            const distance = (q: Point) => Math.max(1, Math.hypot(q.x - other.x, q.y - other.y));
            zoom(distance(p) / distance(before), other);
        } else {
            view.center.x += (before.x - p.x) / view.scale;
            view.center.y += (before.y - p.y) / view.scale;
            pan();
            refresh();
        }
    });
    canvas.addEventListener('pointerup', e => {
        const station = tap?.target;
        pointers.delete(e.pointerId);
        tap = undefined;
        canvas.style.cursor = 'grab';
        if (station && matches.has(station.gtfs)) select(station);
    });
    canvas.addEventListener('lostpointercapture', e => {
        pointers.delete(e.pointerId);
        tap = undefined;
        canvas.style.cursor = 'grab';
    });
    canvas.addEventListener('pointerleave', () => {
        if (hover) {
            hover = undefined;
            refresh();
        }
    });

    canvas.addEventListener('wheel', event => {
        if (event.metaKey) return;
        event.preventDefault();
        const delta = event.deltaY * (event.deltaMode === WheelEvent.DOM_DELTA_PIXEL ? 1 : 16);
        zoom(Math.exp(-clamp(delta, -140, 140) * .005), { x: event.offsetX, y: event.offsetY });
    }, { passive: false });
    canvas.addEventListener('dblclick', event => {
        zoom(2, { x: event.offsetX, y: event.offsetY });
    });

    const observer = new ResizeObserver(entries => {
        // The phone list temporarily covers the map. Do not let its zero
        // size erase a user's viewport when switching back.
        hidden = !canvas.clientWidth || !canvas.clientHeight;
        if (hidden) {
            cancelAnimationFrame(frame);
            frame = 0;
            change = undefined;
            fitting = undefined;
            return;
        }
        const keepVisible = selectedInView();
        // On narrow maps Explore nearby moves out of the key and into
        // the upper corner. Measure it only when the layout changes.
        const action = nearby.getBoundingClientRect();
        const area = canvas.getBoundingClientRect();
        corner = action.width && action.top < area.bottom ? area.right - action.left + 6 : 60;
        if (!entries.some(entry => entry.target === canvas)) {
            if (framing === 'results' && visible.length) fit('results', !!fitting);
            else refresh();
            return;
        }
        width = canvas.clientWidth;
        height = canvas.clientHeight;
        const ratio = Math.min(window.devicePixelRatio, 3);
        canvas.width = width * ratio;
        canvas.height = height * ratio;
        city = fitViews(dots, width, height);
        if (initial && !pending && selected && visible.length === dots.length) {
            // A legible neighborhood is a more useful starting point than
            // 480 symbols in a phone-sized map. Fit still shows the city.
            const scale = clamp(Math.min(width / 105, height / 86), 4.4, 6.5);
            const center = positionAt(selected, mix);
            view = { center: { x: center.x + width * .12 / scale, y: center.y + height * .09 / scale }, scale };
            pan();
        }
        initial = false;
        if (typeof framing === 'string') fit(framing);
        else {
            const next = clamp(view.scale, minimum(), maxScale(mix));
            if (view.scale !== next || next === minimum()) {
                view.scale = next;
                pan();
            }
            refresh();
        }
        if (pending) reveal(pending);
        else if (keepVisible && !selectedInView()) reveal('reveal');
        pending = undefined;
    });
    observer.observe(canvas);
    observer.observe(nearby);
    return {
        get moving() { return phase !== (layout === 'diagram' ? 0 : 1) && !hidden || pointers.size > 0; },
        update(scene: Network, rows: SubwayStation[], station: SubwayStation | undefined, action: MapAction, train = '') {
            if (scene !== data) {
                const now = performance.now();
                change = !hidden && !motion.matches ? transition(data, scene, now, change?.(now)) : undefined;
                data = scene;
                hits = [];
                tap = undefined;
            }
            // Explore nearby keeps the two fitted views while the list grows.
            if (action === 'keep' && framing === 'results' && width && visible.length !== rows.length) {
                framing = fitted === city ? 'city' : fitted;
                fitting = undefined;
            }
            route = data.historical ? '' : train;
            matches = new Set(rows.map(s => s.gtfs));
            visible = rows.map(s => data.platforms.get(s.gtfs)!);
            selected = station ? data.platforms.get(station.gtfs) : undefined;
            hover = undefined;
            if (action === 'fit' || action === 'date' && framing === 'results') {
                pending = undefined;
                // Let a rider watch the last matching station disappear
                // instead of immediately zooming out to the whole city.
                if (action === 'date' && !visible.length) fitting = undefined;
                else fit('results', action === 'date');
            } else if (action === 'reveal' || action === 'center') reveal(action);
            refresh();
        },
        destroy(): Camera {
            cancelAnimationFrame(frame);
            observer.disconnect();
            canvas.remove();
            switcher.replaceChildren();
            controls.remove();
            return { layout, framing };
        },
    };
}
