import type { SubwayStation } from './inventory.ts';
import { corners, diagram, type Point } from './diagram.ts';
import { onDiagram, type Position } from './landscape.ts';
import { lines } from './paths.ts';
import { distance, normal, pairBends } from './geometry.ts';
import { traces } from './traces.ts';

export interface Platform extends Position {
    station: SubwayStation;
    covered: boolean;
    tracks: Record<string, Position>;
}

export const pitch = { diagram: 2, geographic: .48 };

function mean(points: Point[]) {
    const x = points.reduce((sum, p) => sum + p.x, 0) / points.length;
    const y = points.reduce((sum, p) => sum + p.y, 0) / points.length;
    return { x, y };
}

const project = (p: Point) => onDiagram(p.x, p.y);

function platform(station: SubwayStation, covered: boolean): Platform {
    const lanes = diagram.get(station.gtfs)!;
    const routes = station.routes.length ? station.routes : ['closed'];
    // Local projection in thousandths of a degree of latitude. Longitude
    // degrees are narrower at New York's latitude.
    const geographic = { x: (station.lon + 74.28) * 760, y: (40.95 - station.lat) * 1000 };
    const tracks: Record<string, Position> = {};
    for (const [key, p] of Object.entries(lanes)) tracks[key] = { diagram: project(p), geographic };
    return { station, covered, tracks, geographic, diagram: mean(routes.map(key => tracks[key].diagram)) };
}

// Rotate a platform's row of symbols with the line on the geographic
// layout. Through services and branches share the very same endpoint.
function spread(stops: Platform[], i: number) {
    const stop = stops[i];
    const before = stops[Math.max(0, i - 1)], after = stops[Math.min(stops.length - 1, i + 1)];
    const side = normal(before.diagram, after.diagram), geo = normal(before.geographic, after.geographic);
    const across = (p: Position) => p.diagram.x * side.x + p.diagram.y * side.y;
    const tracks = Object.values(stop.tracks).sort((a, b) => across(a) - across(b));
    for (const [j, lane] of tracks.entries()) {
        const offset = (j - (tracks.length - 1) / 2) * pitch.geographic;
        lane.geographic = { x: stop.geographic.x + offset * geo.x, y: stop.geographic.y + offset * geo.y };
    }
}

// Some platforms share identical coordinates, for example both levels
// of W 4 St. Separate their rows just enough to make each bullet legible
// and tappable. Move a row as a unit to preserve the parallel tracks.
function spacePlatforms(stops: Platform[]) {
    const rows = stops.map(p => ({
        center: p.geographic, tracks: Object.values(p.tracks), markers: p.station.routes.map(r => p.tracks[r]),
    }));
    const neighbors = rows.flatMap((a, i) => rows.slice(i + 1)
        .filter(b => Math.abs(a.center.x - b.center.x) < 3 && Math.abs(a.center.y - b.center.y) < 3)
        .map(b => ({ a, b })));
    const gap = pitch.geographic;
    for (let pass = 0; pass < 16; pass++) {
        let spaced = true;
        for (const { a, b } of neighbors) {
            for (const left of a.markers) {
                for (const right of b.markers) {
                    const p = left.geographic, q = right.geographic;
                    const length = distance(p, q);
                    if (length >= gap - .001) continue;
                    spaced = false;
                    const push = (gap - length) / (2 * (length || 1));
                    const dx = (length ? p.x - q.x : 1) * push, dy = (p.y - q.y) * push;
                    for (const track of a.tracks) {
                        track.geographic.x += dx;
                        track.geographic.y += dy;
                    }
                    for (const track of b.tracks) {
                        track.geographic.x -= dx;
                        track.geographic.y -= dy;
                    }
                }
            }
        }
        if (spaced) break;
    }
}

// The outside of a turn has to be wider than its inside or adjacent
// services will run together. Values are in lane widths, inside first.
const curves: Record<string, string[]> = {
    '120-227': ['32', '32'], '137-228': ['32'], '228-229': ['23'], '230-231': ['32', '23'],
    '231-232': ['32'], '218-219': ['25'], '423-420': ['54'], 'D13-D12': ['DB'],
    'D11-D10': ['BD'], 'A24-D14': ['DB'], 'A31-A32': ['ECA', 'ACE'], 'A36-A38': ['CA'],
    'A40-A41': ['AC'], 'A41-A42': ['CA'], 'D14-D15': ['BD'], 'D20-D21': ['FMDB'],
    'Q01-R30': ['QN'], 'F21-F22': ['GF'], 'G18-G19': ['MR'], 'M19-M20': ['ZJ'],
    'R08-R09': ['WN'], 'R13-R14': ['NWR'], 'R26-R27': ['WR'],
};

