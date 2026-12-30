import { diagram, turns, type Point } from '../diagram.ts';
import { pairBends } from '../geometry.ts';
import { onDiagram, type Position } from '../landscape.ts';
import { onGeography, type Network, type Platform } from '../network.ts';
import { lines } from '../paths.ts';
import { traces } from '../traces.ts';
import { locations, retired } from './places.ts';
import { firstYear, running, sections, today, type DateMark } from './sections.ts';
import type { Stop } from '../index.ts';

// Most of the 1915–16 dates here are rebuilds along working subway
// corridors. Represent their predecessors at the corresponding stations
// on today's grid. See the stops on the pre-Dual Contracts BRT map.
// https://images.cf.nycsubway.org/images/maps/bmt_1912.pdf
export const rebuilt = new Set('M01 M04 M05 M06 M08 M11 M12 M13 M14 J24 J27 J28 J29 J30 J31'.split(' '));

function served({ gtfs, closed, year }: Stop, date: DateMark) {
    if (date === 'opening') return true;
    if (closed && date >= closed || date < year && !rebuilt.has(gtfs)) return false;
    if (gtfs === '138') return date < 2001 || date >= 2018;
    if (gtfs === 'R25') return date !== 2001 && (date < 2005 || date >= 2009);
    return true;
}

// The station inventory can predate the subway connection or miss an
// interruption. Find a year on the actual lines without building 122 maps.
export function nearestYear(stops: Stop[], year: number) {
    if (!stops.length) return;
    const candidates = new Map(stops.map(stop => [stop.gtfs, stop]));
    const routes = sections.flatMap(section => section.codes.flatMap(code => {
        const stop = candidates.get(code);
        return stop ? [{ section, stop }] : [];
    }));
    const matches = (date: number) => routes.some(({ section, stop }) => running(section, date) && served(stop, date));
    for (let gap = 0; gap <= today - firstYear; gap++) {
        for (const date of [year - gap, year + gap]) {
            if (date >= firstYear && date < today && matches(date)) return date;
        }
    }
}

// Center the single historical track across local and express lanes.
// Former stops sit on that centerline even after service skips them.
const centers: Record<string, Point> = {
    '91 St': { x: 66, y: 218 }, '18 St': { x: 200, y: 354 }, 'Worth St': { x: 200, y: 429 },
    G20: { x: 339, y: 245 }, G19: { x: 345, y: 239 }, G18: { x: 356, y: 228 },
    R30: { x: 323, y: 499 }, D26: { x: 413, y: 581 },
};

function center(code: string) {
    if (centers[code]) return centers[code];
    const former = locations.get(code);
    if (former) return former;
    const points = Object.values(diagram.get(code)!);
    const x = points.reduce((sum, p) => sum + p.x, 0) / points.length;
    const y = points.reduce((sum, p) => sum + p.y, 0) / points.length;
    return { x, y };
}

// The GTFS feed has neither the original 42 St curves nor the lost
// branches. These turns are approximations in the coordinates used by
// the two maps. Both projections still share every station endpoint.
const schematic: Record<string, [number, number][]> = {
    '632-901': [[200, 290]], '902-126': [[110, 290]],
    '420-South Ferry (loop)': [[198, 512]],
    'Q01-Myrtle': [[184, 430], [259, 430]],
    'M21-Myrtle': [[268, 439]],
    'G08-Fair': [[496, 198], [475, 177]],
    'G21-G22': [[299, 282]],
    'H12-H06': [[702, 458]],
};
const geographic: Record<string, [number, number][]> = {
    '632-901': [[229.5, 197.6]], '902-126': [[222.7, 193.4]],
    'G08-Fair': [[334.8, 226.2], [339.7, 221.2], [338.4, 217.5]],
    'Q01-Myrtle': traces['Q01-R30'],
    'M21-Myrtle': [[211.6, 232.4], [216.2, 231.4], [223.2, 242.9], [223.6, 251.7]],
    'H12-H06': [[358.9, 360.6], [359.6, 359.9], [362.3, 359.6]],
};

const project = ({ x, y }: Point) => onDiagram(x, y);
const point = ([x, y]: [number, number]) => ({ x, y });

export function railway(current: Network) {
    const sites = new Map<string, Platform>();
    const stations = [...current.platforms.values()].map(p => p.station).concat(retired);
    for (const station of stations) {
        const code = station.gtfs;
        const original = current.platforms.get(code);
        sites.set(code, {
            station, covered: original?.covered ?? false, stopping: [], tracks: {},
            diagram: project(center(code)), geographic: original?.geographic ?? onGeography(station),
        });
    }

    // Keep the feed's orientation for asymmetric turns. Sections can
    // describe an extension in either direction along the existing line.
    const edges = new Set(lines.flatMap(({ stops }) => stops.slice(1).map((code, i) => stops[i] + '-' + code)));
    function bends(start: string, end: string): Position[] {
        if (edges.has(end + '-' + start)) return bends(end, start).reverse();
        const a = sites.get(start)!, b = sites.get(end)!;
        const edge = start + '-' + end;
        const corners = schematic[edge]?.map(point) ?? turns(edge, center(start), center(end));
        const trace = geographic[edge] ?? traces[edge] ?? [];
        return pairBends([a.diagram, ...corners.map(project), b.diagram],
            [a.geographic, ...trace.map(point), b.geographic], () => 4);
    }

    const corridors = sections.map(section => {
        const { route, codes } = section;
        const path: Position[] = [];
        for (const [i, code] of codes.entries()) {
            if (i) path.push(...bends(codes[i - 1], code));
            path.push(sites.get(code)!);
        }
        return { section, track: { route, path, limited: false } };
    });

    // Geometry belongs to the corridor, not the year. Reuse the exact
    // scene between changes so a decade with no new tracks costs no paints.
    let previous = current;
    return (date: DateMark): Network => {
        if (date === today) return current;
        const platforms = new Map<string, Platform>();
        const tracks = [];
        for (const { section, track } of corridors) {
            if (!running(section, date)) continue;
            tracks.push(track);
            for (const code of section.codes) {
                const stop = sites.get(code)!;
                if (served(stop.station, date)) platforms.set(code, stop);
            }
        }
        if (previous.tracks.length === tracks.length && tracks.every((t, i) => previous.tracks[i] === t) &&
            previous.platforms.size === platforms.size && [...platforms.keys()].every(code => previous.platforms.has(code))) {
            return previous;
        }
        const groups = [...platforms.values()].map(stop => ({ group: [stop], links: [] }));
        previous = { platforms, tracks, groups, bullets: [], historical: true };
        return previous;
    };
}
