import { rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { letterCuts } from '../ind-cuts.ts';
import { gridLetter } from '../ind.ts';
import { compactLetter } from './compact-letters.ts';
import { crosstownCapital } from './crosstown-capitals.ts';
import { cutColumns, cutSquares } from './grid.ts';
import { letterTools, type LetterTools } from './letter-tools.ts';

interface Letter {
    width: number;
    face: Polygon[];
}

function fit({ width, face }: Letter, from: number, height: number): Letter {
    const span = Math.round(width * height / from);
    if (height === from && width === span) return { width, face };
    return { width: span, face: face.map(p => p.map(([x, y]): Point => [x * span / width, y * height / from])) };
}

// On both Spring Street tablets the diagonal meets the inside edges of
// two square uprights. Even on the replacement it has its own joints.
// https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_006.jpg
function slopingN(t: number, h: number, { pieces, block, diagonal }: LetterTools) {
    const right = t + (h < 11 ? 4 : 5);
    const end = t === 3 ? 3.54 : 2;
    const weight = t === 3 ? 3.35 : 2.32;
    diagonal([end - weight, 0, end, 0], [right + t - end, h, right + t - end + weight, h], t);
    const run = right + t - end - (end - weight);
    function trim([x, y]: Point): Point {
        const edge = x < (t + right) / 2 ? t : right;
        // A cut grazing the stem ends at the joint. Continue the
        // diagonal to the stem instead of adding a sliver at its foot.
        const offset = edge - x;
        return Math.abs(offset) < .34 && y > 0 && y < h ? [edge, y + offset * h / run] : [x, y];
    }
    for (const piece of pieces.splice(0)) cutColumns(piece.map(trim), t, right, tile => pieces.push(tile));
    for (const x of [0, right]) block(x, 0, t, h);
    return { width: right + t, face: pieces };
}

// The shoulders of the P and R have a short upright between turns.
// At the foot of the R, each of the three strips meets the baseline.
// https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_002.jpg
function originalCuts(key: string, seed: number) {
    const tools = letterTools(seed, 'glass');
    const { pieces, block, bend, stroke, arc } = tools;
    const glyph = (width: number) => ({ width, face: pieces });
    switch (key) {
        case 'S':
            // The tight upper turn narrows to a point inside the S.
            // Follow the diagonal joints all the way to the lower bowl.
            bend(5, [9.35, 1.88, 7.26, 3.91], [8.24, .66, 6.65, 3.32],
                [6.86, 0, 6, 2.86], [5.12, 0, 5.12, 2.86]);
            bend(5, [5.12, 0, 5.12, 2.86], [2.82, 0, 4.86, 2.86],
                [1.59, 1.4, 4.59, 2.98], [1.59, 2.92, 4.59, 3.15]);
            stroke([1.59, 2.92, 4.59, 3.15], [1.74, 3.86, 4.67, 3.35], [2.28, 4.83, 4.85, 3.54],
                [2.93, 5.59, 5.38, 4.04], [3.61, 6.23, 6.07, 4.7], [4.27, 6.89, 6.73, 5.33],
                [4.96, 7.58, 7.42, 6.02], [5.68, 8.28, 8.1, 6.68], [6.42, 8.94, 8.8, 7.39]);
            bend(3, [6.42, 8.94, 8.8, 7.39], [6.94, 9.4, 9.73, 8.32],
                [7.04, 9.79, 10.04, 9.06], [7.04, 10.24, 10.04, 10.24]);
            bend(6, [7.04, 10.24, 10.04, 10.24], [7.04, 11.08, 10.04, 12.51],
                [6.11, 11.28, 8.3, 14], [5.04, 11.28, 5.04, 14]);
            bend(6, [5.04, 11.28, 5.04, 14], [4, 11.28, 2.91, 14],
                [3.36, 10.91, .94, 13.16], [2.84, 10.2, .25, 11.47]);
            return glyph(10);
        case 'P': case 'R':
            block(0, 0, 3, 14);
            for (const y of [0, 7]) block(3, y, 3, 3);
            arc(6, 4, 4, -90, 0);
            block(7, 4, 3, 2);
            arc(6, 6, 4, 0, 90);
            if (key === 'R') {
                stroke([4.06, 10, 7.53, 9.7], [4.5, 10.68, 8.14, 10.54],
                    [5.11, 11.56, 8.74, 11.38], [5.71, 12.4, 9.33, 12.2],
                    [6.33, 13.27, 9.95, 13.11], [6.85, 14, 10.56, 14]);
            }
            return glyph(10);
        case 'I':
            block(0, 0, 3, 14);
            return glyph(3);
        case 'N': return slopingN(3, 14, tools);
        case 'G':
            arc(5, 5, 5, 180, 338);
            block(0, 5, 3, 5);
            arc(4, 10, 4, 90, 180);
            block(4, 11, 2, 3);
            arc(6, 10, 4, 0, 90);
            block(6, 6, 4, 3);
            block(7, 9, 3, 1);
            return glyph(10);
        case 'T':
            block(0, 0, 11, 3);
            block(4, 3, 3, 11);
            return glyph(11);
        case '.':
            block(0, 12, 2, 2);
            return glyph(2);
        case ' ': return glyph(9);
    }
}

export function springOriginal(key: string, seed: number, height: number) {
    // Other letters use the similar three-course strokes at Greenpoint.
    const cuts = originalCuts(key, seed);
    return cuts ? fit(cuts, 14, height) : fit(crosstownCapital(key, 15, seed, true), 15, height);
}

// At the closed Prince Street exit the grid runs through the curves.
// The inside corners of each bowl are single diagonal cuts.
// https://commons.wikimedia.org/wiki/File:Spring_Street_Station_Mosaic_Tile_006.jpg
type Leg = 'grid' | 'angled';

function replacementOutline(key: string, leg: Leg): Letter | undefined {
    const face: Polygon[] = [];
    switch (key) {
        case 'A': {
            const left: Polygon = [[0, 11], [4, 0], [5, 0], [5, 4], [4, 7], [5, 7], [5, 9], [3.27, 9], [2.56, 11]];
            return { width: 10, face: [left, left.map(([x, y]) => [10 - x, y])] };
        }
        case 'S': {
            const tip: Polygon = leg === 'angled' ? [[6, 1.14], [5, 2.46]] : [[6, .95], [4.79, 2.22]];
            face.push([...tip, [3, 1.5], [2.35, 2], [2.92, 3], [4.43, 3.96],
                [5.83, 5.12], [6.74, 6.11], [7, 6.85], [7, 8.06], [6.78, 9], [6, 10],
                [5.44, 10.45], [4.2, 11], [2.52, 11], [1.16, 10.6], [0, 9.77], [0, 8], [1.25, 8],
                [3.09, 8.71], [4, 8.71], [4.65, 8], [4.65, 7.14], [3.88, 6.35], [1, 4],
                [.25, 3.34], [0, 2.75], [0, 1.43], [.57, .68], [1.45, 0], [4.13, 0]]);
            return { width: 7, face };
        }
        case 'P': case 'R':
            face.push(rectangle(0, 0, 2, 11));
            if (leg === 'angled') {
                face.push([[2, 0], [5, 0], [6, 1], [7, 2], [7, 4.24], [6.79, 5.07], [6, 6],
                    [5.21, 6.7], [4.38, 7], [2, 7], [2, 5], [4, 5], [5, 4], [5, 3], [4, 2], [2, 2]]);
            } else {
                face.push([[2, 0], [4.25, 0], [5.15, .25], [6, 1],
                    [6.74, 2], [7, 2.95], [7, 4.1], [6.83, 5], [6, 6], [5.16, 6.7], [4.25, 7],
                    [2, 7], [2, 5], [4, 5], [5, 4.25], [5, 3], [4, 2], [2, 2]]);
                if (key === 'R') face.push([[2, 7], [4.38, 7], [7, 11], [5, 11]]);
            }
            return { width: 7, face };
        case 'G':
            face.push([[0, 2.4], [.34, 1.29], [1.2, .45], [2.12, 0], [4.35, 0], [5.32, .31],
                [6, 1], [7, 2], [7, 3], [4.72, 3], [4, 2.45], [3, 2.35], [2.35, 3],
                [2.35, 8.1], [2.97, 8.86], [4, 8.86], [4.63, 8.14], [4.63, 7], [4, 7],
                [4, 5], [7, 5], [7, 8.61], [6.69, 9.46], [6, 10.29], [4.95, 11],
                [1.98, 11], [.86, 10.29], [.22, 9.59], [0, 8.72]]);
            return { width: 7, face };
        case 'I': return { width: 2, face: [rectangle(0, 0, 2, 11)] };
        case 'T': return { width: 8, face: [rectangle(0, 0, 8, 2), rectangle(3, 2, 2, 9)] };
        case '.': return { width: 2, face: [rectangle(0, 9, 2, 2)] };
        case ' ': return { width: 11, face };
    }
}

function otherOutline(key: string, height: number) {
    const compact = compactLetter(key, 'grid');
    return compact ? fit(compact, 5, height) : gridLetter(key, height);
}

function replacementCapital(key: string, seed: number, height: number, leg: Leg) {
    if (key === 'N') return slopingN(2, height, letterTools(seed, 'glass'));
    const outline = replacementOutline(key, leg);
    const { width, face } = outline ? fit(outline, 11, height) : otherOutline(key, height);
    const pieces: Polygon[] = [];
    // Fit the outline before cutting. A smaller subtitle still shares
    // its joints with the field. Snap narrow strips in the resized
    // lettering back to the nearest course.
    const measured = outline && height === 11;
    for (const shape of face) cutSquares(shape, (tile, area) => {
        if (area > (measured ? .052 : .112)) pieces.push(tile);
    }, measured ? .03 : .21);
    if (key === 'R' && leg === 'angled') {
        // On the downtown platform two lanes turn with the leg. The
        // first and last joints meet the grid of the bowl and baseline.
        // https://commons.wikimedia.org/wiki/File:Spring_St_IND_td_(2018-11-07)_09.jpg
        const cuts = letterCuts();
        cuts.turn(2, [2, 7, 4.38, 7], [2.63, 7.91, 4.52, 7.19], [3.18, 8.79, 5.09, 8.05],
            [3.7, 9.58, 5.65, 8.9], [4.2, 10.39, 6.24, 9.8], [4.67, 11, 7, 11]);
        pieces.push(...fit(cuts.glyph(7), 11, height).face);
    }
    return { width, face: pieces };
}

export function springReplacement(leg: Leg) {
    return (key: string, seed: number, height: number) => replacementCapital(key, seed, height, leg);
}
