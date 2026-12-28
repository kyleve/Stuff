import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { crosstownInk } from './crosstown-ink.ts';
import { curve } from './print-curves.ts';

// The retiled track wall has almost no black above or below a
// capital. The heavy uprights kick out a little at both ends.
// https://commons.wikimedia.org/wiki/File:R179_C_Train_011.jpg
function upright(x: number, width = .205): Polygon {
    return [
        [x - .018, .036], [x + width + .018, .036], [x + width, .1], [x + width, .9],
        [x + width + .015, .96], [x - .015, .96], [x, .9], [x, .1],
    ];
}

// The two openings in B are different heights. Keep each turn a
// selectable stroke. R has the taller opening and a straighter leg.
function loop(right: number, top: number, bottom: number): Polygon {
    const mid = (top + bottom) / 2;
    const high = top + .179, low = bottom - .19;
    const left = right - .274, end = right - .202;
    const turn = (low - high) / 2;
    return [
        [.27, top], ...curve([left, top], [right - .112, top], [right, top + .087], [right, mid]),
        ...curve([right, mid], [right, bottom - .087], [right - .112, bottom], [left, bottom]),
        [.27, bottom], [.27, low],
        ...curve([end - turn, low], [end - .027, low], [end, low - .036], [end, mid]),
        ...curve([end, mid], [end, high + .036], [end - .027, high], [end - turn, high]), [.27, high],
    ];
}

export function chambersInk(key: string): Polygon[] | undefined {
    switch (key) {
        case 'C': return [[
            ...curve([.878, .185], [.788, .09], [.667, .025], [.523, .025]),
            ...curve([.523, .025], [.27, .025], [.07, .242], [.07, .5]),
            ...curve([.07, .5], [.07, .768], [.27, .978], [.523, .978]),
            ...curve([.523, .978], [.667, .978], [.8, .91], [.886, .821]),
            ...curve([.735, .675], [.685, .74], [.615, .776], [.53, .776]),
            ...curve([.53, .776], [.379, .776], [.276, .653], [.276, .5]),
            ...curve([.276, .5], [.276, .34], [.388, .225], [.53, .225]),
            ...curve([.53, .225], [.616, .225], [.691, .257], [.74, .33]),
        ]];
        case 'H': return [upright(.119, .213), upright(.667, .214), rectangle(.31, .336, .38, .208)];
        case 'A': return [
            [[.042, .96], [.088, .892], [.436, .029], [.558, .029], [.908, .892], [.957, .96],
                [.695, .96], [.701, .899], [.496, .364], [.291, .899], [.298, .96]],
            rectangle(.245, .642, .51, .209),
        ];
        case 'M': return [
            upright(.061, .22), upright(.73, .22),
            [[.25, .036], [.301, .036], [.5, .566], [.699, .036], [.75, .036],
                [.75, .546], [.574, .96], [.43, .96], [.25, .546]],
        ];
        case 'B': return [upright(.117, .226), loop(.823, .036, .545), loop(.948, .357, .96)];
        case 'E': case 'F': {
            const lines: Polygon[] = [upright(.098, .234),
                [[.293, .036], [.954, .036], [.954, .26], [.893, .229], [.293, .229]],
                [[.29, .348], [.622, .348], [.718, .329], [.718, .557], [.622, .542], [.29, .542]],
            ];
            if (key === 'E') lines.push([[.293, .749], [.888, .749], [.953, .728], [.953, .96], [.293, .96]]);
            return lines;
        }
        case 'P': case 'R': {
            const lines = [upright(.119, .218), loop(.91, .036, .621)];
            if (key === 'R') lines.push([[.369, .579], [.64, .579], [.876, .908], [.929, .96], [.622, .96], [.62, .924]]);
            return lines;
        }
        case 'S': return [[
            ...curve([.86, .303], [.849, -.087], [.102, -.064], [.104, .311]),
            ...curve([.104, .311], [.109, .655], [.671, .494], [.671, .671]),
            ...curve([.671, .671], [.671, .782], [.33, .788], [.318, .647]),
            ...curve([.062, .647], [.095, 1.096], [.909, 1.064], [.909, .65]),
            ...curve([.909, .65], [.909, .283], [.347, .434], [.347, .295]),
            ...curve([.347, .295], [.347, .189], [.592, .19], [.609, .303]),
        ]];
    }
    // Keep the other capitals on the same cap and baseline when
    // someone edits the name or adds a second line.
    return crosstownInk(key)?.map(path => path.map(([x, y]) => [.5 + 1.04 * (x - .5), .5 + 1.1 * (y - .5)]));
}
