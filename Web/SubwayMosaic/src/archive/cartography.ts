import { beaches, between, coast, onDiagram, parks, positionAt, type Position } from './landscape.ts';
import { pitch, type Network, type Platform } from './network.ts';
import { railways } from './surroundings.ts';
import { toScreen, type View } from './projection.ts';
import type { Point } from './diagram.ts';

// Sampled from the print map rather than the colors on enamel signs.
// https://www.mta.info/map/5256
export const ink = '#1c1b1a';
export const font = '"Helvetica Neue", Helvetica, Arial, sans-serif';
const colors: Record<string, string> = {
    '123': '#e70b41', '456': '#009963', '7': '#af378b', ACE: '#007ec6',
    BDFM: '#f18402', G: '#73b030', JZ: '#a7752a', NQRW: '#ffd200', LS: '#969798',
};
const palette = new Map(Object.entries(colors).flatMap(([routes, color]) =>
    [...routes].map(key => [key, color] as const)));

export interface Box extends Point { w: number; h: number }
export interface Hit extends Box { stop: Platform }

export interface Frame extends View {
    width: number;
    height: number;
    mix: number;
    route: string;
    matches: Set<string>;
    selected?: Platform;
    hover?: Platform;
}

function shapes(rings: Position[][], t: number, closed = true) {
    const path = new Path2D();
    for (const ring of rings) {
        const start = positionAt(ring[0], t);
        path.moveTo(start.x, start.y);
        for (let i = 1; i < ring.length; i++) {
            const p = positionAt(ring[i], t);
            path.lineTo(p.x, p.y);
        }
        if (closed) path.closePath();
    }
    return path;
}

interface Ribbon { line: Path2D; limited?: Path2D }

function artwork(network: Network, t: number) {
    const routes = new Map<string, Ribbon>();
    for (const { route, path, limited } of network.tracks) {
        const key = route[0];
        const ribbon = routes.get(key) ?? { line: new Path2D() };
        const line = limited ? ribbon.limited ??= new Path2D() : ribbon.line;
        const start = positionAt(path[0], t);
        line.moveTo(start.x, start.y);
        for (let i = 1; i < path.length; i++) {
            const point = positionAt(path[i], t);
            line.lineTo(point.x, point.y);
        }
        routes.set(key, ribbon);
    }
    return {
        land: shapes(coast, t), parks: shapes(parks, t), beaches: shapes(beaches, t),
        railways: shapes(railways, t, false), routes,
    };
}

const districts: [string, number, number, number, number, number][] = [
    ['Manhattan', 139, 222, 239, 167, 12], ['The Bronx', 121, 2, 335, 72, 14],
    ['Queens', 430, 276, 356, 189, 15], ['Brooklyn', 498, 578, 277, 321, 15],
    ['Staten Island', 96, 604, 99, 377, 12],
];

function clampSize(size: number, scale: number) {
    return Math.max(11 / scale, Math.min(size, 54 / scale));
}

function landscape(ctx: CanvasRenderingContext2D, data: ReturnType<typeof artwork>, frame: Frame, lane: number) {
    ctx.save();
    ctx.fillStyle = '#fff';
    ctx.fill(data.land, 'evenodd');
    ctx.clip(data.land, 'evenodd');
    ctx.fillStyle = '#f4f5d5';
    ctx.fill(data.parks);
    ctx.fillStyle = '#ffedc7';
    ctx.fill(data.beaches);
    ctx.restore();
    ctx.save();
    const ratio = lane * frame.scale;
    if (ratio >= 3.5) {
        ctx.strokeStyle = '#b7b7b7';
        ctx.lineWidth = lane * .28;
        ctx.stroke(data.railways);
        if (ratio >= 8) {
            ctx.strokeStyle = '#fff';
            ctx.lineWidth = lane * .15;
            ctx.stroke(data.railways);
        }
    }
    ctx.fillStyle = '#1c1b1a48';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    for (const [name, x, y, u, v, size] of districts) {
        const point = between(onDiagram(x, y), { x: u, y: v }, frame.mix);
        ctx.save();
        ctx.translate(point.x, point.y);
        if (name === 'Manhattan') ctx.rotate(-frame.mix * 1.065);
        ctx.font = '700 20px ' + font;
        const ratio = clampSize(size * .5 * (1 - frame.mix * .38), frame.scale) / 20;
        ctx.scale(ratio, ratio);
        ctx.fillText(name, 0, 0);
        ctx.restore();
    }
    ctx.restore();
}

