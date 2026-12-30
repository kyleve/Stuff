import { beaches, coast, parks, positionAt, type Position } from './landscape.ts';
import { pitch, type Network, type Platform } from './network.ts';
import { railways } from './surroundings.ts';
import { toScreen, type View } from './projection.ts';
import type { Point } from './diagram.ts';
import type { Opacity } from './history/transition.ts';

// Sampled from the print map rather than the colors on enamel signs.
// https://www.mta.info/map/5256
export const ink = '#1c1b1a';
export const font = 'Helvetica, "Helvetica Neue", Arial, sans-serif';
const colors: Record<string, string> = {
    '123': '#e70b41', '456': '#009963', '7': '#af378b', ACE: '#007ec6',
    BDFM: '#f18402', G: '#73b030', JZ: '#a7752a', NQRW: '#ffd200', LS: '#969798',
};
const palette = new Map(Object.entries(colors).flatMap(([routes, color]) =>
    [...routes].map(key => [key, color] as const)));

export interface Box extends Point { w: number; h: number }
export interface Hit extends Box { stop: Platform }

export interface Frame extends View {
    network: Network;
    opacity?: Opacity;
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

function routesAt(tracks: Network['tracks'], t: number) {
    const routes = new Map<string, Ribbon>();
    for (const { route, path, limited } of tracks) {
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
    return routes;
}

function surroundings(t: number) {
    return {
        land: shapes(coast, t), parks: shapes(parks, t), beaches: shapes(beaches, t),
        railways: shapes(railways, t, false),
    };
}

function landscape(ctx: CanvasRenderingContext2D, data: ReturnType<typeof surroundings>, frame: Frame, lane: number) {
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
    if (!frame.network.historical && ratio >= 3.5) {
        ctx.strokeStyle = '#b7b7b7';
        ctx.lineWidth = lane * .28;
        ctx.stroke(data.railways);
        if (ratio >= 8) {
            ctx.strokeStyle = '#fff';
            ctx.lineWidth = lane * .15;
            ctx.stroke(data.railways);
        }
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
    const opacity = ctx.globalAlpha;
    if (filter) ctx.globalAlpha = opacity * .2;
    const order = 'SL7JZ123ACEBDNWQRFMG456';
    const routes = [...paths.keys()].sort((a, b) => order.indexOf(a) - order.indexOf(b));
    for (const route of routes) if (route !== filter) draw(route);
    ctx.globalAlpha = opacity;
    if (filter && paths.has(filter)) draw(filter);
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
        ctx.globalAlpha = opacity * (active ? 1 : .35) * (frame.opacity?.platforms.get(stop) ?? 1);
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
    const marks: Hit[] = [];
    const rows: Platform[] = [];
    const filtered = matches.size !== network.platforms.size;
    const ratio = width * scale;
    const radius = Math.max(.95 / scale, width * .476);
    const highlightRadius = Math.max(8 / scale, radius * 1.5);
    const margin = Math.max(12, ratio * 3);
    const visible = (p: Point) => Math.abs(p.x - frame.center.x) < (frame.width / 2 + margin) / scale &&
        Math.abs(p.y - frame.center.y) < (frame.height / 2 + margin) / scale;
    ctx.textAlign = 'center';
    ctx.font = '700 16px ' + font;
    const reserved = terminals(ctx, network, frame, width, hits);
    // Retiring dots are paint only. They no longer get a name, a hit
    // target or an entry in the station list.
    for (const [stop, opacity] of frame.opacity?.platforms ?? []) {
        if (network.platforms.get(stop.station.gtfs) === stop) continue;
        ctx.globalAlpha = opacity;
        circle(ctx, positionAt(stop, mix), radius, ink);
    }
    for (const { group, links } of network.groups) {
        if (!group.some(stop => visible(positionAt(stop, mix)))) continue;
        ctx.globalAlpha = frame.opacity?.platforms.get(group[0]) ?? 1;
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
                ctx.strokeStyle = group.some(p => matches.has(p.station.gtfs)) ? ink : '#999';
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
            const closed = !network.historical && !routes.length;
            if (closed && (!active || !filtered && ratio <= 5 && stop !== selected)) continue;
            if (!active && ratio < 2) continue;
            rows.push(stop);
            const color = active ? ink : '#939393';
            const symbols = network.historical || closed || ratio < 3
                ? [{ key: '', point: positionAt(stop, mix) }]
                : routes.map(key => ({ key, point: positionAt(stop.tracks[key], mix) }));
            markers.push({ stop, closed, symbols, color });
            for (const { point } of symbols) {
                // Gray trains need room for their letters too. Only trains
                // in the results can receive taps.
                const mark = { ...toScreen(point, frame), w: ratio, h: ratio, stop };
                if (active) hits.push(mark);
                marks.push(mark);
            }
            if (stop !== selected && stop !== frame.hover) continue;
            const r = highlightRadius;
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
                const min = stop === selected ? 3.5 : filtered ? 2.3 : 1;
                const size = key ? radius : Math.max(radius, min / scale);
                disc(ctx, key, point, size, color);
                if (closed) circle(ctx, point, size * .74, '#fff');
                if (key && ratio >= 6.5) letter(ctx, key, point, width * .735, '#fff');
            }
        }
    }
    ctx.globalAlpha = 1;
    return { hits, rows, reserved, marks, pitch: ratio, highlightDiameter: 2 * highlightRadius * scale + 3 };
}

export type Symbols = ReturnType<typeof symbols>;

export function cartography(ctx: CanvasRenderingContext2D) {
    const endpoints = new Map<number, ReturnType<typeof surroundings>>();
    const routes = new Map<number, Map<string, Ribbon>>();
    let cached: Network | undefined;
    const stripes = hatch(ctx);
    return (frame: Frame) => {
        const { width, height, center, scale, mix, route, network, opacity } = frame;
        const data = endpoints.get(mix) ?? surroundings(mix);
        const endpoint = mix === 0 || mix === 1;
        if (endpoint) endpoints.set(mix, data);
        if (network !== cached) {
            routes.clear();
            cached = network;
        }
        const lane = Math.max(.72 / scale, pitch.diagram + (pitch.geographic - pitch.diagram) * mix);
        ctx.save();
        ctx.translate(width / 2, height / 2);
        ctx.scale(scale, scale);
        ctx.translate(-center.x, -center.y);
        landscape(ctx, data, frame, lane);
        if (opacity) {
            // Batch sections added or removed together. Established
            // tracks stay opaque even when a drag crosses multiple years.
            const steady = network.tracks.filter(track => !opacity.tracks.has(track));
            rails(ctx, routesAt(steady, mix), lane, route, scale, stripes);
            const layers = new Map<number, Network['tracks']>();
            for (const [track, alpha] of opacity.tracks) {
                const layer = layers.get(alpha) ?? [];
                layer.push(track);
                layers.set(alpha, layer);
            }
            for (const [alpha, layer] of layers) {
                ctx.globalAlpha = alpha;
                rails(ctx, routesAt(layer, mix), lane, route, scale, stripes);
            }
            ctx.globalAlpha = 1;
        } else {
            const paths = routes.get(mix) ?? routesAt(network.tracks, mix);
            if (endpoint) routes.set(mix, paths);
            rails(ctx, paths, lane, route, scale, stripes);
        }
        const markers = symbols(ctx, network, frame, lane);
        ctx.restore();
        return markers;
    };
}
