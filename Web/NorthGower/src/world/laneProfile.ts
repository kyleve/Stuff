import danbury from './data/danbury.json' with { type: 'json' };
import lines from './data/centreLines.json' with { type: 'json' };
import { fourth, prince, roger, type Highway } from './highways.ts';

type Run = { from: number; mode: string; first?: number; cycle?: number };
const runs = new Map<string, Run[]>(Object.entries(lines));

// A paint run is independent of the chord or road record under it.
// Phase is measured from the first visible dash. A full-period stroke
// is solid, while a zero-length stroke omits that member of the pair.
function pattern(road: Highway, s: number) {
    const run = runs.get(road.name)?.findLast(row => row.from <= s);
    const phase = run?.first ?? 0;
    const cycle = run?.cycle ?? 9;
    const dash = road.name === roger ? 3.2 : 3.1;
    const pair = (left: number, right: number) => ({ phase, cycle, left, right, spread: 0.122 });
    switch (run?.mode) {
        case undefined: return { phase, cycle, left: cycle, right: 0, spread: 0 };
        case 'off': return pair(0, 0);
        case 'both': return pair(cycle, cycle);
        case 'leftBroken': return pair(dash, cycle);
        case 'rightBroken': return pair(cycle, dash);
        case 'broken': return { phase, cycle, left: dash, right: 0, spread: 0 };
        default: throw new Error('Unknown line pattern on ' + road.name);
    }
}

// Offsets are measured from the same centreline as the map, positive
// to the right. Carry the first and last offset through breaks in paint.
function lateral(points: number[][], s: number) {
    const i = points.findIndex(([metres]) => s <= metres);
    if (i === -1) return points.at(-1)![1];
    if (i === 0) return points[0][1];
    const [start, a] = points[i - 1], [end, b] = points[i];
    return a + (b - a) * (s - start) / (end - start);
}

export function crossSection(road: Highway, s: number) {
    const { z } = road.at(s);
    const { phase, cycle, left, right, spread } = pattern(road, s);
    const edge = road.steps[0].part.road.width / 2 - 0.394;
    const section = {
        phase, cycle, left, right, yellowLeft: -spread, yellowRight: spread,
        whiteLeft: -edge, whiteRight: edge, showLeft: true, showRight: true,
        divider: 0, dividerPhase: 0,
        tracks: { left: -1.88, right: 1.88, turn: 0, strength: 0 },
    };
    // Edge lines disappear through the village. On Church the short
    // painted strip between the creek and school marks the west curb lane.
    if (road.name === 'Church Street' && z > 720 && z < 1330) {
        section.showRight = false;
        section.showLeft = z > 896 && z < 1210;
        section.whiteLeft = -3;
    } else if (road.name === fourth) {
        section.showLeft = z < 451 || z > 1200;
        section.showRight = z < 451 || z > 1180;
    } else if (road.name === roger && z > 613 && z < 816) {
        section.showLeft = section.showRight = false;
    } else if (road.name === prince && z < 70 && s < 1395) {
        section.showLeft = s >= 970.5 && (s <= 1176.5 || s >= 1196.5);
        section.showRight = s >= 978.5;
        if (s < 885) return section;
        const { tracks } = section;
        tracks.left = lateral(danbury.southbound, s);
        tracks.right = lateral(danbury.northbound, s);
        section.whiteLeft = lateral(danbury.westWhite, s);
        section.whiteRight = lateral(danbury.eastWhite, s);
        if (s < 1196.5) {
            const centre = lateral(danbury.centreline, s);
            section.yellowLeft = centre - spread;
            section.yellowRight = centre + spread;
        } else {
            section.yellowLeft = lateral(danbury.westHatch, s);
            section.yellowRight = lateral(danbury.eastHatch, s);
        }
        // Fewer vehicles use the turn lane. Fade the pair of tyre paths
        // as it narrows, keeping them together as the entrance flares.
        function pocket(width: number, distanceToStop: number) {
            tracks.turn = section.divider - Math.min(1.71, width / 2);
            tracks.strength = 0.57 * Math.max(0, Math.min(1, (width - 1.9) / 1.4, distanceToStop / 10));
        }
        // A negative phase gives the solid end of a turn lane.
        if (s >= 991.9 && s < 1176.5) {
            section.divider = lateral(danbury.northTurn, s);
            section.dividerPhase = s < 1144.3 ? 991.9 : -1;
            pocket(section.divider - section.yellowRight, 1176.5 - s);
        } else if (s >= 1195.9 && s <= 1267) {
            section.divider = lateral(danbury.southTurn, s);
            section.dividerPhase = s < 1217.3 ? -1 : 1219.5;
            pocket(section.divider - section.whiteLeft, s - 1195.9);
        }
    }
    return section;
}
