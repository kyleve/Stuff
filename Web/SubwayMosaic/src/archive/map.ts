import { routeColor } from '../signs/signs.ts';
import type { SubwayStation } from './inventory.ts';
import { lines } from './paths.ts';
import { shore } from './shore.ts';

interface Point { x: number; y: number }
interface Dot extends Point { station: SubwayStation; covered: boolean }
interface Box extends Point { w: number; h: number; station?: SubwayStation }

const ink = '#131416';
const paper = '#faf7ea';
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
        return { path, colors: [...new Set(line.routes.map(routeColor))] };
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
    all: SubwayStation[], covered: Set<string>) {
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

    let width = 0, height = 0, scale = 1, minimum = 1, frame = 0;
    let center = { x: 0, y: 0 };
    let visible = dots;
    let selected: SubwayStation | undefined;
    let hover: SubwayStation | undefined;
    let hits: Dot[] = [];
    const boxes: Box[] = [];
    const maximum = 26;
    const screen = (p: Point) => ({
        x: (p.x - center.x) * scale + width / 2, y: (p.y - center.y) * scale + height / 2,
    });

    function refresh() {
        center.x = clamp(center.x, city.x - 22 / scale, city.x + city.w);
        center.y = clamp(center.y, city.y, city.y + city.h);
        if (!frame) frame = requestAnimationFrame(draw);
    }

    function fit(rows = visible) {
        const points = rows.length ? rows : dots;
        const box = points === dots ? city : extent(points);
        const middle = { x: box.x + box.w / 2, y: box.y + box.h / 2 };
        const fitted = (extra: number) => Math.min(Math.max(1, width - 42 - extra) / box.w,
            Math.max(1, height - 42) / box.h, 10);
        scale = fitted(0);
        center = middle;
        // Give the controls a clear column if even one marker would
        // otherwise land beneath them. Keep the wider city view when safe.
        if (points.some(point => {
            const p = screen(point);
            return p.x < 64 && p.y < 147;
        })) {
            scale = fitted(44);
            center = { ...middle, x: middle.x - 22 / scale };
        }
        refresh();
    }

    function zoom(factor: number, anchor?: Point) {
        // Keep the chosen station on screen when using the zoom buttons.
        anchor ??= hits.find(p => p.station === selected) ?? { x: width / 2, y: height / 2 };
        const next = clamp(scale * factor, Math.min(scale, minimum), maximum);
        center.x += (anchor.x - width / 2) * (1 / scale - 1 / next);
        center.y += (anchor.y - height / 2) * (1 / scale - 1 / next);
        scale = next;
        if (scale === minimum) fit(dots);
        refresh();
    }

    function draw() {
        frame = 0;
        if (!width || !height) return;
        const filtered = visible.length !== dots.length;
        ctx.setTransform(canvas.width / width, 0, 0, canvas.height / height, 0, 0);
        ctx.clearRect(0, 0, width, height);
        ctx.save();
        ctx.translate(width / 2, height / 2);
        ctx.scale(scale, scale);
        ctx.translate(-center.x, -center.y);
        ctx.fillStyle = paper;
        ctx.fill(land, 'evenodd');
        ctx.lineJoin = ctx.lineCap = 'round';
        ctx.globalAlpha = filtered ? .45 : 1;
        const weight = clamp(1.75 * Math.sqrt(scale), 1.45, 5.5);
        for (const { path, colors } of network) {
            ctx.lineWidth = weight / (scale * Math.sqrt(colors.length));
            colors.forEach((color, i) => {
                const offset = (i - (colors.length - 1) / 2) * ctx.lineWidth;
                ctx.strokeStyle = color;
                ctx.beginPath();
                for (const p of path) ctx.lineTo(p.x + p.dx * offset, p.y + p.dy * offset);
                ctx.stroke();
            });
        }
        ctx.restore();
        boxes.length = 0;
        boxes.push({ x: 0, y: 0, w: 59, h: 142 });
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
        const r = clamp(Math.sqrt(scale) * 1.35, 1, 4);
        for (const p of hits) {
            if (p.covered) circle(p, r + 1, ink, '#fff', .85);
            else circle(p, filtered ? r + 1 : r, '#fff', filtered ? ink : '#6e787d', filtered ? 1.4 : .7);
        }
        const chosen = hits.find(p => p.station.gtfs === selected?.gtfs);
        const current = hits.find(p => p.station === hover) ?? chosen;
        if (chosen) {
            circle(chosen, 7, yellow, ink, 1.5);
            circle(chosen, 2.5, chosen.covered ? ink : '#fff', ink, 1);
        }
        if (current) {
            if (current !== chosen) circle(current, 4, ink, '#fff', 1.5);
            const name = current.station.name;
            ctx.font = '700 13px ' + font;
            const y = current.y < 43 ? current.y + 12 : current.y - 39;
            const left = y < 142 ? 59 : 6;
            const w = Math.min(width - left - 6, ctx.measureText(name).width + 18);
            const x = clamp(current.x - w / 2, left, width - 6 - w);
            boxes.push({ x, y, w, h: 27, station: current.station });
            ctx.fillStyle = ink;
            ctx.fillRect(x, y, w, 27);
            ctx.fillStyle = '#fff';
            ctx.fillText(name, x + 9, y + 18, w - 18);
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
        if (scale > 1.15 || visible.length < 30) labels(current);
        zoomIn.disabled = scale >= maximum;
        zoomOut.disabled = scale <= minimum;
    }

    function available(x: number, y: number, w: number, h: number) {
        return x >= 2 && x + w <= width - 2 && y >= 2 && y + h <= height - 2 &&
            !boxes.some(b => x < b.x + b.w && x + w > b.x && y < b.y + b.h && y + h > b.y);
    }

    function labels(skip?: Dot) {
        ctx.font = '700 ' + (scale > 3 ? 12 : 11) + 'px ' + font;
        ctx.fillStyle = ink;
        ctx.strokeStyle = paper;
        ctx.lineWidth = 3;
        ctx.lineJoin = 'round';
        // Several lines can have separate platforms inside the same complex.
        // Name the complex once, with priority given to the selected platform.
        const named = new Set([skip?.station.complex]);
        for (let i = hits.length - 1; i >= 0; i--) {
            const p = hits[i];
            if (named.has(p.station.complex)) continue;
            const landmark = landmarks[p.station.gtfs];
            if (!landmark && visible.length > 30 && scale < (p.covered ? 2.7 : 4.5)) continue;
            const name = scale < 3.5 && landmark ? landmark : p.station.name;
            const w = ctx.measureText(name).width + 5;
            for (const x of [p.x + 6, p.x - 6 - w]) {
                const y = p.y - 9;
                if (!available(x, y, w, 18)) continue;
                if (hits.some(q => q.x >= x - 3 && q.x <= x + w + 3 && Math.abs(q.y - p.y) < 11)) continue;
                named.add(p.station.complex);
                boxes.push({ x, y, w, h: 18, station: p.station });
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

    const observer = new ResizeObserver(() => {
        width = canvas.clientWidth;
        height = canvas.clientHeight;
        if (!width || !height) return;
        const ratio = Math.min(window.devicePixelRatio, 3);
        canvas.width = width * ratio;
        canvas.height = height * ratio;
        fit(dots);
        minimum = scale;
        fit();
    });
    observer.observe(canvas);
    return {
        update(rows: SubwayStation[], station: SubwayStation | undefined, refit: boolean) {
            const ids = new Set(rows.map(s => s.gtfs));
            visible = dots.filter(p => ids.has(p.station.gtfs));
            selected = station;
            hover = undefined;
            if (refit) fit();
            else if (station) {
                const p = project(station, false);
                const { x, y } = screen(p);
                if (x < 10 || x > width - 10 || y < 10 || y > height - 10 || (x < 59 && y < 142)) center = p;
            }
            refresh();
        },
        destroy() {
            cancelAnimationFrame(frame);
            observer.disconnect();
            canvas.remove();
            controls.remove();
        },
    };
}
