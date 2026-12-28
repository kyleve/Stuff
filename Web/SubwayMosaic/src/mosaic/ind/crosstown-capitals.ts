import type { Point, Polygon } from '../../rendering/geometry.ts';
import { indGlyph } from '../ind.ts';
import { compactLetter } from './compact-letters.ts';
import { letterTools, type Cut } from './letter-tools.ts';

export type Height = 9 | 12 | 15;

// A three-tile upright survives the switch from a single 15-row name
// to the shorter capitals at Myrtle and Clinton. Only GRAND STREET
// goes down to two tiles. Keep all these cuts in units of one piece.
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Greenpoint_Avenue_Mosaic.jpg
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Myrtle-Willoughby_Avenues_Mosaic.jpg
export function crosstownCapital(key: string, h: Height, seed: number, narrow: boolean) {
    const { pieces, block, arc, diagonal, bend, band, bridge } = letterTools(seed, 'glass');
    const glyph = (width: number) => ({ width, face: pieces });
    const small = h === 9, tall = h === 15;
    const t = small ? 2 : 3;
    const width = small ? 7 : narrow && !tall ? 9 : 11;

    function upright(x = 0) { block(x, 0, t, h); }

    // Each of the three adjoining strokes ends in t pieces.
    // Share those cuts along all three edges of the infill.
    function wedge(origin: Point, a: Point, b: Point) {
        const at = (i: number, j: number): Point => [
            origin[0] + ((a[0] - origin[0]) * i + (b[0] - origin[0]) * j) / t,
            origin[1] + ((a[1] - origin[1]) * i + (b[1] - origin[1]) * j) / t,
        ];
        for (let i = 0; i < t; i++) {
            for (let j = 0; i + j < t; j++) {
                const piece = [at(i, j), at(i + 1, j)];
                if (i + j + 1 < t) piece.push(at(i + 1, j + 1));
                pieces.push([...piece, at(i, j + 1)]);
            }
        }
    }

    // At Broadway the B has a two-row opening over a four-row
    // one. The outer turns meet at the notch. The inner turns
    // land on opposite edges of a single three-row crossbar.
    function doubleBowl() {
        const stem = width - (small ? 3 : tall ? 5 : 4);
        const waist = tall ? 5 : small ? 3 : 4;
        const mid = waist + t / 2;
        // The inside of each turn runs a half-circle. Stop the
        // outside where it reaches the middle of the crossbar.
        const radius = (depth: number) => (depth + t / 2) / 2;
        const join = (depth: number) => Math.acos(1 - depth / radius(depth));
        const tip = (width - stem) * Math.sin(join(h - mid));
        upright();
        for (const y of [0, waist, h - t]) block(t, y, stem - t, t);
        for (const lower of [false, true]) {
            const depth = lower ? h - mid : mid;
            const end = join(depth);
            const rx = tip / Math.sin(end);
            const ry = radius(depth);
            const y = (v: number) => lower ? h - v : v;
            band(Math.round(end * (rx + ry - t) / 2), u => [
                stem + rx * Math.sin(u * end), y(ry - ry * Math.cos(u * end)),
                stem + (rx - t) * Math.sin(u * Math.PI), y(ry - (ry - t) * Math.cos(u * Math.PI)),
            ], t);
        }
        wedge([stem, waist + t], [stem, waist], [stem + tip, mid]);
        return glyph(width);
    }

    // The R in GREENPOINT has a flat right side. At BROADWAY the
    // bowl spans another column and the diagonal reaches farther out.
    function bowl(top: number, bottom: number, w: number) {
        const r = Math.min((bottom - top) / 2, t + 1);
        const stem = Math.round(w - r);
        for (const y of [top, bottom - t]) block(t, y, stem - t, t);
        const outer = w - stem;
        if (2 * r === bottom - top) {
            band(Math.round(Math.PI * (r - t / 2)), u => {
                const a = (u - .5) * Math.PI;
                const x = Math.cos(a), y = Math.sin(a);
                return [stem + outer * x, top + r + r * y, stem + (outer - t) * x, top + r + (r - t) * y];
            }, t);
        } else {
            arc(stem, top + r, r, -90, 0, t);
            block(w - t, top + r, t, bottom - top - 2 * r);
            arc(stem, bottom - r, r, 0, 90, t);
        }
    }

    // Start with the flat point of the A. As the strokes get wider
    // their end pieces interlock along one zigzag joint. Turn the
    // same construction upside down for V.
    // https://www.nycsubway.org/perl/show?149913
    function chevron(up: boolean) {
        const w = small ? 8 : tall ? 12 : up ? 11 : narrow ? 10 : 12;
        const mid = w / 2;
        const y = (v: number) => up ? v : h - v;
        const rise = small ? 4 : tall ? 7 : 6;
        const tip = .62;
        const slope = (mid - tip) / h;
        const foot = mid - t - .18;
        const gap = (v: number) => foot * (v - rise) / (h - rise);
        const peak: Polygon = [[mid - tip, y(0)], [mid + tip, y(0)]];
        for (const side of [1, -1]) {
            // Cut from the seam out to the edge, normal to the stroke.
            function joint(i: number): Cut {
                const inner = i === rise ? rise : i + .68 * (1 - i / rise);
                const offset = i === rise ? 0 : i % 2 ? -.22 : .22;
                const outer = (inner - (tip - side * offset) * slope) / (1 + slope * slope);
                return [mid + side * (tip + slope * outer), y(outer), mid + offset, y(inner)];
            }
            let cut = joint(0);
            if (side > 0) peak.push([cut[0], cut[1]], [cut[2], cut[3]]);
            else peak.push([cut[0], cut[1]]);
            for (let i = 1; i <= rise; i++) {
                const next = joint(i);
                const lanes = Math.min(t, Math.round(tip + slope * i));
                bridge(cut, next, lanes);
                cut = next;
            }
            diagonal(cut, [mid + side * mid, y(h), mid + side * foot, y(h)], t);
        }
        pieces.push(peak);
        if (up) {
            const base = h - (tall ? 2 : 1);
            band(4, u => [mid + (2 * u - 1) * gap(base - t), base - t, mid + (2 * u - 1) * gap(base), base], t);
        }
        return glyph(w);
    }

    function round() {
        const w = small ? (key === 'O' ? 8 : 7) : narrow && !tall ? 10 : 11;
        const r = w / 2;
        const top = small ? 3 : tall && key !== 'G' && key !== 'U' ? 5.5 : 5;
        const ry = top + (key === 'U' || small ? 0 : .33);
        const curve = (cy: number, from: number, to: number) => {
            const n = Math.round(Math.PI * (r + ry - t) * (to - from) / 360);
            band(n, u => {
                const a = (from + (to - from) * u) * Math.PI / 180;
                const x = Math.cos(a), y = Math.sin(a);
                return [r + r * x, cy + ry * y, r + (r - t) * x, cy + (ry - t) * y];
            }, t);
        };
        const open = key === 'C' || key === 'G';
        const start = key === 'U' ? 0 : top;
        if (start) curve(top, 180, open ? 328 : 360);
        block(0, start, t, h - top - start);
        if (!open) block(w - t, start, t, h - top - start);
        curve(h - top, key === 'C' ? 29 : 0, 180);
        if (key === 'G') block(w - 2 * t + 1, h - top - t, 2 * t - 1, t);
        return glyph(w);
    }

    switch (key) {
        case 'A': case 'V': return chevron(key === 'A');
        case 'B': return doubleBowl();
        case 'C': case 'G': case 'O': case 'U': return round();
        case 'D': case 'P': case 'R': {
            const w = key === 'D' ? (small ? 8 : 10) : narrow && tall && key === 'R' ? 10 : width;
            const waist = tall ? 10 : small ? 6 : 8;
            upright();
            bowl(0, key === 'D' ? h : waist, w);
            if (key === 'R') diagonal([t + .4, waist, 2 * t + .7, waist], [w - t, h, w + .55, h], t);
            return glyph(w);
        }
        case 'E': case 'F': case 'L': {
            const w = small ? 8 : narrow ? 9 : key === 'E' ? 11 : 10;
            upright();
            if (key !== 'L') {
                const shorter = key === 'E' && !(narrow && tall);
                block(t, 0, w - t - Number(shorter), t);
                // Both FLUSHING and FULTON leave two open rows
                // above the crossbar of F. The E leaves three.
                const y = key === 'F' && tall && !narrow ? 5 : Math.floor((h - t) / 2);
                block(t, y, (small ? 5 : narrow && !tall ? 6 : 7) - t, t);
            }
            if (key !== 'F') block(t, h - t, w - t, t);
            return glyph(w);
        }
        case 'H':
            upright();
            upright(width - t);
            block(t, Math.floor((h - t) / 2), width - 2 * t, t);
            return glyph(width);
        case 'N': {
            // At Greenpoint one column tapers into the diagonal at
            // either end, leaving two whole columns beside its tip.
            const span = 2 * t;
            for (const left of [true, false]) {
                const at = (x: number, y: number): Point => left ? [x, y] : [width - x, h - y];
                block(left ? 0 : width - t + 1, 0, t - 1, h);
                block(left ? t - 1 : width - t, left ? span : 0, 1, h - span);
                for (let j = 0; j < t; j++) {
                    const a = at(t - 1, 2 * j);
                    const end = at(t - 1 + (j + 1) / t, 2 * (j + 1));
                    const c = at(t - 1, 2 * (j + 1));
                    pieces.push(j ? [a, at(t - 1 + j / t, 2 * j), end, c] : [a, end, c]);
                }
            }
            diagonal([t, span, t - 1, 0], [width - t + 1, h, width - t, h - span], t);
            return glyph(width);
        }
        case 'I':
            upright();
            return glyph(t);
        case 'M': {
            const w = small ? 10 : narrow ? 12 : 13;
            upright();
            upright(w - t);
            for (const side of [-1, 1]) {
                const edge = w / 2 + side * (w / 2 - t);
                diagonal([edge, 0, edge, 1.8 * t], [w / 2, h - 1.8 * t, w / 2, h], t);
            }
            return glyph(w);
        }
        case 'S':
            if (!small && tall && !narrow) return standard('eighth');
            bend(8, [width - 1, 1.7, width - 2.8, 1.7 + .81 * t],
                [width * .55, -1.2, width * .57, t - .2], [.82, .03, t + .82, t], [.82, h * .28, t + .82, h * .28], t);
            bend(9, [.82, h * .28, t + .82, h * .28], [.82, h * .62, t + .82, h * .42],
                [width - 1 - t, h * .56, width - 1, h * .34], [width - 1 - t, h * .71, width - 1, h * .71], t);
            bend(8, [width - 1 - t, h * .71, width - 1, h * .71],
                [width - 1 - t, h - t, width - 1, h + .1], [width / 2, h - t + .7, width / 2, h + 1.6],
                [.67 * t, h - t - .93, .32, h - 1.95], t);
            return glyph(small ? 7 : 10);
        case 'T':
            block(0, 0, width, t);
            block((width - t) / 2, t, t, h - t);
            return glyph(width);
        case 'W': {
            // The central peak starts just two tiles wide. Change
            // the number of pieces across a stroke as the arms join,
            // sharing the sloped seam from the fork down to the foot.
            // https://commons.wikimedia.org/wiki/File:IND_Crosstown_Broadway_Mosaic.jpg
            const w = tall ? 16 : small ? 11 : 14;
            for (const side of [-1, 1]) {
                const x = (v: number) => w * (.5 + side * (.5 - v));
                const fork: Cut = [x(.127), .475 * h, x(.34), .4 * h];
                const heel: Cut = [x(.195), .72 * h, x(.32), .666 * h];
                diagonal([x(0), 0, x(.211), 0], fork, t);
                diagonal(fork, heel, 2);
                diagonal(heel, [x(.271), h, x(.302), h], 1);

                const tip: Cut = [x(.392), .181 * h, w / 2, .22 * h];
                const crotch: Cut = [x(.34), .4 * h, w / 2, .535 * h];
                const ankle: Cut = [x(.32), .666 * h, x(.441), .757 * h];
                diagonal([x(.437), 0, w / 2, 0], tip, 1);
                diagonal(tip, crotch, 2);
                diagonal(crotch, ankle, t);
                diagonal(ankle, [x(.302), h, x(.382), h], 2);
            }
            return glyph(w);
        }
        case 'Y': {
            const stem = (width - t) / 2;
            const y = Math.round(.6 * h);
            const fork: Point = [width / 2, y - 1.17 * t];
            diagonal([0, 0, t + .47, 0], [stem, y, ...fork], t);
            diagonal([width, 0, width - t - .47, 0], [stem + t, y, ...fork], t);
            wedge([stem + t, y], fork, [stem, y]);
            block(stem, y, t, h - y);
            return glyph(width);
        }
        case '-':
            block(0, Math.floor(h / 2) - 1, 4, 2);
            return glyph(4);
        case '.':
            block(0, h - 2, 2, 2);
            return glyph(2);
        case ' ': return glyph(small ? 12 : tall && !narrow ? 10 : 6);
        default: {
            // Borrow the Penn cuts for crossings and closed counters
            // absent from the platform names, such as X, Q, 8 and &.
            const size = small ? 9 : 12;
            const compact = compactLetter(key, size);
            return compact ? scale(compact, h / size) : standard('tablet');
        }
    }

    function standard(face: 'tablet' | 'eighth') {
        return scale(indGlyph(key, seed, face), h / 16);
    }

    function scale(g: { width: number; face: Polygon[] }, ratio: number) {
        return {
            width: g.width * ratio,
            face: g.face.map((p): Polygon => p.map(([x, y]) => [x * ratio, y * ratio])),
        };
    }
}
