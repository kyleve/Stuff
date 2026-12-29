import { curve, penStrokes, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { fittedMarker } from '../ind-marker.ts';
import { disc, indSquare as pitch, type WallContext } from './geometry.ts';

// A landscape sheet fills the shallow frame beyond the riser. These
// are color studies of the big shapes legible from across the tracks.
// https://commons.wikimedia.org/wiki/File:46th_Street_Station_by_David_Shankbone.jpg
// https://commons.wikimedia.org/wiki/File:46th_St_IND_td_(2022-10-03)_05.jpg
// https://commons.wikimedia.org/wiki/File:46th_St_IND_td_(2022-10-03)_02.jpg
export function benchPoster({ fired, tile }: WallContext, x: number, y: number, year: 2007 | 2022) {
    const sheet = rectangle(x + .11 * pitch, y + .11 * pitch, 14.78 * pitch, 10.28 * pitch);
    tile(rectangle(x, y, 15 * pitch, 10.5 * pitch), '#9d9281', .51, 'plaster');
    if (year === 2007) fired(sheet, '#d8d5d1', sleepwalkers(), .53);
    else fired(sheet, '#141123', songContest(), .53);
}

function ink(color: string, ...shapes: Polygon[]) {
    return { color, marks: shapes.map(shape => shape.map(([x, y]): Point => [x / 150, y / 105])) };
}

function sleepwalkers() {
    const roll = random(2007);
    const skyline = Array.from({ length: 73 }, (_, i): Point => [
        i * 150 / 72, 78 - 6 * roll() - 4 * Math.sin(i / 30),
    ]);
    return [
        ink('#828488', [[0, 97], ...skyline, [150, 94]]),
        ink('#4d5158', ...skyline.slice(1, -1).map(([x, y]) => rectangle(x, y + 1.2 + 6 * roll(), 1.6, 12 * roll()))),
        ink('#9daec4', [[26, 33], [64, 9], [83, 34], [66, 53]]),
        ink('#333d66', ...[31, 45, 71].map(x => [[x, 17 + x / 2], [x + 14, 10 + x / 5],
            [x + 19, 16 + x / 5], [x + 5, 20 + x / 2]] as Polygon)),
        ink('#25202a', [[48, 43], [53, 15], [68, 9], [78, 24], [61, 20]],
            [[59, 79], [89, 33], [122, 92]], rectangle(0, 89, 150, 16)),
        ink('#ba8054', [[76, 52], [88, 35], [96, 47], [89, 61], [80, 72]], disc(58, 24, 4)),
        ink('#dec3a0', [[89, 70], [98, 56], [109, 74], [101, 80]], [[76, 81], [87, 68], [98, 86]]),
        ink('#1c1920', ...fittedMarker('SLEEPWALKERS', 79, 6, 61, 7), ...fittedMarker('DOUG AITKEN', 79, 14, 35, 3.2)),
        ink('#655e68', ...[0, 1, 2].flatMap(i => [
            rectangle(101, 40 + i * 2.85, 21 - 3 * i, 1), rectangle(21 + i * 5, 52 + i * 3.1, 23, 1),
        ])),
        ink('#c2c1bd', rectangle(4, 92, 12, 4), rectangle(130, 91, 13, 6),
            ...[92, 94, 96].map(y => rectangle(21, y, 103, .65))),
    ];
}

function songContest() {
    // The blue map and two dark silhouettes give way to a pink
    // credit strip at the foot. The near photograph cuts off the right side.
    const map: Polygon[] = [
        [[27, 11], [21, 33], [27, 47], [38, 53], [65, 55], [88, 61], [109, 58], [129, 33]],
        [[25, 18], [41, 20], [45, 11]],
        [[46, 12], [41, 33], [27, 30], [30, 43]],
        [[54, 13], [55, 22], [66, 24], [63, 36], [41, 33], [40, 46]],
    ];
    const roll = random(46);
    const stars = Array.from({ length: 72 }, () => disc(9 + roll() * 129, 4 + roll() * 31, .05 + roll() * .25));
    return [
        ink('#1c2452', [[0, 2], [150, 0], [150, 46], [14, 64]]),
        ink('#214679', [[14, 21], [82, 33], [72, 54], [7, 49]]),
        ink('#834367', [[47, 10], [148, 9], [124, 41], [100, 47]]),
        ink('#a5a5c4', ...map.flatMap(path => penStrokes(path, .56)), ...stars),
        ink('#e3dbd9', ...fittedMarker('AMERICAN SONG CONTEST', 30, 4, 90, 4)),
        ink('#a2663e', disc(73, 25, 11), [[30, 42], [29, 31], [32, 33], [34, 40], [37, 37], [36, 43]],
            [...curve(87, 61, 80, 34, 83, 16, 100, 15), ...curve(100, 15, 116, 17, 114, 44, 120, 69)]),
        ink('#191524', [[29, 41], [36, 41], [41, 47], [51, 36], [66, 32], [85, 36], [90, 71], [54, 69],
            [50, 51], [44, 59], [36, 57]], [[58, 23], [65, 13], [80, 12], [86, 20], [65, 18], [62, 31]],
            [[81, 68], [87, 41], [95, 37], [110, 38], [122, 51], [116, 74]]),
        ink('#5b3127', [[62, 20], [68, 35], [75, 30], [83, 30], [75, 37], [63, 35]]),
        ink('#dfbc77', ...penStrokes([[64, 32], [74, 52], [81, 33]], 1.15),
            [[99, 17], [89, 34], [90, 24]], [[101, 16], [113, 34], [104, 27]]),
        ink('#dfb498', disc(100, 27, 8), [[74, 48], [69, 41], [74, 43], [85, 51], [82, 55]],
            [[104, 40], [86, 56], [84, 52], [101, 38]]),
        ink('#8a4b36', [[98, 19], [94, 31], [101, 34], [93, 33], [91, 25]],
            [[103, 18], [107, 33], [111, 28]], rectangle(100, 30, 4, .65)),
        ink('#f6d9a6', rectangle(65, 21, 19, 2), disc(72, 23, 3.8), disc(81, 23, 3.8),
            [[71, 28], [80, 28], [78, 30], [74, 30]]),
        ink('#282133', disc(72, 23, 3.05), disc(81, 23, 3.05), rectangle(97, 25, 2.2, .66), rectangle(103, 25, 2.2, .66)),
        ink('#36192c', [[25, 84], [64, 69], [107, 72], [130, 95], [51, 94]]),
        ink('#d58051', [[45, 86], [73, 75], [108, 88], [81, 91]]),
        ink('#170f22', ...[60, 72, 83].flatMap(x => [disc(x, 79, 1.36), [
            [x - 5, 78], [x, 82], [x + 4, 77], [x + 1, 84], [x + 4, 89], [x, 86], [x - 4, 88], [x - 1, 84],
        ] as Polygon])),
        ink('#cb5078', ...fittedMarker('SNOOP DOGG', 10, 68, 27, 3.5), ...fittedMarker('KELLY CLARKSON', 7, 75, 35, 3.5),
            rectangle(0, 95, 150, 10)),
        ink('#272032', ...fittedMarker('FOR YOUR CONSIDERATION', 12, 98, 56, 3.4)),
    ];
}
