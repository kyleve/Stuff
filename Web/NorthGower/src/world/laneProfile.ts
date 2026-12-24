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

export function crossSection(road: Highway, s: number) {
    const { z } = road.at(s);
    const { phase, cycle, left, right, spread } = pattern(road, s);
    const edge = road.steps[0].part.road.width / 2 - 0.394;
    const section = {
        phase, cycle, left, right, yellowLeft: -spread, yellowRight: spread,
        whiteLeft: -edge, whiteRight: edge, showLeft: true, showRight: true,
        divider: 0, dividerPhase: 0,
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
    } else if (road.name === prince && z < 70 && z > -411) {
        section.showLeft = section.showRight = false;
    }
    return section;
}
