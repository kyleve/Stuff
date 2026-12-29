import { random, type Glyph, type Point, type Polygon } from '../rendering/geometry.ts';

// A cross section joins the two edges of a pen stroke, in tile units.
// Following both edges lets each course widen and taper around a bowl.
type Section = [number, number, number, number];

function interpolate(a: number, b: number, t: number) {
    return a + (b - a) * t;
}

function between(a: Point, b: Point, t: number): Point {
    return [interpolate(a[0], b[0], t), interpolate(a[1], b[1], t)];
}

function distance(a: Point, b: Point) {
    return Math.hypot(a[0] - b[0], a[1] - b[1]);
}

function coursePoints(first: Point, last: Point, split: number): Point[] {
    return split ? [first, between(first, last, split), last] : [first, last];
}

function sectionAt(a: Section, b: Section, t: number): Section {
    return [
        interpolate(a[0], b[0], t), interpolate(a[1], b[1], t),
        interpolate(a[2], b[2], t), interpolate(a[3], b[3], t),
    ];
}

function cubic(a: Section, b: Section, c: Section, d: Section, t: number): Section {
    const mid = sectionAt(b, c, t);
    const left = sectionAt(sectionAt(a, b, t), mid, t);
    const right = sectionAt(mid, sectionAt(c, d, t), t);
    return sectionAt(left, right, t);
}

// Split the strip by arc length. The outer course around a curve needs
// more pieces than the inner one to avoid long, narrow fragments.
function tessellate(output: Polygon[], strip: Section[], pitch: number, rand: () => number, double: boolean) {
    const distances = [0];
    for (let i = 1; i < strip.length; i++) {
        const [a, b, c, d] = strip[i - 1];
        const [e, f, g, h] = strip[i];
        const length = (Math.hypot(e - a, f - b) + Math.hypot(g - c, h - d)) / 2;
        distances.push(distances[i - 1] + length);
    }
    const total = distances[distances.length - 1];
    const count = Math.max(1, Math.round(total / pitch));
    const split = () => double ? 0.475 + rand() * 0.05 : 0;
    const [x, y, u, v] = strip[0];
    let start = coursePoints([x, y], [u, v], split());
    let segment = 1;
    for (let i = 1; i <= count; i++) {
        const position = i === count ? total : total * (i + (rand() - 0.5) * 0.23) / count;
        while (segment < distances.length - 1 && distances[segment] < position) segment++;
        const length = distances[segment] - distances[segment - 1];
        const progress = length ? (position - distances[segment - 1]) / length : 1;
        const [a, b, c, d] = sectionAt(strip[segment - 1], strip[segment], progress);
        const end = coursePoints([a, b], [c, d], split());
        for (let j = 0; j < start.length - 1; j++) {
            const tile = [start[j], end[j], end[j + 1], start[j + 1]];
            if (distance(start[j], start[j + 1]) < 0.001) tile.pop();
            output.push(tile);
        }
        start = end;
    }
}

// A lettering model supplies both contours of a stroke. The cuts run
// across its face and continue in the field on either side.
export function letterCourses(ch: string, pitch: number, seed: number, cast = false) {
    const face: Polygon[] = [];
    const outline: Polygon[] = [];
    const rand = random(seed);
    function course(sections: Section[], double = false) {
        // A stroke on the moulded plaques is a continuous raised surface.
        // Follow the same curves without cutting them into small tesserae.
        if (cast) {
            const left = sections.map(([x, y]): Point => [x, y]);
            const right = sections.map(([, , x, y]): Point => [x, y]);
            face.push([...left, ...right.reverse()]);
            return;
        }
        tessellate(face, sections, pitch, rand, double);
        // One background-colored course follows each side of the lettering.
        for (const side of [0, 1]) {
            const border = sections.map(([a, b, c, d]): Section => {
                const width = Math.hypot(c - a, d - b) || 1;
                const dx = pitch * (c - a) / width;
                const dy = pitch * (d - b) / width;
                return side ? [c, d, c + dx, d + dy] : [a, b, a - dx, b - dy];
            });
            tessellate(outline, border, pitch, rand, false);
        }
    }

    function curve(start: Section, ...segments: [Section, Section, Section][]) {
        const strip = [start];
        for (const [i, [a, b, end]] of segments.entries()) {
            // Split the cast ampersand at the top loop. A single polygon
            // crosses itself, so the raster fill punches out the intersection.
            if (cast && ch === '&' && i === 2) {
                course(strip);
                strip.splice(0, strip.length - 1);
            }
            for (let j = 1; j <= 32; j++) strip.push(cubic(start, a, b, end, j / 32));
            start = end;
        }
        course(strip, true);
    }

    return { face, outline, course, curve };
}