function hatch(ctx: CanvasRenderingContext2D) {
    const tile = document.createElement('canvas');
    tile.width = tile.height = 16;
    const surface = tile.getContext('2d')!;
    surface.lineWidth = 5.6;
    surface.strokeStyle = '#fff';
    for (const x of [-16, 0, 16]) {
        surface.moveTo(x - 2, -2);
        surface.lineTo(x + 18, 18);
    }
    surface.stroke();
    return ctx.createPattern(tile, 'repeat')!;
}

function rails(ctx: CanvasRenderingContext2D, paths: Map<string, Ribbon>, width: number,
    filter: string, scale: number, stripes: CanvasPattern) {
    ctx.lineJoin = ctx.lineCap = 'round';
    // At small scales a subpixel pattern aliases into solid dark bands.
    const detail = width * scale > 6;
    if (detail) stripes.setTransform(new DOMMatrix().scale(Math.max(3 / scale, width * .33) / 16));
    const draw = (key: string) => {
        const { line, limited } = paths.get(key)!;
        ctx.strokeStyle = '#fff';
        ctx.lineWidth = Math.max(2 / scale, width * 1.08);
        if (limited) ctx.stroke(limited);
        ctx.stroke(line);
        ctx.strokeStyle = palette.get(key) ?? ink;
        ctx.lineWidth = Math.max(1.72 / scale, width * .91);
        ctx.stroke(line);
        if (limited) {
            ctx.stroke(limited);
            if (detail) {
                ctx.strokeStyle = stripes;
                ctx.stroke(limited);
            }
        }
    };
    // Draw continuous ribbons in order, including the white separation
    // where one service passes over another.
    if (filter) ctx.globalAlpha = .2;
    const order = 'SL7JZ123ACEBDNWQRFMG456';
    const routes = [...paths.keys()].sort((a, b) => order.indexOf(a) - order.indexOf(b));
    for (const route of routes) if (route !== filter) draw(route);
    ctx.globalAlpha = 1;
    if (filter) draw(filter);
}

function circle(ctx: CanvasRenderingContext2D, p: Point, radius: number, fill: string) {
    ctx.beginPath();
    ctx.arc(p.x, p.y, radius, 0, 2 * Math.PI);
    ctx.fillStyle = fill;
    ctx.fill();
}

function disc(ctx: CanvasRenderingContext2D, key: string, p: Point, r: number, color: string) {
    if (!key.endsWith('X')) return circle(ctx, p, r, color);
    const tip = r * 1.12;
    ctx.beginPath();
    ctx.moveTo(p.x, p.y - tip);
    ctx.lineTo(p.x + tip, p.y);
    ctx.lineTo(p.x, p.y + tip);
    ctx.lineTo(p.x - tip, p.y);
    ctx.closePath();
    ctx.fillStyle = color;
    ctx.fill();
}

// Keep route letters and station names upright. Offsets designed for one
// layout can cross other tracks in transit, so annotations fade together.
export function annotationOpacity(mix: number) {
    return Math.max(0, 1 - 6 * Math.min(mix, 1 - mix));
}

function letter(ctx: CanvasRenderingContext2D, key: string, point: Point, size: number, color: string) {
    // Scale a regular-sized glyph. Some engines snap text laid out
    // directly at one or two world units to whole pixels.
    ctx.save();
    ctx.translate(point.x, point.y);
    ctx.scale(size / 16, size / 16);
    ctx.fillStyle = color;
    ctx.fillText(key[0], 0, 5.5);
    ctx.restore();
}

function terminals(ctx: CanvasRenderingContext2D, network: Network, frame: Frame, width: number, hits: Hit[]) {
    const opacity = annotationOpacity(frame.mix);
    const ratio = width * frame.scale;
    const reserved: Box[] = [];
    if (!opacity || ratio < 1.45) return reserved;
    for (const bullet of network.bullets) {
        const { stop, route } = bullet;
        const point = positionAt(bullet, frame.mix);
        const { x, y } = toScreen(point, frame);
        if (x < -ratio || y < -ratio || x > frame.width + ratio || y > frame.height + ratio) continue;
        const active = frame.matches.has(stop.station.gtfs) && (!frame.route || frame.route === route[0]);
        const box = { x, y, w: 2.1 * ratio, h: 2.1 * ratio };
        reserved.push(box);
        if (active) hits.push({ ...box, stop });
        ctx.globalAlpha = !active && (frame.route || frame.matches.size > 8) ? opacity * .35 : opacity;
        disc(ctx, route, point, width * 1.069, '#fff');
        disc(ctx, route, point, width * .986, palette.get(route[0])!);
        if (ratio >= 4.2) letter(ctx, route, point, width * 1.56, 'NQRW'.includes(route) ? ink : '#fff');
    }
    ctx.globalAlpha = 1;
    return reserved;
}

