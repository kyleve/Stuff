import { rectangle, type Material, type PlaceTile, type Point } from '../rendering/geometry.ts';

// Repeat the frieze beyond the core panel when a wider crop exposes more
// wall. Only these outer courses disappear on a transparent export.
export function courses(left: number, right: number, height: number, tile: PlaceTile) {
    const bands: Material[] = [
        'field', 'field', 'ivory', 'rim', 'rim', 'rim', 'rim', 'ivory',
        'field', 'field', 'field', 'ivory', 'trim', 'trim',
    ];
    for (let x = left; x < right; x += 4) {
        const stagger = (x / 4) & 1;
        for (let y = 8 + stagger * 4; y < height - 8; y += 8) {
            tile(rectangle(x, y, 4, 8), 'porcelain');
        }
        for (let i = 0; i < bands.length; i++) {
            for (let k = 0; k < 4; k++) {
                tile(rectangle(x + k, i, 1, 1), bands[i]);
                if (i < 9) tile(rectangle(x + k, height - 1 - i, 1, 1), bands[i]);
            }
        }
    }
}

// The Broadway wall has no name tablet. Its central panel has five squares,
// with a rope of rosettes on each side. The lettering option reuses these
// same courses, turned across the top and bottom of an expanded field.
// https://commons.wikimedia.org/wiki/File:72nd_Street_IRT_Broadway_001.JPG
export function broadway(width: number, height: number, panel: boolean | 'ornament', tile: PlaceTile) {
    function fill(x: number, y: number, w: number, h: number, color: Material) {
        const across = Math.max(1, Math.round(w));
        const rows = Math.max(1, Math.round(h));
        for (let i = 0; i < across; i++) {
            for (let j = 0; j < rows; j++) {
                tile(rectangle(x + i * w / across, y + j * h / rows, w / across, h / rows), color);
            }
        }
    }

    function border(x: number, y: number, w: number, h: number, colors: Material[]) {
        for (const color of colors) {
            fill(x, y, w, 1, color);
            fill(x, y + h - 1, w, 1, color);
            fill(x, y + 1, 1, h - 2, color);
            fill(x + w - 1, y + 1, 1, h - 2, color);
            x++;
            y++;
            w -= 2;
            h -= 2;
        }
    }

    function rosette(x: number, y: number, size: number, petal: Material, center: Material) {
        const point = (i: number, radius: number): Point =>
            [x + size * radius * Math.cos(i * Math.PI / 5), y + size * radius * Math.sin(i * Math.PI / 5)];
        for (let i = 0; i < 10; i++) {
            tile([point(i, 0.38), point(i, 0.76), point(i + 0.5, 1), point(i + 1, 0.76), point(i + 1, 0.38)], petal, 1);
            tile([point(i, 0.38), point(i + 1, 0.38), [x, y]], center);
        }
    }

    function rope(x: number, y: number, length: number, horizontal = false) {
        const point = (u: number, v: number): Point => horizontal ? [x + u, y + v] : [x + v, y + u];
        const count = Math.max(1, Math.round(length / 13));
        const step = length / count;
        const twists = Math.round(step / 1.6);
        for (let i = 0; i < count * twists; i++) {
            const a = i * step / twists;
            const b = (i + 1) * step / twists;
            tile([point(a, -0.9), point(b, -0.9), point(b + 1, 0.9), point(a + 1, 0.9)], i % 2 ? 'ochre' : 'rim');
        }
        for (let i = 0; i <= count; i++) {
            const [cx, cy] = point(i * step, 0);
            rosette(cx, cy, 2.72, 'rim', 'umber');
        }
    }

    function pendant(x: number) {
        fill(x - 3.5, 1, 7, 19, 'rim');
        fill(x - 1.5, 20, 3, 6, 'rim');
        fill(x - 2.5, 2, 5, 8, 'trim');
        tile([[x, 2], [x + 2.5, 6], [x, 10], [x - 2.5, 6]], 'field');
        tile([[x, 3], [x + 0.8, 5], [x, 9], [x - 0.8, 5]], 'accent', 1);
        for (const side of [-1, 1]) {
            tile([[x, 7], [x + 1.1 * side, 5.6], [x + 1.8 * side, 6], [x + 1.5 * side, 7.2]], 'accent', 1);
        }
        rosette(x, 15, 2.8, 'ochre', 'outer');
        for (const y of [18, 21]) tile([[x, y], [x + 1, y + 1.5], [x, y + 3], [x - 1, y + 1.5]], 'outer');
    }

    if (panel) {
        const cx = width / 2;
        if (panel === true) {
            courses(0, width, height, tile);
            for (const side of [-1, 1]) pendant(cx + side * 66);
        }
        fill(cx - 30, 10, 60, 98, 'outer');
        border(cx - 30, 10, 60, 98, ['trim', 'trim']);
        fill(cx - 21, 17, 42, 88, 'rim');
        border(cx - 22, 16, 44, 90, ['ivory', 'trim', 'trim']);
        for (const side of [-1, 1]) {
            rope(cx + side * 25, 15, 88);
            for (const y of [23, 98]) rosette(cx + side * 15, y, 3.2, 'ochre', 'outer');
        }
        fill(cx - 10, 10, 20, 92, 'outer');
        border(cx - 11, 10, 22, 93, ['field', 'field', 'ivory', 'outer']);
        for (let i = 0; i < 5; i++) {
            const y = 14 + i * 18;
            fill(cx - 5, y + 2, 10, 9, 'trim');
            border(cx - 7, y, 14, 13, ['ivory', 'outer', 'accent', 'trim']);
            if (i === 4) break;
            fill(cx - 1, y + 13, 2, 5, 'accent');
            for (const side of [-1, 1]) {
                fill(cx + side * 2 - 0.5, y + 13, 1, 5, 'ivory');
                rosette(cx + side * 5, y + 15.5, 2.4, 'accent', 'outer');
            }
        }
        return;
    }

    fill(0, 0, width, height, 'field');
    border(0, 0, width, height, ['field', 'rim', 'rim', 'ivory', 'trim', 'outer', 'outer', 'outer',
        'outer', 'outer', 'outer', 'trim', 'ivory', 'rim', 'rim', 'rim', 'trim', 'field', 'accent']);
    for (const x of [8, width - 8]) rope(x, 8, height - 16);
    for (const y of [8, height - 8]) rope(8, y, width - 16, true);
    for (const x of [14, width - 14]) {
        for (const y of [14, height - 14]) rosette(x, y, 3.6, 'ochre', 'outer');
    }
}
