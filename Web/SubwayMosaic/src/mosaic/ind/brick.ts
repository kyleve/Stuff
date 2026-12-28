import { rectangle, type PlaceTile } from '../../rendering/geometry.ts';
import { concourseBrick } from '../walls/geometry.ts';
import type { LetterTools } from './letter-tools.ts';

// At 167 and 170 St straight stems rise fourteen pieces from the
// baseline. The rounded 0 and S extend a half piece at either end.
// https://commons.wikimedia.org/wiki/File:IND_170th_Street_Mosaic.jpg
// https://commons.wikimedia.org/wiki/File:Reopening_of_167_St_on_the_B,_D_lines_(46701858381).jpg
export function brickLetter(ch: string, { block, stroke, arc, finish }: LetterTools) {
    switch (ch) {
        case '1':
            block(0, .5, 3, 14);
            return finish(3);
        case '7':
            block(0, .5, 10, 3);
            stroke(
                [6.43, 3.5, 10, 3.5], [6.01, 4.17, 9.31, 4.68], [5.48, 5.08, 8.58, 5.83],
                [4.91, 6, 7.96, 6.79], [4.29, 6.96, 7.36, 7.81], [3.65, 7.9, 6.72, 8.77],
                [3.04, 8.84, 6.1, 9.72], [2.5, 9.71, 5.55, 10.58], [2.15, 10.59, 5.18, 11.16],
                [2, 11.48, 5, 11.8], [2, 12.5, 5, 12.5], [2, 13.5, 5, 13.5], [2, 14.5, 5, 14.5],
            );
            return finish(11);
        case '0':
            arc(5.5, 5.5, 5.5, 180, 360);
            block(0, 5.5, 3, 4);
            block(8, 5.5, 3, 4);
            arc(5.5, 9.5, 5.5, 0, 180);
            return finish(11);
        case 'TH':
            block(0, .5, 6, 2);
            block(2, 2.5, 2, 6);
            block(7, .5, 2, 8);
            block(9, 3.5, 2, 2);
            block(11, .5, 2, 8);
            block(2, 9.5, 11, 2);
            return finish(13);
        case 'T':
            block(0, .5, 11, 3);
            block(4, 3.5, 3, 11);
            return finish(11);
        case '.':
            block(0, 12.5, 2, 2);
            return finish(2);
    }
}

// Thirty upright pieces fit between the square corners above ninety
// columns of glass. At each end two deeper cuts bring the short courses
// alongside the lettering back into line with the platform brickwork.
export function brickSurround(width: number, height: number, inset: number, course: number, place: PlaceTile) {
    const count = Math.round(width / inset * 30 / 17);
    const step = width / count;
    for (const top of [-inset, height]) {
        place(rectangle(-inset, top, inset, inset), 'outer', 0, concourseBrick);
        for (let i = 0; i < count; i++) place(rectangle(i * step, top, step, inset), 'outer', 0, concourseBrick);
        place(rectangle(width, top, inset, inset), 'outer', 0, concourseBrick);
    }
    const rows = Math.round((height - 1.6 * inset) / course);
    const end = (height - rows * course) / 2;
    for (const left of [-inset, width]) {
        place(rectangle(left, 0, inset, end), 'outer', 0, concourseBrick);
        for (let i = 0; i < rows; i++) place(rectangle(left, end + i * course, inset, course), 'outer', 0, concourseBrick);
        place(rectangle(left, height - end, inset, end), 'outer', 0, concourseBrick);
    }
}