// These early capitals take their proportions from the Columbia University
// and Columbus Circle tablets. The later flared serifs follow Prince Street.
export function classicGlyph(ch: string, early: boolean, seed: number, cast = false): Glyph {
    const pitch = early ? 1.25 : 1;
    const thick = early ? 2.5 : 2;
    const thin = early ? 2.5 : 1;

    const { face, outline, course, curve } = letterCourses(ch, pitch, seed, cast);

    function bar(x: number, y: number, right: number, weight = thin) {
        course([[x, y, x, y + weight], [right, y, right, y + weight]], weight > 1.55);
    }

    function vertical(x: number, y: number, bottom: number, weight = thick) {
        course([[x, y, x + weight, y], [x, bottom, x + weight, bottom]], weight > 1.55);
    }

    function caps(x: number, width: number, y: number, direction: number, sides = 'lr', slope = 0) {
        if (early) return;
        // The inside edge of a serif must follow the same slope as its stem.
        function serif(base: number, side: number) {
            const p = (a: number, b: number): Point =>
                [base + side * a + slope * direction * b, y + direction * b];
            face.push([p(0, 0), p(1.08, 0), p(1.08, 0.58), p(0.43, 0.95), p(0, 1.8)]);
            outline.push([p(1.08, 0.58), p(0.43, 0.95), p(0, 1.8), p(1, 1.9), p(1.7, 1.38)]);
        }
        if (sides.includes('l')) serif(x, -1);
        if (sides.includes('r')) serif(x + width, 1);
    }

    function stem(x: number, width = thick, top = 'lr', foot = 'lr', y = 0, bottom = 16) {
        vertical(x, y, bottom, width);
        caps(x, width, y, 1, top);
        caps(x, width, bottom, -1, foot);
    }

    function slant(x: number, y: number, endX: number, endY: number, width: number, ends = '') {
        const dx = endX - x;
        const dy = endY - y;
        const length = Math.hypot(dx, dy);
        const half = width / 2;
        const sx = half * dy * dy / (length * length);
        const sy = -half * dx * dy / (length * length);
        const k = Math.min(0.3, 1.3 / length);
        // Only the first and last cuts are horizontal. The rest sit normal to the stroke.
        course([
            [x - half, y, x + half, y],
            [x + k * dx - sx, y + k * dy - sy, x + k * dx + sx, y + k * dy + sy],
            [endX - k * dx - sx, endY - k * dy - sy, endX - k * dx + sx, endY - k * dy + sy],
            [endX - half, endY, endX + half, endY],
        ], width > 1.65);
        if (ends.includes('t')) caps(x - half, width, y, 1, 'lr', dx / dy);
        if (ends.includes('b')) caps(endX - half, width, endY, -1, 'lr', dx / dy);
    }

    function oval(x: number, y: number, rx: number, ry: number, start = 0, end = 2 * Math.PI) {
        // Leave room for both the counter and its contour on small numeral bowls.
        const weight = early ? Math.min(2.5, rx / 2) : 2;
        const hairline = early ? Math.min(2.5, ry / 2) : 1.18;
        const quarters = Math.max(1, Math.round((end - start) / (Math.PI / 2)));
        for (let i = 0; i < quarters; i++) {
            course(Array.from({ length: 33 }, (_, j): Section => {
                const angle = interpolate(start, end, (i + j / 32) / quarters);
                const cos = Math.cos(angle);
                const sin = Math.sin(angle);
                return [x + rx * cos, y + ry * sin, x + (rx - weight) * cos, y + (ry - hairline) * sin];
            }), true);
        }
    }

    function bowl(top: number, bottom: number, right: number) {
        const mid = (top + bottom) / 2;
        const base = early ? thick : 1.2;
        bar(1 + thick, top, 6);
        bar(1 + thick, bottom - base, 6, base);
        curve([6, top, 6, top + thin],
            [[right - 1.65, top, right - thick - 0.85, top + thin],
             [right, mid - 2, right - thick, mid - 1], [right, mid, right - thick, mid]],
            [[right, mid + 2.4, right - thick, mid + 1.2],
             [right - 1.7, bottom, right - thick - 1, bottom - base], [6, bottom, 6, bottom - base]]);
    }

    function flare(x: number, y: number, side: number, direction: number, len = 3) {
        course([[x, y, x - 0.56 * side, y + direction],
            [x + len * 0.5 * side, y + len * direction, x + (len * 0.5 - 1.02) * side, y + len * direction]]);
        face.push([[x - 0.56 * side, y + direction], [x - 2 * side, y + direction],
            [x + 0.48 * side, y + 2.57 * direction]]);
    }

    function openBowl() {
        if (early) {
            oval(6.4, 8, 6.4, 8.12, ch === 'G' ? 0 : 0.65, 2 * Math.PI - 0.65);
        } else {
            curve([11.6, 2.2, 10.73, 3.21],
                [[10.3, 0.65, 9.85, 1.95], [8.5, -0.12, 8.46, 1.14], [6.7, -0.12, 6.7, 1.14]],
                [[2.85, -0.12, 3.62, 1.14], [0, 3.32, 2.18, 4.28], [0, 8, 2.18, 8]],
                [[0, 12.82, 2.18, 11.7], [2.71, 16.13, 3.66, 14.83], [6.72, 16.13, 6.72, 14.83]],
                [[9.15, 16.13, 8.83, 14.83], [10.68, 14.85, 10.05, 13.89],
                 ch === 'G' ? [11.75, 14.23, 10.9, 13.1] : [12.12, 12.83, 11.1, 12.26]]);
            course([[11.6, 0, 10.32, 1.11], [11.85, 4.75, 11, 4.75]]);
        }
        if (ch === 'G' && early) {
            bar(7, 7.6, 12.8);
        } else if (ch === 'G') {
            bar(8.2, 8.7, 13);
            vertical(10, 9.7, 14.35);
        }
    }

    function arms() {
        stem(1, thick, ch === 'L' ? 'lr' : 'l', ch === 'F' ? 'lr' : 'l');
        if (ch !== 'L') {
            bar(1 + thick, 0, early ? 11.5 : 8.65);
            if (early) {
                bar(3.5, 6.75, 8.2);
            } else {
                flare(8.65, 0, 1, 1, 2.9);
                bar(3, 7.45, 7.5, 1.12);
                vertical(7.4, 6.18, 9.85, 0.75);
                face.push([[6.15, 7.45], [7.41, 6.26], [7.41, 7.45]]);
                face.push([[6.15, 8.57], [7.41, 9.77], [7.41, 8.57]]);
            }
        }
        if (ch !== 'F') {
            if (early) bar(3.5, 13.5, 11.5);
            else {
                bar(3, 14.84, 9.18, 1.16);
                flare(9.18, 16, 1, -1, 3.8);
            }
        }
    }

    switch (ch) {
        case 'B':
        case 'P':
        case 'R':
            stem(1, thick, 'l', ch === 'B' ? 'l' : 'lr');
            bowl(0, early ? 9 : 8, early ? 10.8 : 10);
            if (ch === 'B') bowl(early ? 6.5 : 7, 16, 11.2);
            if (ch === 'R') {
                if (early) {
                    curve([5.4, 9, 6.55, 6.6],
                        [[8.2, 9, 10.25, 6.95], [7.15, 16, 9.5, 13.5], [12, 16, 12, 13.5]]);
                } else {
                    curve([5.6, 7.85, 7.6, 7.85],
                        [[5.5, 13.28, 7.65, 12.5], [6.62, 16.23, 8.8, 14.08], [12, 16.1, 12, 14.68]]);
                }
            }
            break;
        case 'I':
            stem(1);
            break;
        case 'H':
            stem(1);
            stem(10);
            bar(1 + thick, early ? 6.75 : 7.35, 10, early ? 2.5 : 1.15);
            break;
        case 'N':
            stem(1, early ? thick : 1.4, 'l');
            stem(early ? 9.1 : 9.6, early ? thick : 1.4, 'lr', 'r');
            slant(2.25, 0, early ? 10.35 : 9.85, 16, early ? 2.6 : 2.33);
            break;
        case 'M':
            stem(1, early ? thick : 1.35, 'l');
            stem(13, thick, 'r');
            slant(2.4, 0, 8.04, early ? 11.5 : 15.95, early ? 2.63 : 2.1);
            slant(13.6, 0, 7.98, early ? 11.5 : 15.95, early ? 2.63 : 1.18);
            break;
        case 'O':
        case 'Q':
            oval(6.75, 8, 6.75, 8.12);
            if (ch === 'Q') {
                if (early) slant(7.4, 10.7, 12.8, 16.8, 2.85);
                else course([[6.24, 12.72, 6.68, 11.68], [8.5, 13.5, 9.2, 12.3],
                    [11.35, 16.55, 12, 15.42], [14, 16.8, 14, 15.8]]);
            }
            break;
        case 'C':
        case 'G':
            openBowl();
            break;
        case 'D':
            stem(1, thick, 'l', 'l');
            bar(1 + thick, 0, 5.65);
            bar(1 + thick, 16 - thin, 5.65);
            curve([5.65, 0, 5.65, thin],
                [[10, 0, 8.74, thin], [12.25, 3.42, 12.25 - thick, 4.04], [12.25, 8, 12.25 - thick, 8]],
                [[12.25, 12.6, 12.25 - thick, 12.23], [10, 16, 8.33, 16 - thin], [5.65, 16, 5.65, 16 - thin]]);
            break;
        case 'E':
        case 'F':
        case 'L':
            arms();
            break;
        case 'T':
            stem(6.5 - thick / 2, thick, '', 'lr', thin);
            if (early) bar(0.7, 0, 12.3);
            else {
                bar(1.48, 0, 11.52, 1.06);
                flare(1.48, 0, -1, 1);
                flare(11.52, 0, 1, 1);
            }
            break;
        case 'S':
            if (early) {
                curve([9.82, 2.13, 8.08, 4.03],
                    [[5.93, -1.82, 5.55, 1.65], [0.5, 0.1, 2.98, 2.28], [0.5, 4.19, 2.98, 4.21]],
                    [[0.5, 9.58, 2.98, 6.79], [7.84, 8.65, 10.38, 6.27], [7.84, 11.67, 10.38, 11.62]],
                    [[7.84, 13.98, 10.38, 16.07], [4.02, 14.38, 4.27, 17.96], [1.62, 11.69, 0, 13.64]]);
            } else {
                curve([7.73, 2.15, 6.78, 3.11],
                    [[7.04, 0.69, 6.16, 1.83], [5.77, -0.12, 5.42, 1.05], [4.06, -0.12, 4.06, 1.05]],
                    [[2, -0.12, 2.66, 1.05], [0.47, 1.36, 2.27, 1.97], [0.47, 3.56, 2.27, 3.31]],
                    [[0.47, 7.59, 2.27, 6.14], [6.52, 9.35, 8.44, 7.98], [6.52, 12.44, 8.44, 11.97]],
                    [[6.52, 13.92, 8.44, 14.18], [5.51, 14.94, 6.8, 16.13], [3.76, 14.94, 3.91, 16.13]],
                    [[2.4, 14.94, 2.06, 16.13], [1.77, 14.02, 0.86, 15.08], [0.79, 12.44, 0.18, 13.7]]);
                course([[7.72, 0, 6.63, 1.13], [7.99, 4.19, 7.21, 4.19]]);
                course([[0, 11.98, 0.84, 11.86], [0.72, 16.05, 1.85, 15.42]]);
            }
            break;
        case 'A':
            slant(7, 0, 1.6, 16, early ? 2.65 : 1.26, 'b');
            slant(7, 0, 11.9, 16, early ? 2.65 : 2.21, 'b');
            bar(3.82, early ? 8.9 : 9.25, 9.83, early ? 2.5 : 1.15);
            break;
        case 'V':
        case 'W':
            slant(2, 0, ch === 'V' ? 7 : 6, 16, early ? 2.62 : 2.19, 't');
            if (ch === 'V') slant(12.33, 0, 7, 16, early ? 2.62 : 1.3, 't');
            else {
                slant(9.5, 0, 6, 16, early ? 2.5 : 1.21);
                slant(9.5, 0, 13.34, 16, early ? 2.5 : 2.16, 't');
                slant(17.43, 0, 13.34, 16, early ? 2.5 : 1.22, 't');
            }
            break;
        case 'U':
            stem(1, thick, 'lr', '', 0, 10.6);
            stem(early ? 9.5 : 10.7, early ? thick : 1.32, 'lr', '', 0, 10.6);
            if (early) oval(6.5, 10.6, 5.5, 5.5, 0, Math.PI);
            else curve([1, 10.6, 3, 10.6],
                [[1, 14.43, 3, 13.56], [3.03, 16.14, 4.37, 14.87], [6.53, 16.14, 6.74, 14.87]],
                [[10, 16.14, 9.36, 14.87], [12.02, 14.02, 10.7, 13.04], [12.02, 10.6, 10.7, 10.6]]);
            break;
        case 'J':
            stem(5.5, thick, 'lr', '', 0, 11.55);
            if (early) oval(3.5, 11.55, 4.5, 4.5, 0, Math.PI - 0.24);
            else curve([7.5, 11.55, 5.5, 11.55],
                [[7.5, 14.41, 5.5, 14.06], [6.19, 16.09, 5, 14.95], [3.72, 16.09, 3.43, 14.95]],
                [[1.35, 16.09, 2.06, 14.95], [0, 14.75, 1.68, 14.03], [0, 12.68, 1.68, 12.68]]);
            break;
        case 'K':
            slant(10.43, 0, 2.61, 9.65, early ? 3.1 : 1.75, 't');
            slant(5.19, 6.43, 10.5, 16, early ? 2.86 : 2.45, 'b');
            stem(1);
            break;
        case 'X':
            slant(11.27, 0, 1.77, 16, early ? 2.9 : 1.57, 'tb');
            slant(2.17, 0, 10.82, 16, early ? 2.9 : 2.5, 'tb');
            break;
        case 'Y':
            slant(2.03, 0, 6.54, 9, early ? 2.82 : 2.34, 't');
            slant(11.32, 0, 6.45, 9, early ? 2.82 : 1.54, 't');
            stem(6.5 - thick / 2, thick, '', 'lr', 8.9);
            break;
        case 'Z':
            slant(9.89, 0, 1.13, 16, early ? 2.85 : 2.24);
            if (early) {
                bar(0, 0, 11.32);
                bar(-0.3, 13.5, 11);
            } else {
                bar(1.15, 0, 11, 1.18);
                bar(0, 14.81, 9.59, 1.19);
                flare(1.15, 0, -1, 1);
                flare(9.59, 16, 1, -1);
            }
            break;
        case ' ':
            if (!early && !cast) course([[0, 9.1, 0, 9.1], [3.67, 5.45, 5.92, 7.73]], true);
            return { width: 6.5, face, outline };
        case '-':
            bar(0, 7.8, 5, early ? thick : 1.46);
            break;
        case '·':
            vertical(0, 8 - thick / 2, 8 + thick / 2);
            break;
        case '.':
        case ',':
            vertical(0, 16 - thick, 16);
            if (ch === ',') slant(thick - 0.45, 15.7, 0.46, 17.45, 0.96);
            break;
        case '/':
            slant(7, 0, 0, 16, early ? 2.4 : 1.42);
            break;
        case "'":
            slant(1.14, 0, 0.58, 3.36, early ? thick : 1.23);
            break;
        case '!':
            course([[0, 0, 2.3, 0], [0.6, 11.8, 1.7, 11.8]], true);
            vertical(0.15, 14, 16);
            break;
        case '0':
            oval(5.25, 8, 5.25, 8.12);
            break;
        case '1':
            stem(2.17, thick, '', 'lr');
            if (early) course([[2.17, 0, 3.7, 1.92], [-0.95, 2.46, 0.57, 4.38]], true);
            else slant(3.15, 0, 0.55, 2.8, 1.68);
            break;
        case '2':
            curve([0.28, 4.28, 1.83, 4.28],
                [[0.28, 1.54, 1.83, 2.43], [1.89, -0.07, 2.69, thin], [4.76, -0.07, 4.6, thin]],
                [[7.52, -0.07, 6.39, thin], [7.13 + thick, 1.48, 7.11, 2.32], [7.13 + thick, 3.96, 7.11, 3.96]],
                [[7.13 + thick, 8.16, 7.11, 7.4], [3.28, 11.15, 1.24, 10.24], [early ? 2.5 : 1.51, 15.19, 0, 15.19]]);
            if (early) bar(0, 13.5, 9.5);
            else {
                bar(0, 14.24, 8.56, 1.76);
                flare(8.56, 16, 1, -1, 2.7);
            }
            break;
        case '3':
            oval(4.46, 4.08, 4.35, 4.08, -Math.PI + 0.16, Math.PI / 2);
            oval(4.58, 11.5, 4.9, 4.58, -Math.PI / 2, Math.PI - 0.24);
            bar(3.25, 6.96, 4.63, early ? 2.5 : 1.21);
            break;
        case '4':
            slant(7.42, 0, 0.73, 10.15, early ? 2.8 : 1.42);
            stem(6.6, thick, '', 'lr');
            bar(0, 10, 11, early ? 2.5 : 1.28);
            break;
        case '5':
            bar(1.21, 0, 9, early ? 2.5 : 1.75);
            course([[1.21, 0, early ? 3.71 : 2.52, 0], [0.86, 7.78, early ? 2.73 : 2.43, early ? 9.33 : 8.51]], early);
            oval(4.59, 10.97, 4.76, 5.14, -2.47, 2.92);
            break;
        case '6':
        case '9':
            oval(5, 10.95, 4.92, 5.14);
            curve([0.08, 10.95, thick, 10.95],
                [[-0.17, 3.73, thick, 4.95], [3.09, 0.03, 3.6, 1.61], [8.62, -0.11, 8.62, thin]]);
            break;
        case '7':
            bar(1.17, 0, 10, early ? 2.5 : 1.72);
            if (!early) flare(1.17, 0, -1, 1);
            slant(9, 1.63, 2.66, 16, early ? 2.62 : 2.06);
            break;
        case '8':
            oval(5, 4, 4.23, 4.12);
            oval(5, 11.46, 4.99, 4.63);
            break;
        case '&':
            curve([13.89, 16.03, 13.89, 14.51],
                [[10.5, 16.17, 11.97, 14.49], [2.52, 7.46, 4.52, 6.7], [2.52, 3.45, 4.52, 3.5]],
                [[2.52, -1.29, 4.52, 0.39], [10.11, -1.33, 8.7, 0.36], [10.11, 3.23, 8.7, 3.23]],
                [[10.11, 7.09, 8.7, 6.17], [2, 7.33, 0, 6.92], [2, 11.77, 0, 11.77]],
                [[2, 13.95, 0, 14.46], [3.64, 14.85, 2.18, 16.13], [5.61, 14.85, 5.61, 16.13]],
                [[8.71, 14.85, 9.48, 16.13], [10.76, 10.88, 12.24, 11.53], [11.15, 8.06, 12.56, 8.06]]);
            bar(9.96, 7.25, 14, 1);
            break;
        default:
            throw new RangeError('Unsupported mosaic letter ' + ch);
    }

    const xs = face.flatMap(tile => tile.map(point => point[0]));
    const left = Math.min(...xs);
    const right = Math.max(...xs);
    // The 9 uses the same pattern as a 6 turned upside down.
    const position = (tile: Polygon) => tile.map(([x, y]): Point =>
        ch === '9' ? [right - x, 16 - y] : [x - left, y]);
    return { width: right - left, face: face.map(position), outline: outline.map(position) };
}
