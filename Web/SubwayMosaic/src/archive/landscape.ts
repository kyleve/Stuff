import { shore } from './shore.ts';
import type { Point } from './diagram.ts';

// Both layouts use the shoreline's local coordinates. Keep the scale of
// a city-wide view similar when reversing direction partway through a zoom.
export interface Position {
    diagram: Point;
    geographic: Point;
}

export function onDiagram(x: number, y: number): Point {
    return { x: 125 + x * .5, y: 15 + y * .5 };
}

export function between(a: Point, b: Point, t: number): Point {
    return { x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t };
}

export function positionAt(pair: Position, t: number) {
    return between(pair.diagram, pair.geographic, t);
}

// Pair a handful of landmarks along each shore with corners of the
// diagram. Each other vertex moves along that edge in coastline order.
// Indexes refer to the rings and vertices of the Census extract in shore.ts.
type Landmark = [vertex: number, x: number, y: number];
const contours: Record<number, Landmark[]> = {
    // New Jersey, including the Hudson shore.
    0: [[0, -250, -350], [15, 4, -350], [43, 4, 380], [72, -36, 420],
        [102, -36, 492], [150, -108, 420], [269, -160, 420], [289, -160, 824], [300, -250, 824]],
    // Long Island. Jamaica Bay separates the two ends of the Rockaway branch.
    1: [[0, 1150, -175], [36, 1150, 348], [48, 882, 348], [58, 620, 610],
        [63, 608, 610], [67, 608, 561], [84, 702, 467], [101, 702, 374], [120, 714, 350],
        // Pair the tip of Canarsie with the pier so the tidal inlets
        // don't sweep over its former stations in mid-transition.
        [149, 699, 350], [166, 699, 412], [186, 639, 412], [201, 576, 475], [211, 576, 568],
        [243, 576, 708], [303, 483, 801],
        [314, 318, 801], [335, 267, 750], [366, 267, 564], [395, 241, 538],
        [409, 241, 467], [421, 284, 424], [423, 284, 395], [426, 254, 365],
        [429, 254, 296], [453, 254, 296], [456, 254, 276], [466, 254, 214], [474, 303, 165],
        [485, 363, 165], [499, 430, 98], [533, 430, 98], [552, 432, 96], [595, 607, 96], [642, 878, -175]],
    // The Bronx and the east bank of the Harlem River.
    2: [[0, 852, -340], [166, 404, 108], [214, 348, 164], [226, 300, 164], [233, 283, 170], [245, 216, 170],
        [248, 166, 120], [253, 166, 108], [256, 117, 108], [260, 88, 79], [264, 88, 60],
        [268, 38, 60], [273, 38, -330]],
    // Raritan Bay and Staten Island.
    3: [[0, -260, 940], [10, -260, 862], [62, 243, 862], [69, 243, 940]],
    4: [[0, 182, 698], [18, 62, 818], [25, -80, 818], [34, -80, 730],
        [48, 95, 555], [53, 182, 555]],
    // Manhattan, from the Battery counterclockwise on screen.
    5: [[0, 184, 530], [6, 137, 530], [8, 24, 417], [30, 24, 138], [42, 24, 72],
        [48, 32, 64], [54, 80, 64], [58, 80, 93], [64, 101, 114],
        [65, 157, 114], [67, 157, 125], [70, 201, 169], [72, 214, 169],
        [76, 238, 193], [79, 238, 373], [83, 276, 411], [85, 276, 438]],
    // The western lobe of Jamaica Bay is a separate hole in Long Island.
    6: [[0, 584, 565], [11, 598, 565], [15, 637, 526], [20, 637, 446], [24, 584, 499]],
    // Broad Channel, Randall’s Island and Roosevelt Island.
    10: [[0, 675, 414], [6, 695, 414], [21, 695, 441], [29, 675, 441]],
    14: [[0, 266, 186], [6, 251, 201], [10, 238, 188], [15, 251, 175]],
    37: [[0, 243, 273], [2, 243, 215], [4, 250, 215], [7, 250, 273]],
};

const anchors: Record<number, [number, number]> = {
    18: [334, 167], 25: [614, 493], 31: [681, 409], 38: [646, 478],
    51: [139, 212], 55: [683, 420], 58: [461, 175], 59: [591, 562], 60: [151, 30], 71: [492, 192], 72: [635, 502],
    78: [627, 474], 81: [146, 232],
};

