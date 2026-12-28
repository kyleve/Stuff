import { pairedCuts } from '../ind-cuts.ts';

// Penn shares the two sizes of the Amsterdam Avenue alphabet. Its
// raised TH is heavier and the smaller N still takes two full rows
// of glass across the diagonal.
// https://commons.wikimedia.org/wiki/File:34th_Street_Penn_Station_Mosaic_Tile_007.jpg
export function pennCapital(key: string, height: 9 | 12) {
    const { box, diagonal, arc, glyph, join, face } = pairedCuts();
    if (key === 'S') {
        const tall = height === 12;
        const [, upper] = tall ? arc(4.67, 3, 3.64, 3, -37, -223) : arc(3.77, 2.44, 3.05, 2.44, -42, -232);
        const [lower] = tall ? arc(3.58, 8.73, 4.23, 3.27, -47, 145) : arc(2.8, 6.2, 3.8, 2.8, -53, 139);
        join(tall ? 5 : 4, upper, lower);
        return glyph(tall ? 8 : 6.5);
    }
    if (key === 'N') {
        box(0, 0, 2, height);
        box(5, 0, 2, height);
        diagonal([2, 0, 2, 4], [5, height - 4, 5, height]);
        return glyph(7);
    }
    if (height === 12) {
        switch (key) {
            case '3':
                arc(3.62, 3.1, 4.03, 3.1, -137, 92);
                arc(3.62, 8.13, 4.74, 3.87, -91, 141);
                return glyph(9);
            case '4':
                face.push([[6.87, 0], [8, 0], [8, 1.12], [6, 1.12]]);
                box(6, 1.12, 2, 10.88);
                box(0, 8, 6, 2);
                box(8, 8, 2, 2);
                diagonal([0, 8, 2.55, 8], [6, 1.12, 6, 3.92]);
                return glyph(10);
            case 'TH':
                box(0, 0, 6, 2);
                box(2, 2, 2, 4);
                box(7, 0, 2, 6);
                box(9, 2, 2, 2);
                box(11, 0, 2, 6);
                box(1, 7, 12, 2);
                return glyph(13);
            case 'R':
                box(0, 0, 2, 12);
                box(2, 0, 2, 2);
                box(2, 5, 2, 2);
                arc(4, 3.5, 3, 3.5, -90, 90);
                diagonal([3, 7, 5.1, 6.65], [5.7, 12, 8, 12]);
                return glyph(8);
        }
    } else {
        switch (key) {
            case 'O':
                arc(3.5, 3.5, 3.5, 3.5, 180, 360);
                for (const x of [0, 5]) box(x, 3.5, 2, 2);
                arc(3.5, 5.5, 3.5, 3.5, 0, 180);
                return glyph(7);
            case 'E':
                box(0, 0, 2, 9);
                for (const y of [0, 7]) box(2, y, 5, 2);
                box(2, 3, 3, 2);
                return glyph(7);
            case 'T':
                box(0, 0, 8, 2);
                box(3, 2, 2, 7);
                return glyph(8);
        }
    }
    if (key === ' ') return glyph(height === 12 ? 8 : 6.5);
}

export function pennGap(a: string, b: string, height: number) {
    if (!a || a === ' ' || b === ' ' || a === 'S' && b === 'T') return 0;
    if (a + b === 'AT' || a + b === 'TA') return -1;
    return height === 12 || a + b === 'TI' ? 1 : 2;
}
