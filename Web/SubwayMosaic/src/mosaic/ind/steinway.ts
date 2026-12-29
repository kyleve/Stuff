import type { Point } from '../../rendering/geometry.ts';
import { cutColumns } from './grid.ts';
import type { LetterTools } from './letter-tools.ts';

// In STEINWAY the slopes run in three rows of glass. Each meeting
// point is a joint, with the strokes cut short where they would cross.
// https://commons.wikimedia.org/wiki/File:IND_Queens_Boulevard_Steinway_Street_Mosaic.jpg
// https://commons.wikimedia.org/wiki/File:Steinway_Street_Station_Mosaic_Tile_002.jpg
export function steinwayLetter(ch: string, { pieces, block, diagonal, finish }: LetterTools) {
    function slope(top: number, bottom: number, weight: number, left: number, right: number, height = 15) {
        const first = pieces.length;
        diagonal([top, 0, top + weight, 0], [bottom, height, bottom + weight, height]);
        // When a corner grazes a seam the setter trims that piece.
        // Leaving a hairline triangle there makes it a separate paint target.
        function trim([x, y]: Point): Point {
            const seam = x < (left + right) / 2 ? left : right;
            if (Math.abs(x - seam) < .25 && y > 0 && y < height) {
                return [seam, y + (seam - x) * height / (bottom - top)];
            }
            return [x, y];
        }
        for (const piece of pieces.splice(first)) cutColumns(piece.map(trim), left, right, tile => pieces.push(tile));
    }

    switch (ch) {
        case ' ':
            return finish(6);
        case 'N':
            block(0, 0, 2, 15);
            block(2, 7, 1, 8);
            block(8, 0, 1, 8);
            block(9, 0, 2, 15);
            // The diagonal advances seven columns per ten rows. Where it
            // reaches the third column it takes over from the upright.
            slope(-1.5, 9, 3.5, 2, 9);
            pieces.push([[2, 5], [3, 45 / 7], [3, 7], [2, 7]], [[8, 8], [9, 8], [9, 10], [8, 60 / 7]]);
            return finish(11);
        case 'W':
            slope(0, 4, 3, 0, 5);
            slope(7.1, 2.9, 3.1, 5, 8);
            slope(5.8, 10, 3.1, 8, 11);
            slope(13, 9, 3, 11, 16);
            return finish(16);
        case 'A':
            slope(4.8, .1, 3.12, 0, 5.5);
            slope(3.08, 7.78, 3.12, 5.5, 11);
            // The little opening above the bar is only two courses high.
            for (let row = 10; row < 13; row++) {
                const edge = (y: number) => 7.92 - 4.7 * y / 15;
                block(5, row, 1, 1);
                pieces.push(
                    [[edge(row), row], [5, row], [5, row + 1], [edge(row + 1), row + 1]],
                    [[6, row], [11 - edge(row), row], [11 - edge(row + 1), row + 1], [6, row + 1]],
                );
            }
            return finish(11);
        case 'Y':
            slope(0, 5, 3.5, 0, 6.5, 9);
            slope(9.5, 4.5, 3.5, 6.5, 13, 9);
            block(5, 9, 3, 6);
            return finish(13);
    }
}
