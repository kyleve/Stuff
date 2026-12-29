import { routeColor } from '../signs/signs.ts';
import type { SubwayStation } from './inventory.ts';
import { lines } from './paths.ts';
import { shore } from './shore.ts';

export interface Camera { center: Point; scale: number }
interface Point { x: number; y: number }
interface Dot extends Point { station: SubwayStation; covered: boolean }
interface Box extends Point { w: number; h: number; station?: SubwayStation }

const ink = '#131416';
const paper = '#faf8ef';
const yellow = '#fccc0a';
const font = 'Helvetica, Arial, sans-serif';
const clamp = (n: number, low: number, high: number) => Math.max(low, Math.min(n, high));

// The shoreline uses the same local projection, in thousandths of a degree
// of latitude. Correct for the narrower east-west scale at New York.
function project(station: SubwayStation, covered: boolean): Dot {
    return { x: (station.lon + 74.28) * 760, y: (40.95 - station.lat) * 1000, station, covered };
}

function extent(dots: Dot[]) {
    const xs = dots.map(p => p.x), ys = dots.map(p => p.y);
    const x = Math.min(...xs), y = Math.min(...ys);
    return { x, y, w: Math.max(...xs) - x, h: Math.max(...ys) - y };
}

// Adjacent services on the same trunk share one stripe. On shared
// segments, draw distinct trunks side by side, centered on the stops.
function tracks(byCode: Map<string, Dot>) {
    return lines.map(line => {
        const stops = line.stops.map(code => byCode.get(code)!);
        const path = stops.map(({ x, y }, i) => {
            const a = stops[Math.max(0, i - 1)], b = stops[Math.min(stops.length - 1, i + 1)];
            const length = Math.hypot(b.x - a.x, b.y - a.y) || 1;
            return { x, y, dx: (a.y - b.y) / length, dy: (b.x - a.x) / length };
        });
        return { path, routes: line.routes, colors: [...new Set(line.routes.map(routeColor))] };
    });
}

const boroughs: [string, number, number, number][] = [
    ['MANHATTAN', 215, 117, -1.13], ['THE BRONX', 369, 68, 0],
    ['QUEENS', 359, 174, 0], ['BROOKLYN', 290, 324, 0],
];

// At city scale, prefer landmarks. The full names appear on hover and
// selection, and become regular labels as streets move apart on zoom.
const landmarks: Record<string, string> = {
    '127': 'Times Sq', '142': 'South Ferry', '701': 'Flushing', D43: 'Coney Island',
    '101': 'Van Cortlandt Park', F01: 'Jamaica', '601': 'Pelham Bay Park',
    '120': '96 St', '116': '125 St', A24: 'Columbus Circle', A02: 'Inwood',
    H11: 'Far Rockaway', H15: 'Rockaway Park', R45: 'Bay Ridge', R01: 'Astoria',
};

function contains(box: Box, p: Point) {
    return p.x >= box.x && p.x <= box.x + box.w && p.y >= box.y && p.y <= box.y + box.h;
}