function symbols(ctx: CanvasRenderingContext2D, network: Network, frame: Frame, width: number) {
    const { scale, mix, selected, matches } = frame;
    const hits: Hit[] = [];
    const rows: Platform[] = [];
    const filtered = matches.size !== network.platforms.size;
    const subdued = frame.route || matches.size > 8;
    const ratio = width * scale;
    const radius = Math.max(.95 / scale, width * .476);
    const margin = Math.max(12, ratio * 3);
    const visible = (p: Point) => Math.abs(p.x - frame.center.x) < (frame.width / 2 + margin) / scale &&
        Math.abs(p.y - frame.center.y) < (frame.height / 2 + margin) / scale;
    ctx.textAlign = 'center';
    ctx.font = '700 16px ' + font;
    const reserved = terminals(ctx, network, frame, width, hits);
    for (const { group, links } of network.groups) {
        if (!group.some(stop => visible(positionAt(stop, mix)))) continue;
        if (links.length && ratio > 2) {
            for (const thin of [true, false]) {
                if (!links.some(l => l.thin === thin)) continue;
                ctx.beginPath();
                for (const link of links) {
                    if (link.thin !== thin) continue;
                    const a = positionAt(link.a, mix), b = positionAt(link.b, mix);
                    ctx.moveTo(a.x, a.y);
                    ctx.lineTo(b.x, b.y);
                }
                ctx.strokeStyle = !subdued || group.some(p => matches.has(p.station.gtfs)) ? ink : '#999';
                ctx.lineWidth = width * (thin ? .14 : 1.28);
                ctx.stroke();
                if (!thin) {
                    ctx.strokeStyle = '#fff';
                    ctx.lineWidth = width * 1.09;
                    ctx.stroke();
                }
            }
        }
        // Use exactly the same symbols for painting and picking. After
        // zooming out a train group becomes a single central dot.
        const markers = [];
        for (const stop of group) {
            const active = matches.has(stop.station.gtfs);
            const routes = stop.stopping;
            const closed = !routes.length;
            if (closed && (!active || !filtered && ratio <= 5 && stop !== selected)) continue;
            if (!active && ratio < 2) continue;
            rows.push(stop);
            const color = active || !subdued ? ink : '#939393';
            const symbols = closed || ratio < 3
                ? [{ key: '', point: positionAt(stop, mix) }]
                : routes.map(key => ({ key, point: positionAt(stop.tracks[key], mix) }));
            markers.push({ stop, closed, symbols, color });
            if (active) {
                for (const { point } of symbols) {
                    hits.push({ ...toScreen(point, frame), w: ratio, h: ratio, stop });
                }
            }
            if (stop !== selected && stop !== frame.hover) continue;
            const r = Math.max(8 / scale, radius * 1.5);
            const fill = stop === selected ? '#fccc0a' : '#fff';
            if (symbols.length === 1) {
                circle(ctx, symbols[0].point, r + 1.5 / scale, ink);
                circle(ctx, symbols[0].point, r, fill);
            } else {
                ctx.beginPath();
                ctx.moveTo(symbols[0].point.x, symbols[0].point.y);
                for (const { point } of symbols) ctx.lineTo(point.x, point.y);
                ctx.lineWidth = 2 * r + 3 / scale;
                ctx.strokeStyle = ink;
                ctx.stroke();
                ctx.lineWidth = 2 * r;
                ctx.strokeStyle = fill;
                ctx.stroke();
            }
        }
        for (const { stop, symbols, color, closed } of markers) {
            for (const { key, point } of symbols) {
                const min = stop === selected ? 3.5 : filtered ? 2.3 : 1.22;
                const size = key ? radius : Math.max(radius, min / scale);
                disc(ctx, key, point, size, color);
                if (closed) circle(ctx, point, size * .74, '#fff');
                if (key && ratio >= 6.5) letter(ctx, key, point, width * .735, '#fff');
            }
        }
    }
    return { hits, rows, reserved, pitch: ratio };
}

export function cartography(ctx: CanvasRenderingContext2D, network: Network) {
    const endpoints = new Map<number, ReturnType<typeof artwork>>();
    const stripes = hatch(ctx);
    return (frame: Frame) => {
        const { width, height, center, scale, mix, route } = frame;
        const data = endpoints.get(mix) ?? artwork(network, mix);
        if (mix === 0 || mix === 1) endpoints.set(mix, data);
        const lane = Math.max(.72 / scale, pitch.diagram + (pitch.geographic - pitch.diagram) * mix);
        ctx.save();
        ctx.translate(width / 2, height / 2);
        ctx.scale(scale, scale);
        ctx.translate(-center.x, -center.y);
        landscape(ctx, data, frame, lane);
        rails(ctx, data.routes, lane, route, scale, stripes);
        const markers = symbols(ctx, network, frame, lane);
        ctx.restore();
        return markers;
    };
}
