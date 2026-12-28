import { type Point, rectangle } from '../../rendering/geometry.ts';
import { letterCuts } from '../ind-cuts.ts';
import { diagonalCuts, type Cut } from './letter-tools.ts';

// Custom names need letters absent from the photographed words. At
// these sizes, shrinking the three-course platform alphabet can hide
// whole pieces at a crossing. Work in stem widths, then cut each stem
// into one or two lanes. The Garden's square joints come after layout.
export function compactLetter(key: string, size: 5 | 6 | 9 | 12 | 'grid') {
    const grid = size === 'grid';
    const rows = grid ? 5 : size;
    const lanes = rows > 6 ? 2 : 1;
    const h = rows / lanes;
    const mid = h / 2;
    const { face, turn, box, glyph } = letterCuts();
    function at(x: number, y: number): Point { return [lanes * x, lanes * y]; }
    function block(x: number, y: number, w: number, height: number) {
        if (grid) face.push(rectangle(x, y, w, height));
        else box(x * lanes, y * lanes, w * lanes, height * lanes);
    }
    function band(...joints: Cut[]) {
        if (grid) {
            const outside = joints.map(([x, y]) => at(x, y));
            const inside = joints.map(([, , x, y]) => at(x, y));
            face.push([...outside, ...inside.reverse()]);
        } else {
            turn(lanes, ...joints.map(([x, y, a, b]): Cut => [x * lanes, y * lanes, a * lanes, b * lanes]));
        }
    }
    function line(start: Cut, end: Cut) {
        const { cut, steps } = diagonalCuts(start, end);
        const n = Math.max(1, steps * lanes);
        if (grid) band(start, end);
        else band(...Array.from({ length: n + 1 }, (_, i) => cut(i / n)));
    }

    function arc(x: number, y: number, rx: number, ry: number, from: number, to: number) {
        const turns = Math.PI * Math.abs(to - from) / 180;
        const n = Math.ceil(turns * (grid ? 4 : (rx + ry) * .5 * lanes));
        const joints: Cut[] = [];
        for (let i = 0; i <= n; i++) {
            const t = (from + (to - from) * i / n) * Math.PI / 180;
            const u = Math.cos(t), v = Math.sin(t);
            joints.push([x + rx * u, y + ry * v, x + (rx - 1) * u, y + (ry - 1) * v]);
        }
        band(...joints);
        return joints;
    }

    // Bring two curves to one point on the waist. The wedge inside
    // that joint is laid once, even in the middle of an eight.
    function bowl(direction: number, lower: boolean) {
        const x = (d: number) => 2 + direction * d;
        const y = (v: number) => lower ? h - v : v;
        const rx = lower ? 2 : 1.88;
        const ry = (mid + .5) / 2;
        const n = grid ? 6 : Math.ceil(2.6 * lanes);
        const joints: Cut[] = [];
        for (let i = 0; i <= 2 * n; i++) {
            const t = i * Math.PI / (2 * n);
            const u = Math.sin(t), v = Math.cos(t);
            joints.push([
                x(rx * u + (i > n ? .89 * (1 - u) : 0)), y(ry - (i > n ? mid - ry : ry) * v),
                x((rx - 1) * u), y(ry - (ry - 1) * v),
            ]);
        }
        band(...joints);
    }
    switch (key) {
        case 'B': case '8': case '3': {
            for (const side of key === '8' ? [-1, 1] : [1]) {
                bowl(side, false);
                bowl(side, true);
                face.push([at(2, mid - .5), at(2 + side * .89, mid), at(2, mid + .5)]);
            }
            if (key === 'B') {
                block(0, 0, 1, h);
                for (const y of [0, mid - .5, h - 1]) block(1, y, 1, 1);
            } else if (key === '3') {
                block(1.32, mid - .5, .68, 1);
                for (const bottom of [false, true]) {
                    const y = (d: number) => bottom ? h - d : d;
                    band([2, y(0), 2, y(1)], [1.09, y(.09), 1.4, y(1.1)], [.24, y(.65), .91, y(1.41)]);
                }
            }
            return glyph(4 * lanes);
        }
        case '2': {
            const r = mid * .64;
            const top = arc(2, r, 1.89, r, 206, 360);
            band(top[top.length - 1], [3.7, r + .73, 2.75, r + .35],
                [3, h - 2.02, 2.12, h - 2.6], [2.15, h - 1.48, 1.24, h - 2.04],
                [1.39, h - 1.13, .46, h - 1.56], [1.17, h - 1, .05, h - 1]);
            block(.05, h - 1, 3.91, 1);
            return glyph(4 * lanes);
        }
        case '4': {
            const bar = h - 2;
            const stem = grid ? 3 : 2.66;
            const toe = grid ? 1 : .94;
            block(stem, 0, 1, h);
            block(0, bar, stem, 1);
            block(stem + 1, bar, toe, 1);
            line([stem, 0, stem, 1.69], [0, bar, 1.27, bar]);
            return glyph((stem + 1 + toe) * lanes);
        }
        case '5': {
            block(.45, 0, 3.25, 1);
            const r = (h - 1.69) / 2;
            line([.45, 1, 1.46, 1], [.19, 2.69, 1.34, 1.69]);
            face.push([at(.19, 2.69), at(1.34, 1.69), at(2, 1.69), at(2, 2.69)]);
            arc(2, h - r, 1.96, r, -90, 145);
            return glyph(4 * lanes);
        }
        case '7':
            block(0, 0, 4, 1);
            line([2.86, 1, 4, 1], [.5, h, 1.61, h]);
            return glyph(4 * lanes);
        case '6': case '9': {
            const r = (mid + .5) / 2;
            const y = h - r;
            arc(2, r, 2, r, 180, 307);
            block(0, r, 1, h - 2 * r);
            arc(2, y, 2, r, -90, 180);
            // End the upper-left quarter against the vertical stem.
            band([2, y - r, 2, y - r + 1], [1.42, y - r + .08, 1.6, y - .82 * (r - 1)],
                [1, y - r + .38, 1.23, y - .51 * (r - 1)], [1, y - .43 * r, 1, y]);
            if (key === '6') return glyph(4 * lanes);
            const inverted = face.map(shape => shape.map(([x, v]): Point => [4 * lanes - x, rows - v]));
            return { face: inverted, width: 4 * lanes };
        }
        case 'A': {
            if (rows !== 6) return;
            for (const side of [-1, 1]) {
                const x = (d: number) => 2.5 + side * d;
                line([x(.27), 0, 2.5, 2], [x(2.5), 6, x(1.42), 6]);
                face.push([at(2.5, 3.8), at(x(1.8 * 1.42 / 4), 3.8), at(x(2.8 * 1.42 / 4), 4.8), at(2.5, 4.8)]);
            }
            face.push([at(2.23, 0), at(2.77, 0), at(2.5, 2)]);
            return glyph(5);
        }
        case 'R': {
            if (rows !== 6) return;
            block(0, 0, 1, 6);
            for (const y of [0, 3]) block(1, y, 1, 1);
            const curve = arc(2, 2, 2, 2, -90, 90);
            const [x, y] = curve[curve.length - 2];
            line([2, 4, x, y], [3.14, 6, 4.49, 6]);
            return glyph(4.49);
        }
        case 'U': case 'J': {
            const width = !grid && key === 'J' ? 3.5 : 4;
            const r = width / 2;
            block(width - 1, 0, 1, h - r);
            if (key === 'U') block(0, 0, 1, h - r);
            arc(r, h - r, r, r, 0, key === 'U' ? 180 : 166);
            return glyph(width * lanes);
        }
        case 'G':
            arc(2, 2, 2, 2, 180, 330);
            block(0, 2, 1, h - 4);
            arc(2, h - 2, 2, 2, 0, 180);
            block(2.16, h - 3, 1.84, 1);
            return glyph(4 * lanes);
        case 'Z':
            for (const y of [0, h - 1]) block(0, y, 4, 1);
            line([2.72, 1, 4, 1], [0, h - 1, 1.28, h - 1]);
            return glyph(4 * lanes);
        case 'Q': {
            arc(2, 2, 2, 2, 180, 360);
            block(0, 2, 1, h - 4);
            block(3, 2, 1, h - 4);
            // The tail replaces the last sector of the lower bowl.
            const y = h - 2;
            const [join] = arc(2, y, 2, 2, 95, 180);
            band(join, [2.64, y + 1.94, 2.27, y + .94]);
            band([4, y, 3, y], [3.87, y + .8, 2.95, y + .26], [3.52, y + 1.34, 2.77, y + .6]);
            face.push([at(1.39, y), at(2.48, y), at(2.77, y + .6), at(2.27, y + .94)]);
            band([2.27, y + .94, 2.77, y + .6], [2.64, y + 1.94, 3.52, y + 1.34]);
            face.push([at(2.64, y + 1.94), at(3.52, y + 1.34), at(4.3, h), at(3.01, h)]);
            return glyph(4.3 * lanes);
        }
        case '&': {
            // Adapt the two loops of the platform ampersand to shorter
            // strokes. The two crossings are individual diamonds.
            const y = (v: number) => h * v / 5;
            const loop = (...cuts: Cut[]) => band(...cuts.map(([x, v, u, b]): Cut => [x, y(v), u, y(b)]));
            loop([.94, 2.16, 1.82, 1.84], [.51, 1.56, 1.52, 1.4], [.58, .72, 1.54, 1.07],
                [1.11, .18, 1.78, .87], [1.98, 0, 1.98, .82]);
            loop([1.98, 0, 1.98, .82], [2.78, .17, 2.29, .89], [3.26, .72, 2.42, 1.08],
                [3.3, 1.54, 2.37, 1.37], [2.54, 2.31, 1.82, 1.84]);
            face.push([at(.94, y(2.16)), at(1.82, y(1.84)), at(2.54, y(2.31)), at(1.76, y(2.84))]);
            loop([.94, 2.16, 1.76, 2.84], [.23, 2.84, 1.22, 3.18], [0, 3.67, 1.1, 3.56],
                [.34, 4.42, 1.32, 3.98], [1.11, 4.88, 1.81, 4.14], [1.96, 5, 2.26, 4.13],
                [2.77, 4.88, 2.61, 3.99], [3.34, 4.57, 2.77, 3.85]);
            loop([1.76, 2.84, 2.54, 2.31], [2.77, 3.85, 3.32, 3.17]);
            face.push([at(2.77, y(3.85)), at(3.32, y(3.17)), at(3.98, y(3.84)), at(3.34, y(4.57))]);
            loop([3.32, 3.17, 3.98, 3.84], [3.85, 2.37, 4.77, 2.56]);
            loop([3.98, 3.84, 3.34, 4.57], [5, 5, 3.76, 5]);
            return glyph(5 * lanes);
        }
        case 'ST': case 'TH': case 'ND': case 'RD': {
            const s = rows === 5 ? 5 / 6.5 : rows === 9 ? .76 : 1;
            const cap = (x: number, y: number, w: number, height: number) => block(x * s, y * s, w * s, height * s);
            cap(0, 3.62, 6.5, .87);
            if (key === 'TH') {
                cap(0, 0, 3, .88);
                cap(1.06, .88, .88, 2.12);
                for (const x of [3.5, 5.65]) cap(x, 0, .85, 3);
                cap(4.35, 1.06, 1.3, .88);
                return glyph(6.5 * s * lanes);
            }
            if (key === 'ST') {
                cap(3.5, 0, 3, .88);
                cap(4.56, .88, .88, 2.12);
                const top: Cut[] = [[2.8, .41, 2.25, 1], [1.82, 0, 1.68, .74], [.84, .08, 1.23, .77],
                    [.27, .49, 1, .9], [.22, 1.14, 1.15, 1.05], [.86, 1.67, 1.92, 1.25]];
                const bottom = top.map(([x, y, u, v]): Cut => [3 - u, 3 - v, 3 - x, 3 - y]).reverse();
                band(...top.concat(bottom).map(([x, y, u, v]): Cut => [x * s, y * s, u * s, v * s]));
                return glyph(6.5 * s * lanes);
            }
            cap(0, 0, .85, 3);
            if (key === 'ND') {
                cap(2.15, 0, .85, 3);
                line([.85 * s, 0, .85 * s, 1.52 * s], [2.15 * s, 1.48 * s, 2.15 * s, 3 * s]);
            } else {
                cap(.85, 0, .7, .78);
                cap(.85, 1.32, .7, .78);
                band([1.55 * s, 0, 1.55 * s, .78 * s], [2.42 * s, .31 * s, 1.81 * s, .84 * s],
                    [2.71 * s, 1.05 * s, 1.9 * s, 1.05 * s], [2.44 * s, 1.79 * s, 1.8 * s, 1.28 * s],
                    [1.55 * s, 2.1 * s, 1.55 * s, 1.32 * s]);
                line([1.37 * s, 2.1 * s, 2.28 * s, 1.9 * s], [2.12 * s, 3 * s, 3 * s, 3 * s]);
            }
            cap(3.5, 0, .85, 3);
            for (const y of [0, 2.15]) cap(4.35, y, .65, .85);
            const d = (x: number, y: number): Point => at((5 + x) * s, (1.5 + y) * s);
            for (let i = -3; i < 3; i++) {
                const point = (k: number, radius: number) => d(radius * Math.cos(k * Math.PI / 6), radius * Math.sin(k * Math.PI / 6));
                face.push([point(i, 1.5), point(i, .65), point(i + 1, .65), point(i + 1, 1.5)]);
            }
            return glyph(6.5 * s * lanes);
        }
        case 'X': case 'Y': {
            const fork = key === 'Y';
            const cx = grid ? 2 : 2.23;
            const cy = fork ? mid + .35 : mid;
            const rise = fork ? 1.05 : .96;
            for (const side of [-1, 1]) {
                const x = (d: number) => cx + side * d;
                line([x(cx), 0, x(cx - 1.2), 0], [x(.59), cy, cx, cy - rise]);
                if (!fork) line([x(cx), h, x(cx - 1.2), h], [x(.59), cy, cx, cy + rise]);
            }
            const center = [at(cx - .59, cy), at(cx, cy - rise), at(cx + .59, cy)];
            if (fork) block(cx - .5, cy, 1, h - cy);
            else center.push(at(cx, cy + rise));
            face.push(center);
            return glyph(cx * 2 * lanes);
        }
        case 'K': {
            block(0, 0, 1, h);
            const end = mid + .86;
            const width = grid ? 4 : 4.32;
            line([width - 1.3, 0, width, 0], [1, mid - .86, 1, end]);
            line([1, end, 1.86, end * (1 - .86 / (width - 1))], [width - 1.26, h, width, h]);
            return glyph(width * lanes);
        }
        case 'W': {
            const w = grid ? 5 : 5.86;
            const crown = w / 2;
            for (const side of [-1, 1]) {
                const x = (d: number) => crown + side * d;
                const toe = crown / 2;
                const center = h - 1.94;
                line([x(crown), 0, x(crown - 1.07), 0], [x(toe + .41), h, x(toe), center]);
                line([crown, mid * .78, x(.46), 0], [x(toe - .41), h, x(toe), center]);
                face.push([at(x(toe + .41), h), at(x(toe - .41), h), at(x(toe), center)]);
            }
            face.push([at(crown - .46, 0), at(crown + .46, 0), at(crown, mid * .78)]);
            return glyph(w * lanes);
        }
        case '-': {
            const width = grid ? 3 : 2.5;
            block(0, mid - .5, width, 1);
            return glyph(width * lanes);
        }
        case '·': case '!':
            if (key === '!') block(0, 0, 1, h - 1.75);
            block(0, key === '!' ? h - 1 : mid - .5, 1, 1);
            return glyph(lanes);
        case '/': {
            const width = grid ? 3 : 3.34;
            line([width - 1.17, 0, width, 0], [0, h, 1.17, h]);
            return glyph(width * lanes);
        }
        case ',': case "'": {
            const y = key === ',' ? h - 1.44 : 0;
            face.push([at(0, y), at(1, y), at(.35, y + 1.44), at(0, y + 1.44)]);
            return glyph(lanes);
        }
        case 'N':
            block(0, 0, 1, h);
            block(3, 0, 1, h);
            line([1, 0, 1, 2.15], [3, h - 2.15, 3, h]);
            return glyph(4 * lanes);
        case 'M':
            block(0, 0, 1, h);
            block(5, 0, 1, h);
            for (const x of [1, 5]) line([x, 0, x, 2.1], [3, 2.54, 3, 4.5]);
            return glyph(6 * lanes);
    }
}