function bends(from: Platform, to: Platform, route: string): Position[] {
    const a = from.tracks[route], b = to.tracks[route];
    const start = from.station.gtfs, end = to.station.gtfs;
    const id = start + '-' + end;
    const waypoints = corners(start, end, route).map(project);
    const path = [from.geographic, ...(traces[id] ?? []).map(([x, y]) => ({ x, y })), to.geographic];

    // Follow the same side of each curve as the platform at either end.
    function offset(lane: Point, center: Point, side: Point) {
        return (lane.x - center.x) * side.x + (lane.y - center.y) * side.y;
    }
    const left = offset(a.geographic, path[0], normal(path[0], path[1]));
    const right = offset(b.geographic, path.at(-1)!, normal(path.at(-2)!, path.at(-1)!));
    const routePath = path.slice(1, -1).map((p, i) => {
        const side = normal(path[i], path[i + 2]);
        const shift = left + (right - left) * (i + 1) / (path.length - 1);
        return { x: p.x + side.x * shift, y: p.y + side.y * shift };
    });
    return pairBends([a.diagram, ...waypoints, b.diagram], [a.geographic, ...routePath, b.geographic], i => {
        const lane = curves[id]?.[i]?.indexOf(route) ?? -1;
        return lane < 0 ? 4 : (1.15 + lane) * pitch.diagram;
    });
}

// Long connections to another line read as passageways. Short transfers
// sit in one outlined bar. Keys are platforms, never station names.
const passages = new Set([
    'A27', '724', 'F11', 'R11', 'L01', 'L02', 'L10', 'M21', 'A36', 'R25', 'E01', '228',
    '142', 'R28', 'B16', 'S04', 'R09', 'G22', 'S01', 'F23', 'R33',
]);

export interface Link { a: Position; b: Position; thin: boolean }

// Connect the nearest symbols within each complex, keeping the same
// connections as they move. Never join stations on the strength of a name.
function connections(group: Platform[]) {
    const remaining = group.flatMap(p => p.station.routes.map(key => ({
        point: p.tracks[key], code: p.station.gtfs,
    })));
    if (remaining.length < 2) return [];
    const tree: Link[] = [];
    const joined = [remaining.pop()!];
    while (remaining.length) {
        let shortest = Infinity, closest = 0, source = joined[0];
        for (const a of joined) {
            for (const [i, b] of remaining.entries()) {
                const length = distance(a.point.diagram, b.point.diagram);
                if (length < shortest) {
                    source = a;
                    closest = i;
                    shortest = length;
                }
            }
        }
        const [target] = remaining.splice(closest, 1);
        const thin = group.length === 1 || passages.has(source.code) || passages.has(target.code);
        tree.push({ a: source.point, b: target.point, thin });
        joined.push(target);
    }
    return tree;
}

export function network(stations: SubwayStation[], covered: Set<string>) {
    const platforms = new Map<string, Platform>();
    const complexes = new Map<number, Platform[]>();
    for (const station of stations) {
        const p = platform(station, covered.has(station.gtfs));
        platforms.set(station.gtfs, p);
        const group = complexes.get(station.complex) ?? [];
        group.push(p);
        complexes.set(station.complex, group);
    }

    // Let the widest through track set the angle at a junction.
    const priority = lines.toSorted((a, b) => b.routes.length - a.routes.length || b.stops.length - a.stops.length);
    const aligned = new Set<Platform>();
    const segments = priority.map(line => ({ routes: line.routes, stops: line.stops.map(code => platforms.get(code)!) }));
    for (const { stops } of segments) {
        for (const [i, p] of stops.entries()) {
            if (!aligned.has(p)) spread(stops, i);
            aligned.add(p);
        }
    }
    spacePlatforms([...aligned]);
    const tracks = segments.flatMap(({ routes, stops }) => {
        return routes.map(route => {
            const path: Position[] = [];
            for (const [i, stop] of stops.entries()) {
                if (i) path.push(...bends(stops[i - 1], stop, route));
                path.push(stop.tracks[route]);
            }
            return { route, path };
        });
    });
    // Anchor the camera to the services that actually stop. A local
    // platform can be a full lane away from the geographic centerline.
    for (const stop of aligned) {
        stop.geographic = mean(stop.station.routes.map(key => stop.tracks[key].geographic));
    }

    // Two complexes have a T or L shaped passage through an intermediate
    // point that is not a platform. Move that elbow with its station.
    const groups = [...complexes.values()].map(group => {
        const links = connections(group);
        const has = (code: string) => group.some(p => p.station.gtfs === code);
        if (has('A38')) {
            const stem = platforms.get('A38')!.tracks.C;
            const middle = { diagram: onDiagram(208, 468), geographic: stem.geographic };
            for (const link of links) {
                if (link.a === stem && link.b !== platforms.get('A38')!.tracks.A) link.a = middle;
                if (link.b === stem && link.a !== platforms.get('A38')!.tracks.A) link.b = middle;
            }
            links.push({ a: middle, b: stem, thin: false });
        }
        if (has('E01')) {
            const end = platforms.get('E01')!.tracks.E;
            const elbow = { diagram: onDiagram(148, 480), geographic: end.geographic };
            const link = links.find(l => l.a === end && l.b === platforms.get('R25')!.tracks.R ||
                l.b === end && l.a === platforms.get('R25')!.tracks.R);
            if (link) {
                if (link.a === end) link.a = elbow;
                else link.b = elbow;
                links.push({ a: end, b: elbow, thin: true });
            }
        }
        return { group, links };
    });
    return { tracks, platforms, groups };
}

export type Network = ReturnType<typeof network>;
