import { type Glyph, type Point, type Polygon, random, rectangle } from '../../rendering/geometry.ts';

// On the IND 23rd and 46th Street tablets the large letters stand fifteen
// squares tall. Three squares usually span a stroke, even as it bends.
export const indPitch = 16 / 15;

// A cut connects the two edges of a stroke. The cells between successive
// cuts share the same joints, including the wedges on the inside of a bend.
export type Cut = [number, number, number, number];

function across([x, y, u, v]: Cut, t: number): Point {
    return [x + (u - x) * t, y + (v - y) * t];
}

export function diagonalCuts(start: Cut, end: Cut) {
    const [x, y] = across(start, 0.5);
    const [u, v] = across(end, 0.5);
    const length = Math.hypot(u - x, v - y);
    // Keep the end cuts flush with the cap and baseline. Swing intermediate
    // cuts toward the normal so they run across rather than along the stroke.
    const skew = (cut: Cut) =>
        ((cut[2] - cut[0]) * (u - x) + (cut[3] - cut[1]) * (v - y)) / (2 * length * length);
    const cut = (t: number): Cut => {
        const limit = Math.min(t, 1 - t) * 0.65;
        const offset = Math.max(-limit, Math.min(limit, skew(start) * (1 - t) + skew(end) * t));
        return [
            start[0] + (end[0] - start[0]) * (t + offset),
            start[1] + (end[1] - start[1]) * (t + offset),
            start[2] + (end[2] - start[2]) * (t - offset),
            start[3] + (end[3] - start[3]) * (t - offset),
        ];
    };
    return { steps: Math.round(length), cut };
}

// On the inside of a tight turn the outer ends of two cuts can cross.
// Leave that sliver to the glass field beneath the lettering. A folded
// quadrilateral would produce two disconnected pieces with one paint ID.
function fitsSurround(shape: Polygon) {
    // Sloping strokes such as W can end on an oblique cut several
    // squares long. Stop the surround at the two-course field margin.
    if (shape.some(([, y]) => y < -2 || y > 17)) return false;
    const turns = shape.map(([x, y], i) => {
        const [a, b] = shape[(i + 1) % 4], [u, v] = shape[(i + 3) % 4];
        return (a - x) * (v - y) - (b - y) * (u - x);
    });
    return turns.every(cross => cross > .04) || turns.every(cross => cross < -.04);
}

// Each glyph owns its pieces and random sequence. Draw the same
// measured strokes as printed ink or as three courses of glass.
export function letterTools(seed: number, treatment: 'print' | 'outlined' | 'glass') {
    const pieces: Polygon[] = [];
    const surround: Polygon[] = [];
    const roll = random(seed);

    function finish(width: number): Glyph {
        const scale = (shape: Polygon): Polygon => shape.map(([x, y]) => [x * indPitch, y * indPitch]);
        return { width: width * indPitch, face: pieces.map(scale), outline: surround.map(scale) };
    }

    function block(x: number, y: number, width: number, height: number) {
        if (treatment === 'print') {
            pieces.push(rectangle(x, y, width, height));
            return;
        }
        for (let row = 0; row < height; row++) {
            for (let col = 0; col < width; col++) {
                pieces.push(rectangle(x + col, y + row, 1, 1));
            }
        }
    }

    function band(count: number, cut: (t: number) => Cut, lanes = 3) {
        // On black caption tiles each curved band is a single printed
        // stroke. Follow the same two edges without joints down the middle.
        if (treatment === 'print') {
            const sections = Math.max(6, 2 * count);
            const left: Point[] = [], right: Point[] = [];
            for (let i = 0; i <= sections; i++) {
                const [x, y, u, v] = cut(i / sections);
                left.push([x, y]);
                right.push([u, v]);
            }
            pieces.push([...left, ...right.reverse()]);
            return;
        }
        let previous = cut(0);
        for (let i = 1; i <= count; i++) {
            const next = cut(i === count ? 1 : (i + (roll() - 0.5) * 0.13) / count);
            bridge(previous, next, lanes);
            previous = next;
        }
    }

    // On the Concourse a row of dark pieces turns with each stroke.
    // Lay it under the face so tight counters stay open.
    // https://commons.wikimedia.org/wiki/File:IND_170th_Street_Mosaic.jpg
    function bridge(previous: Cut, next: Cut, lanes: number) {
        const border = treatment === 'outlined' ? 1 : 0;
        for (let j = -border; j < lanes + border; j++) {
            const a = j / lanes;
            const b = (j + 1) / lanes;
            const shape = [across(previous, a), across(next, a), across(next, b), across(previous, b)];
            if (j >= 0 && j < lanes) pieces.push(shape);
            else if (fitsSurround(shape)) surround.push(shape);
        }
    }

    function stroke(...cuts: Cut[]) {
        for (let i = 1; i < cuts.length; i++) bridge(cuts[i - 1], cuts[i], 3);
    }

    function diagonal(start: Cut, end: Cut, lanes = 3) {
        const { steps, cut } = diagonalCuts(start, end);
        band(steps, cut, lanes);
    }

    function arc(x: number, y: number, r: number, from: number, to: number, lanes = 3) {
        const radians = Math.PI / 180;
        const length = Math.abs(to - from) * radians * (r - lanes / 2);
        band(Math.round(length), t => {
            const angle = (from + (to - from) * t) * radians;
            const dx = Math.cos(angle);
            const dy = Math.sin(angle);
            return [x + r * dx, y + r * dy, x + (r - lanes) * dx, y + (r - lanes) * dy];
        }, lanes);
    }

    function bend(count: number, a: Cut, b: Cut, c: Cut, d: Cut, lanes = 3) {
        band(count, t => {
            const s = 1 - t;
            const v = (i: number) => s ** 3 * a[i] + 3 * s * s * t * b[i] + 3 * s * t * t * c[i] + t ** 3 * d[i];
            return [v(0), v(1), v(2), v(3)];
        }, lanes);
    }

    return { pieces, surround, finish, block, band, bridge, stroke, diagonal, arc, bend };
}

export type LetterTools = ReturnType<typeof letterTools>;