export function stationMap(root: HTMLElement, select: (station: SubwayStation) => void,
    all: SubwayStation[], covered: Set<string>, camera?: Camera) {
    const canvas = document.createElement('canvas');
    canvas.className = 'station-map';
    canvas.setAttribute('aria-hidden', 'true');
    const ctx = canvas.getContext('2d')!;
    const land = new Path2D(shore);
    const dots = all.map(s => project(s, covered.has(s.gtfs))).sort((a, b) => Number(a.covered) - Number(b.covered));
    const city = extent(dots);
    const network = tracks(new Map(dots.map(p => [p.station.gtfs, p])));
    const controls = document.createElement('div');
    controls.className = 'station-map-controls';
    root.replaceChildren(canvas, controls);
    const button = (text: string, label: string, run: () => void) => {
        const b = document.createElement('button');
        b.type = 'button';
        b.textContent = text;
        b.title = label;
        b.setAttribute('aria-label', label);
        b.addEventListener('click', run);
        controls.append(b);
        return b;
    };
    const zoomIn = button('+', 'Zoom in', () => zoom(1.7));
    const zoomOut = button('−', 'Zoom out', () => zoom(1 / 1.7));
    button('Fit', 'Fit stations', () => fit());
    const locate = button('◎', 'Center on selected station', () => {
        if (!selected) return;
        const { x, y } = project(selected, false);
        center = { x, y };
        scale = Math.max(scale, 16);
        manual = true;
        refresh();
    });

    let width = 0, height = 0, minimum = 1, frame = 0;
    let scale = camera?.scale ?? 1;
    let center = camera?.center ?? { x: 0, y: 0 };
    let manual = !!camera;
    let route = '';
    let visible = dots;
    let visibleIds = new Set<string>();
    let selected: SubwayStation | undefined;
    let hover: SubwayStation | undefined;
    let hits: Dot[] = [];
    const boxes: Box[] = [];
    const maximum = 42;
    const screen = (p: Point) => ({
        x: (p.x - center.x) * scale + width / 2, y: (p.y - center.y) * scale + height / 2,
    });

    function refresh() {
        if (!width || !height) return;
        center.x = clamp(center.x, city.x - 26 / scale, city.x + city.w + 26 / scale);
        center.y = clamp(center.y, city.y, city.y + city.h);
        if (!frame) frame = requestAnimationFrame(draw);
    }

    function framing(points: Dot[]): Camera {
        const box = points === dots ? city : extent(points);
        const middle = { x: box.x + box.w / 2, y: box.y + box.h / 2 };
        const fitted = (extra: number) => Math.min(Math.max(1, width - 52 - extra) / box.w,
            Math.max(1, height - 56) / box.h, 13);
        const value = fitted(0);
        // Reserve space only when a station would sit under a map control.
        const overlap = points.some(point => {
            const x = (point.x - middle.x) * value + width / 2;
            const y = (point.y - middle.y) * value + height / 2;
            return x < 64 && y < 193 || x > width - 64 && y < 64;
        });
        return { center: middle, scale: overlap ? fitted(84) : value };
    }

    function fit(points = visible) {
        manual = false;
        if (!width || !height) return;
        ({ center, scale } = framing(points.length ? points : dots));
        refresh();
    }

    function zoom(factor: number, anchor?: Point) {
        anchor ??= hits.find(p => p.station === selected) ?? { x: width / 2, y: height / 2 };
        const next = clamp(scale * factor, Math.min(scale, minimum), maximum);
        if (next === scale) return;
        center.x += (anchor.x - width / 2) * (1 / scale - 1 / next);
        center.y += (anchor.y - height / 2) * (1 / scale - 1 / next);
        scale = next;
        if (scale === minimum) fit(dots);
        manual = true;
        refresh();
    }

    function drawNetwork() {
        ctx.save();
        ctx.translate(width / 2, height / 2);
        ctx.scale(scale, scale);
        ctx.translate(-center.x, -center.y);
        ctx.fillStyle = paper;
        ctx.fill(land, 'evenodd');
        ctx.lineJoin = ctx.lineCap = 'round';
        ctx.lineWidth = .85 / scale;
        ctx.strokeStyle = '#9cc1d3';
        ctx.stroke(land);
        const weight = clamp(2.15 * Math.sqrt(scale), 1.55, 6);
        function segment({ path, colors }: (typeof network)[number], width: number, color?: string) {
            if (!color) ctx.lineWidth = width / (scale * Math.sqrt(colors.length));
            else ctx.lineWidth = width / scale;
            const strokes = color ? [color] : colors;
            strokes.forEach((stroke, i) => {
                const offset = (i - (strokes.length - 1) / 2) * ctx.lineWidth;
                ctx.strokeStyle = stroke;
                ctx.beginPath();
                for (const p of path) ctx.lineTo(p.x + p.dx * offset, p.y + p.dy * offset);
                ctx.stroke();
            });
        }

        // GTFS paths include local stations an express passes through.
        // Color the whole track, but only mark the stops with service.
        ctx.globalAlpha = route ? .2 : visible.length === dots.length ? 1 : .62;
        for (const line of network) segment(line, weight);
        if (route) {
            const highlights = network.filter(line => line.routes.includes(route));
            ctx.globalAlpha = 1;
            for (const line of highlights) segment(line, weight + 4, '#fff');
            for (const line of highlights) segment(line, weight + 1.6, routeColor(route));
        }
        ctx.restore();
    }

    function draw() {
        frame = 0;
        const filtered = visible.length !== dots.length;
        ctx.setTransform(canvas.width / width, 0, 0, canvas.height / height, 0, 0);
        ctx.clearRect(0, 0, width, height);
        drawNetwork();
        boxes.length = 0;
        boxes.push({ x: 0, y: 0, w: 59, h: 186 }, { x: width - 60, y: 0, w: 60, h: 60 });
        const onScreen = (p: Point) => p.x >= -5 && p.x < width + 5 && p.y >= -5 && p.y < height + 5;
        hits = visible.map(p => ({ ...p, ...screen(p) })).filter(onScreen);
        function circle({ x, y }: Point, radius: number, fill: string, stroke: string, line: number) {
            ctx.beginPath();
            ctx.arc(x, y, radius, 0, 2 * Math.PI);
            ctx.fillStyle = fill;
            ctx.fill();
            ctx.strokeStyle = stroke;
            ctx.lineWidth = line;
            ctx.stroke();
        }
        const r = clamp(Math.sqrt(scale) * 1.4, 1.1, 4.4);
        const context = filtered && scale > 3 ? dots.filter(p => !visibleIds.has(p.station.gtfs))
            .map(p => ({ ...p, ...screen(p) })).filter(onScreen) : [];
        for (const p of context) circle(p, r * .76, paper, '#969f9f', 1.1);
        for (const p of hits) {
            if (p.covered) circle(p, r + 1.2, ink, '#fff', 1.1);
            else circle(p, filtered ? r + 1 : r, '#fff', filtered ? ink : '#6e787d', filtered ? 1.4 : .7);
        }
        const chosen = hits.find(p => p.station.gtfs === selected?.gtfs);
        const current = hits.find(p => p.station === hover) ?? chosen;
        if (chosen) {
            circle(chosen, 9, yellow, ink, 2);
            circle(chosen, 2.5, chosen.covered ? ink : '#fff', ink, 1);
        }
        if (current) {
            if (current !== chosen) circle(current, 5, ink, '#fff', 1.5);
            const { name, routes } = current.station;
            ctx.font = '700 14px ' + font;
            const y = current.y < 54 ? current.y + 15 : current.y - 50;
            const left = y < 186 ? 60 : 6;
            const space = width - left - (y < 60 ? 60 : 6);
            const badges = routes.length * 21 + 6;
            const extra = space > badges + 90 ? badges : 0;
            const w = Math.min(space, ctx.measureText(name).width + 22 + extra);
            const x = clamp(current.x - w / 2, left, left + space - w);
            boxes.push({ x, y, w, h: 34, station: current.station });
            ctx.fillStyle = ink;
            ctx.beginPath();
            ctx.roundRect(x, y, w, 34, 4);
            ctx.fill();
            ctx.fillStyle = '#fff';
            ctx.textAlign = 'left';
            ctx.fillText(name, x + 10, y + 22, w - 20 - extra);
            if (extra) {
                ctx.font = '700 14px ' + font;
                ctx.textAlign = 'center';
                routes.forEach((key, i) => {
                    const cx = x + w - extra + i * 21 + 8;
                    circle({ x: cx, y: y + 17 }, 9.4, routeColor(key), ink, .5);
                    ctx.fillStyle = 'GNQRWLS'.includes(key) ? ink : '#fff';
                    ctx.fillText(key, cx, y + 22);
                });
                ctx.textAlign = 'left';
            }
        }
        for (const [name, x, y, angle] of boroughs) {
            const p = screen({ x, y });
            if (!onScreen(p)) continue;
            ctx.font = '700 ' + clamp(8.5 + scale, 10, 15) + 'px ' + font;
            const size = ctx.measureText(name).width;
            const w = Math.abs(size * Math.cos(angle)) + 12, h = Math.abs(size * Math.sin(angle)) + 16;
            const left = p.x - w / 2, top = p.y - h / 2;
            if (!available(left, top, w, h)) continue;
            boxes.push({ x: left, y: top, w, h });
            ctx.save();
            ctx.translate(p.x, p.y);
            ctx.rotate(angle);
            ctx.textAlign = 'center';
            ctx.textBaseline = 'middle';
            ctx.fillStyle = '#465762';
            ctx.fillText(name, 0, 0);
            ctx.restore();
        }
        if (scale > .72 || visible.length < 30) {
            const named = new Set([current?.station.complex]);
            labels(hits, named, false);
            if (context.length) labels(context, named, true);
        }
        locate.disabled = !selected;
        zoomIn.disabled = scale >= maximum;
        zoomOut.disabled = scale <= minimum;
    }

    function available(x: number, y: number, w: number, h: number) {
        return x >= 2 && x + w <= width - 2 && y >= 2 && y + h <= height - 2 &&
            !boxes.some(b => x < b.x + b.w && x + w > b.x && y < b.y + b.h && y + h > b.y);
    }

    function labels(rows: Dot[], named: Set<number | undefined>, background: boolean) {
        ctx.font = '700 ' + (scale > 3 ? 12 : 11) + 'px ' + font;
        ctx.fillStyle = background ? '#636e70' : ink;
        ctx.strokeStyle = paper;
        ctx.lineWidth = 3;
        ctx.lineJoin = 'round';
        // Several lines can have separate platforms inside the same complex.
        // Name the complex once, with priority given to the selected platform.
        for (let i = rows.length - 1; i >= 0; i--) {
            const p = rows[i];
            if (named.has(p.station.complex)) continue;
            const landmark = landmarks[p.station.gtfs];
            if (!landmark && (background || visible.length > 30) && scale < (p.covered ? 2.7 : 4.5)) continue;
            const name = scale < 3.5 && landmark ? landmark : p.station.name;
            const w = ctx.measureText(name).width + 5;
            for (const x of [p.x + 6, p.x - 6 - w]) {
                const y = p.y - 9;
                if (!available(x, y, w, 18)) continue;
                if (hits.some(q => q.x >= x - 3 && q.x <= x + w + 3 && Math.abs(q.y - p.y) < 11)) continue;
                named.add(p.station.complex);
                boxes.push({ x, y, w, h: 18, station: background ? undefined : p.station });
                ctx.strokeText(name, x + 2, y + 13);
                ctx.fillText(name, x + 2, y + 13);
                break;
            }
        }
    }

    function nearest(point: Point) {
        const label = boxes.find(box => box.station && contains(box, point));
        if (label) return label.station;
        let distance = 13, match: SubwayStation | undefined;
        for (const { x, y, station } of hits) {
            const d = Math.hypot(point.x - x, point.y - y);
            if (d <= distance) {
                distance = d;
                match = station;
            }
        }
        return match;
    }

    const pointers = new Map<number, Point>();
    let tap: Point | undefined;
    const position = (e: PointerEvent) => ({ x: e.offsetX, y: e.offsetY });
    canvas.addEventListener('pointerdown', e => {
        if (e.button !== 0) return;
        canvas.setPointerCapture(e.pointerId);
        pointers.set(e.pointerId, position(e));
        tap = pointers.size === 1 ? position(e) : undefined;
        hover = undefined;
        canvas.style.cursor = 'grabbing';
        refresh();
    });
    canvas.addEventListener('pointermove', e => {
        const before = pointers.get(e.pointerId), p = position(e);
        if (!before) {
            const station = nearest(p);
            if (station !== hover) {
                hover = station;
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
            manual = true;
            center.x += (before.x - p.x) / scale;
            center.y += (before.y - p.y) / scale;
            refresh();
        }
    });
    canvas.addEventListener('pointerup', e => {
        const station = tap && nearest(tap);
        pointers.delete(e.pointerId);
        tap = undefined;
        canvas.style.cursor = 'grab';
        if (station) select(station);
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

    const observer = new ResizeObserver(() => {
        // The phone list temporarily covers the map. Do not let its zero
        // size erase a user's camera or refit on keyboard dismissal.
        if (!canvas.clientWidth || !canvas.clientHeight) return;
        width = canvas.clientWidth;
        height = canvas.clientHeight;
        const ratio = Math.min(window.devicePixelRatio, 3);
        canvas.width = width * ratio;
        canvas.height = height * ratio;
        minimum = framing(dots).scale;
        if (!manual) fit();
        else {
            scale = clamp(scale, minimum, maximum);
            refresh();
        }
    });
    observer.observe(canvas);
    return {
        update(rows: SubwayStation[], station: SubwayStation | undefined, refit: boolean, train = '') {
            route = train;
            visibleIds = new Set(rows.map(s => s.gtfs));
            visible = dots.filter(p => visibleIds.has(p.station.gtfs));
            selected = station;
            hover = undefined;
            if (refit) fit();
            else if (station && width && height) {
                const p = project(station, false);
                const { x, y } = screen(p);
                if (x < 12 || x > width - 12 || y < 12 || y > height - 12 ||
                    x < 64 && y < 193 || x > width - 64 && y < 64) {
                    center = { x: p.x, y: p.y };
                    manual = true;
                }
            }
            refresh();
        },
        destroy(): Camera | undefined {
            cancelAnimationFrame(frame);
            observer.disconnect();
            canvas.remove();
            controls.remove();
            return manual ? { center, scale } : undefined;
        },
    };
}