function coastline(path: string, index: number): Position[] {
    // The local extract consists entirely of M (absolute), l (relative)
    // coordinate pairs and z. The SVG number separator may be a minus sign.
    const values = path.match(/-?\d+(?:\.\d+)?/g)!.map(Number);
    const points: Point[] = [];
    for (let i = 0, x = 0, y = 0; i < values.length; i += 2) {
        points.push({ x: x += values[i], y: y += values[i + 1] });
    }
    const knots = contours[index];
    if (!knots) {
        // Keep the small islands and reservoirs near their parent features
        // as they contract. Otherwise they can cross a track mid-transition.
        const anchor = anchors[index];
        const point = anchor ? onDiagram(...anchor) : points[0];
        return points.map(geographic => ({ geographic, diagram: point }));
    }
    const result: Position[] = [];
    for (let i = 0; i < knots.length; i++) {
        const [start, x, y] = knots[i];
        const [end, u, v] = knots[i + 1] ?? [points.length, knots[0][1], knots[0][2]];
        const a = onDiagram(x, y), b = onDiagram(u, v);
        for (let j = start; j < end; j++) {
            result.push({ geographic: points[j], diagram: between(a, b, (j - start) / (end - start)) });
        }
    }
    return result;
}

export const coast = shore.split('M').slice(1).map(coastline);

function polygon(...pairs: [number, number, number, number][]): Position[] {
    return pairs.map(([x, y, u, v]) => ({ diagram: onDiagram(x, y), geographic: { x: u, y: v } }));
}

// Simplified outlines from NYC Parks, Parks Properties (enfh-gkve).
// https://data.cityofnewyork.us/City-Government/Parks-Properties/enfh-gkve
export const parks = [
    // Central Park and Riverside Park
    polygon([94, 254, 226.3, 181.8], [94, 194, 244.5, 149.9], [181, 194, 251.1, 153.4], [181, 254, 233.3, 185.6]),
    polygon([25, 206, 220.4, 168], [25, 139, 240, 134.3], [36, 128, 241.6, 132],
        [41, 128, 242.6, 134.4], [35, 156, 237, 145.3], [35, 206, 223.7, 169.5]),
    // Van Cortlandt, Bronx and Pelham Bay parks
    polygon([67, 37, 289.2, 63.4], [67, -30, 291.5, 38.7], [160, -30, 313.1, 47.1], [160, 10, 305.4, 62.8],
        [133, 37, 303, 67.1], [105, 37, 300.9, 66.7]),
    polygon([219, 54, 301.1, 85.3], [251, 54, 311, 78.7], [251, 90, 312.7, 99.1],
        [244, 97, 310.5, 106.1], [219, 97, 305.6, 107.2], [219, 72, 302, 102.1]),
    polygon([360, 22, 342.4, 92.5], [386, -4, 352.2, 60.8], [456, -4, 379.2, 70.2],
        [456, 32, 379.5, 95], [413, 75, 365.3, 104.5], [391, 53, 345.5, 104.1]),
    // Flushing Meadows and Forest Park
    polygon([469, 165, 323.5, 201.2], [490, 144, 325.1, 187.8], [508, 144, 336.5, 187.6],
        [538, 174, 340.1, 198.2], [538, 210, 344.7, 228.6], [514, 210, 339.3, 230.1]),
    polygon([493, 333, 312.1, 247.2], [516, 310, 326.9, 241.8], [582, 310, 337.7, 238.8],
        [582, 345, 336.5, 245.8], [550, 377, 330.3, 250.7], [536, 377, 312.6, 255.2]),
    // Prospect Park and the Battery
    polygon([325, 543, 228.5, 288.6], [343, 525, 235.3, 277.7], [352, 525, 236.2, 277.6],
        [365, 538, 241.2, 286.8], [365, 564, 241.3, 295.2], [357, 572, 234.5, 298.7],
        [353, 572, 233.9, 298.3], [325, 544, 228.5, 289.1]),
    polygon([107, 478, 200, 245.4], [122, 478, 201.9, 245.5], [143, 499, 203.2, 248.5],
        [130, 499, 201.3, 249.2], [107, 480, 199.4, 246.4]),
];

export const beaches = [
    polygon([456, 790, 210.9, 377.6], [549, 697, 247.5, 374.4], [557, 705, 247.7, 375.7],
        [509, 753, 230.6, 381.6], [478, 784, 215.8, 381.6], [464, 798, 211.2, 379.9]),
    polygon([632, 567, 364.2, 363.7], [696, 503, 381.9, 358.6], [760, 439, 406.5, 355.2],
        [766, 445, 412.1, 356.5], [707, 504, 402, 359.6], [638, 573, 364.6, 368.3]),
];
