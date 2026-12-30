import type { Point } from './diagram.ts';
import { between, positionAt, type Position } from './landscape.ts';
import type { Platform } from './network.ts';

export type Layout = keyof Position;
export interface View { center: Point; scale: number }
export type Views = Record<Layout, View>;
export interface Camera { layout: Layout; framing: 'results' | 'city' | Views }

export function toScreen(point: Point, frame: View & { width: number; height: number }) {
    return {
        x: (point.x - frame.center.x) * frame.scale + frame.width / 2,
        y: (point.y - frame.center.y) * frame.scale + frame.height / 2,
    };
}

export const clamp = (n: number, low: number, high: number) => Math.max(low, Math.min(n, high));

export const coveredByControl = (p: Point, width: number, corner = 60) =>
    p.x < 64 && p.y < 193 || p.x > width - corner - 4 && p.y < 64;

function framing(points: Platform[], layout: Layout, width: number, height: number, corner: number, selected?: Platform): View {
    const xs = points.map(p => p[layout].x), ys = points.map(p => p[layout].y);
    const x = Math.min(...xs), y = Math.min(...ys);
    const right = Math.max(...xs), bottom = Math.max(...ys);
    const center = selected ? { ...selected[layout] } : { x: (x + right) / 2, y: (y + bottom) / 2 };
    const w = 2 * Math.max(right - center.x, center.x - x), h = 2 * Math.max(bottom - center.y, center.y - y);
    function fit(margin: number, top = 32): View {
        const scale = Math.min(Math.max(1, width - 2 * margin) / w,
            Math.max(1, height - top - 32) / h, layout === 'diagram' ? 9 : 28);
        return { center: { x: center.x, y: center.y - (top - 32) / (2 * scale) }, scale };
    }
    const overlaps = (view: View) => points.some(p =>
        coveredByControl(toScreen(p[layout], { ...view, width, height }), width, corner));
    const full = fit(28);
    if (!overlaps(full)) return full;
    const inset = fit(70);
    // A wide Explore nearby button can still obscure the northernmost
    // stop when height limits the zoom. Leave space above the results.
    return corner > 60 && overlaps(inset) ? fit(70, 72) : inset;
}

function interpolate(from: View, to: View, fraction: number): View {
    return {
        center: between(from.center, to.center, fraction),
        scale: 1 / ((1 - fraction) / from.scale + fraction / to.scale),
    };
}

export function blend(views: Views, mix: number): View {
    return interpolate(views.diagram, views.geographic, mix);
}

// When the system expands, both endpoints move with it. A simultaneous
// layout switch can still travel between the two fits at any instant.
export function refit(from: Views, to: Views) {
    return (fraction: number): Views => fraction === 1 ? to : {
        diagram: interpolate(from.diagram, to.diagram, fraction),
        geographic: interpolate(from.geographic, to.geographic, fraction),
    };
}

export function fitViews(points: Platform[], width: number, height: number, selected?: Platform, corner = 60): Views {
    // A tight search usually names a single complex. Keep the selected
    // platform centered in both projections, even as the others fan out.
    const focus = points.length <= 8 ? selected : undefined;
    return {
        diagram: framing(points, 'diagram', width, height, corner, focus),
        geographic: framing(points, 'geographic', width, height, corner, focus),
    };
}

// Manhattan has much more space on the diagram. Match a neighborhood's
// zoom by the spacing of the stations, and a city view by its bounds.
const neighborhood = { diagram: 6, geographic: 16 };
export function maxScale(t: number) {
    return 60 / (neighborhood.geographic / neighborhood.diagram * (1 - t) + t);
}

export function follow(view: View, anchor: Position, mix: number, city: Views): 'city' | Views {
    // A finger can still move after a pinch reaches the widest view.
    // Keep both layouts fitted to their own coast. Following a station
    // like Far Rockaway here would push the Bronx offscreen.
    const minimum = blend(city, mix).scale;
    if (view.scale <= minimum) return 'city';
    const wide = 1 / minimum;
    const close = (1 - mix) / neighborhood.diagram + mix / neighborhood.geographic;
    const span = 1 / view.scale;
    const fraction = clamp((span - close) / (wide - close), 0, 1);
    const point = positionAt(anchor, mix);
    function endpoint(key: Layout) {
        const extent = fraction / city[key].scale + (1 - fraction) / neighborhood[key];
        const scale = Math.max(1, close / span) / extent;
        // Center and visible extent interpolate linearly. Giving the anchor
        // the same pixel offset at both ends pins it throughout the motion.
        const ratio = view.scale / scale;
        return {
            center: {
                x: anchor[key].x + (view.center.x - point.x) * ratio,
                y: anchor[key].y + (view.center.y - point.y) * ratio,
            },
            scale,
        };
    }
    return { diagram: endpoint('diagram'), geographic: endpoint('geographic') };
}
