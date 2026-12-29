import type { LetterTools } from './letter-tools.ts';

// Pull out the cuts that distinguish these installations. The other
// letters and numerals follow the common fifteen-course alphabet.
export function avenueLetter(
    ch: string, face: 'eighth' | 'harlem' | 'midtown' | 'fourteenth',
    { block, diagonal, stroke, bend, arc, band, pieces, finish }: LetterTools,
) {
    if (face === 'fourteenth') {
        switch (ch) {
            case '1':
                block(3, 0, 3, 15);
                block(0, 3, 3, 2);
                pieces.push([[0, 3], [1, 2.42], [1, 3]]);
                pieces.push([[1, 2.42], [2, 1.6], [2, 3], [1, 3]]);
                pieces.push([[2, 1.6], [3, 0], [3, 1.5], [2, 2.55]]);
                pieces.push([[2, 2.55], [3, 1.5], [3, 3], [2, 3]]);
                return finish(6);
            case '4':
                block(6, 0, 3, 9);
                diagonal([7, 0, 6, 5], [0, 9, 3.5, 9]);
                block(0, 9, 11, 3);
                block(6, 12, 3, 3);
                return finish(11);
            case 'S':
                // Two nearly circular turns share the middle three tiles.
                // https://commons.wikimedia.org/wiki/File:14th_St–8th_Av_td_(2022-01-31)_03_-_IND.jpg
                arc(5.5, 4.2, 4.8, -23, -270);
                arc(5.5, 10.8, 4.8, -90, 148);
                return finish(10);
            case 'TH':
                block(0, 0, 6, 2);
                block(2, 2, 2, 4);
                block(7, 0, 2, 6);
                block(9, 2, 1, 2);
                block(10, 0, 2, 6);
                block(0, 7, 12, 2);
                return finish(12);
        }
    }
    if (face === 'midtown') {
        switch (ch) {
            case '3':
                // The two lobes at 23 Street meet above the midline.
                // https://commons.wikimedia.org/wiki/File:23rd_Street_Mosaic_Tile_001.jpg
                bend(10, [.62, 1.75, 2.19, 4.1], [4.5, -1.36, 4.05, 2.25],
                    [9.35, -.28, 6.35, 2.71], [9.35, 4.07, 6.35, 4.07]);
                bend(3, [9.35, 4.07, 6.35, 4.07], [9.35, 5.26, 6.35, 4.62],
                    [8.99, 5.8, 5.81, 5.17], [8.51, 6.44, 5, 5.57]);
                stroke([8.51, 6.44, 5, 5.57], [8.73, 6.61, 5, 6.62], [8.96, 6.83, 5, 7.6]);
                bend(5, [8.96, 6.83, 5, 7.6], [10.02, 7.72, 6.5, 7.8],
                    [10.43, 8.98, 7.43, 8.65], [10.43, 10.07, 7.43, 10.07]);
                bend(10, [10.43, 10.07, 7.43, 10.07], [10.43, 14.75, 7.43, 12.43],
                    [5.43, 16.84, 4.84, 12.86], [-.48, 12.96, 1.32, 10.46]);
                return finish(10);
            case '5':
                // The upper bar is square and the bowl reaches a row
                // higher than the one on the other Eighth Avenue tablets.
                block(1, 0, 8, 3);
                block(1, 3, 3, 1);
                pieces.push([[1, 4], [2, 4], [2, 5.32], [1, 6.72]]);
                pieces.push([[2, 4], [3, 4], [3, 4.48], [2, 5.32]]);
                pieces.push([[3, 4], [4, 4], [3, 4.48]]);
                bend(4, [1, 6.72, 2.46, 7.89], [1.8, 4.85, 3.3, 7.21],
                    [3.18, 3.99, 4.12, 6.92], [5.08, 3.99, 5.08, 6.92]);
                arc(5.08, 9.6, 5.61, -90, 143);
                return finish(10);
            case 'S':
                // The top terminal is almost upright on the 50 and 23
                // tablets. A much longer cut finishes the lower curve.
                bend(10, [8.6, .65, 7.65, 3.55], [5.2, -1.13, 5.94, 2.43],
                    [1, .25, 4, 2.91], [1, 4.1, 4, 4.1]);
                bend(9, [1, 4.1, 4, 4.1], [1, 7.9, 4, 5.83],
                    [6.74, 8.61, 9.74, 6.07], [6.74, 10.87, 9.74, 10.87]);
                bend(10, [6.74, 10.87, 9.74, 10.87], [6.74, 12.53, 9.74, 15.44],
                    [4.07, 12.32, 4.98, 16.22], [1.31, 10.66, 0, 13.26]);
                return finish(10);
        }
    }
    if (face === 'harlem' && ch === 'TH') {
        // The 116 and 135 Street underlines run across sixteen
        // pieces. Both verticals of H stay two pieces thick.
        block(0, 0, 7, 2);
        block(2.5, 2, 2, 6);
        block(9, 0, 2, 8);
        block(11, 3, 3, 2);
        block(14, 0, 2, 8);
        block(0, 9, 16, 2);
        return finish(16);
    }

    switch (ch) {
        case '0': case 'O': case 'Q':
            // At 190 St the zeros have flat tops, seven-piece uprights
            // and a tighter inside bend than the usual IND capitals.
            for (const [x, side] of [[4, -1], [7, 1]]) {
                for (const [y, up] of [[4, -1], [11, 1]]) {
                    band(6, t => {
                        const a = Math.PI * t / 2;
                        const u = side * Math.cos(a), v = up * Math.sin(a);
                        // Ease the inside turn. Its flat sections are shorter
                        // than those on the outside edge of the same stroke.
                        return [x + 4 * u, y + 4 * v, x - .62 * side + 1.62 * u, y + v];
                    });
                }
            }
            for (const y of [0, 12]) {
                const inner = y === 0 ? 3 : 12, outer = y === 0 ? 0 : 15;
                band(3, t => [4 + t * 3, outer, 4.62 + t * 1.76, inner]);
            }
            for (const x of [0, 8]) block(x, 4, 3, 7);
            if (ch === 'Q') diagonal([5, 10, 8.6, 10], [9, 16, 12.6, 16]);
            return finish(ch === 'Q' ? 12 : 11);
        case '9':
            // End the loop against the straight stem, then turn the
            // right-hand courses into the tail without a second joint.
            arc(5, 5, 5, 180, 360);
            bend(5, [0, 5, 3, 5], [0, 8, 3, 6.5], [2, 9.7, 3.6, 6.8], [5, 9.7, 5, 6.8]);
            bend(2, [5, 9.7, 5, 6.8], [5.8, 9.7, 5.8, 6.8], [6.6, 9.6, 6.6, 6.6], [7, 9.3, 7, 6.35]);
            block(7, 5, 3, 3);
            bend(9, [10, 8, 7, 8], [10, 12.4, 7, 11], [8, 15, 6.4, 12], [4.5, 15, 4.5, 12]);
            bend(4, [4.5, 15, 4.5, 12], [2.7, 15, 3.8, 12], [.95, 14.3, 2.8, 11.5], [0, 13, 2, 10.86]);
            return finish(10);
        case '6':
            // At 116 and 96 the outside edge of the 6 makes one
            // continuous sweep. Close its eye against the left stem.
            bend(6, [10.9, 2.04, 8.96, 4.35], [9.82, .83, 8.24, 3.38],
                [8.76, 0, 7.42, 3], [6.33, 0, 6.26, 3]);
            bend(10, [6.33, 0, 6.26, 3], [2.45, 0, 4.31, 3],
                [0, 3.62, 3, 4.98], [0, 8.14, 3, 8.14]);
            bend(7, [0, 8.14, 3, 8.14], [0, 12.57, 3, 10.93],
                [2.18, 15, 4.04, 12], [5.84, 15, 5.84, 12]);
            bend(6, [5.84, 15, 5.84, 12], [8.88, 15, 7.25, 12],
                [11, 12.85, 8, 11.08], [11, 10.08, 8, 10.08]);
            bend(6, [11, 10.08, 8, 10.08], [11, 7.17, 8, 8.92],
                [8.82, 5.12, 7.15, 8.13], [6.15, 5.12, 6.15, 8.13]);
            bend(4, [6.15, 5.12, 6.15, 8.13], [4.97, 5.12, 5, 8.13],
                [3.91, 5.38, 4.33, 8.41], [3.03, 6, 3.04, 9.37]);
            return finish(11);
    }
}
