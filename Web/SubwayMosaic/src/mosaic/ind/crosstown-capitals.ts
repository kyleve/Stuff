import type { Polygon } from '../../rendering/geometry.ts';
import { indGlyph } from '../ind.ts';
import { letterTools, type Cut } from './letter-tools.ts';

export type Height = 9 | 12 | 15;

// A three-tile upright survives the switch from a single 15-row name
// to the shorter capitals at Myrtle and Clinton. Only GRAND STREET
// goes down to two tiles. Keep all these cuts in units of one piece.
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Greenpoint_Avenue_Mosaic.jpg
// https://commons.wikimedia.org/wiki/File:IND_Crosstown_Myrtle-Willoughby_Avenues_Mosaic.jpg
export function crosstownCapital(key: string, h: Height, seed: number, narrow: boolean) {
    const { pieces, block, arc, diagonal, bend, band } = letterTools(seed, 'glass');
    const glyph = (width: number) => ({ width, face: pieces });
    const small = h === 9, tall = h === 15;
    const t = small ? 2 : 3;
    const width = small ? 7 : narrow && !tall ? 9 : 11;

    function upright(x = 0) { block(x, 0, t, h); }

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

    function chevron(up: boolean) {
        const w = small ? 8 : tall ? 12 : narrow && !up ? 10 : 11;
        const mid = w / 2;
        const y = (v: number) => up ? v : h - v;
        const inner = (v: number) => Math.max(0, (mid - t - .18) * (v / h - .424) / .576);
        for (const side of [-1, 1]) {
            band(h, u => {
                const outside = h * u;
                const inside = outside + (1 - u) * (t * .72 - u);
                return [mid + side * (.6 + (mid - .6) * u), y(outside), mid + side * inner(inside), y(inside)];
            }, t);
        }
        pieces.push([[mid - .6, y(0)], [mid + .6, y(0)], [mid, y(t * .72)]]);
        if (up) {
            const base = h - 2;
            band(4, u => [mid + (2 * u - 1) * inner(base - t), base - t, mid + (2 * u - 1) * inner(base), base], t);
        }
        return glyph(w);
    }

    function round() {
        const w = small ? (key === 'O' ? 8 : 7) : narrow && !tall ? 10 : 11;
        const r = w / 2;
        const top = small ? 3 : tall ? 5.5 : 5;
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
        if (key === 'G') block(w - 2 * t + 1, h - Math.ceil(top) - t + 1, 2 * t - 1, t);
        if (key === 'Q') diagonal([r - 1, h - 4, r + t - 1, h - 4], [w - t, h + 1, w, h + 1], t);
        return glyph(w);
    }

    switch (key) {
        case 'A': case 'V': return chevron(key === 'A');
        case 'B':
            upright();
            bowl(0, Math.floor((h + t) / 2), width - 1);
            bowl(Math.floor((h - t) / 2), h, width);
            return glyph(width);
        case 'C': case 'G': case 'O': case 'Q': case 'U': return round();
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
                block(t, Math.floor((h - t) / 2), (small ? 5 : narrow && !tall ? 6 : 7) - t, t);
            }
            if (key !== 'F') block(t, h - t, w - t, t);
            return glyph(w);
        }
        case 'H': case 'N':
            upright();
            upright(width - t);
            if (key === 'H') block(t, Math.floor((h - t) / 2), width - 2 * t, t);
            else diagonal([t - 1.2, t + .7, t - 1, 0], [width - t + 1, h, width - t + 1.2, h - t - .7], t);
            return glyph(width);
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
            const stem = (width - t) / 2, y = tall ? 9 : 7;
            diagonal([0, 0, t + .47, 0], [stem, y, stem + t, y], t);
            diagonal([width, 0, width - t - .47, 0], [stem + t, y, stem, y], t);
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
        default: return standard('tablet');
    }

    function standard(face: 'tablet' | 'eighth') {
        const g = indGlyph(key, seed, face);
        return {
            width: g.width * h / 16,
            face: g.face.map((p): Polygon => p.map(([x, y]) => [x * h / 16, y * h / 16])),
        };
    }
}
