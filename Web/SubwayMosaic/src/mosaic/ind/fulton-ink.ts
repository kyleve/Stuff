import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { crosstownInk } from './crosstown-ink.ts';
import { bowl, curve } from './print-curves.ts';

function upright(x: number, top = .092, bottom = .907): Polygon {
    return [
        [x - .113, top], [x + .113, top], [x + .092, top + .04], [x + .092, bottom - .04],
        [x + .113, bottom], [x - .113, bottom], [x - .092, bottom - .04], [x - .092, top + .04],
    ];
}

// The old B has a short upper counter and a round lower corner.
// https://www.nycsubway.org/perl/show?98431
function loop(x: number, y: number, height: number): Polygon {
    const cy = y + height / 2;
    const left = x - .238, end = x - .17;
    return [
        [.29, y], ...curve([left, y], [x - .08, y], [x, y + .068], [x, cy]),
        ...curve([x, cy], [x, y + height - .068], [x - .084, y + height], [left, y + height]),
        [.29, y + height], [.29, y + height - .16],
        ...curve([left, y + height - .16], [end - .015, y + height - .16], [end, cy + .046], [end, cy]),
        ...curve([end, cy], [end, cy - .046], [end - .024, y + .16], [left, y + .16]), [.29, y + .16],
    ];
}

// The older NASSAU ends in a narrower U with a deeper curve.
// https://www.nycsubway.org/perl/show?733
function horseshoe(outer: number, inner: number, foot: number): Polygon {
    const a = .5 - outer, b = .5 - inner;
    const turn = .538;
    return [
        [a - .022, .09], [b + .018, .09], [b, .13],
        ...curve([b, turn], [b, foot - .08], [1 - b, foot - .08], [1 - b, turn]),
        [1 - b, .13], [1 - b - .018, .09], [1 - a + .022, .09], [1 - a, .13],
        ...curve([1 - a, turn], [1 - a, foot + .12], [a, foot + .12], [a, turn]), [a, .13],
    ];
}

export function nassauInk(key: string): Polygon[] | undefined {
    switch (key) {
        case 'B': return [rectangle(.132, .087, .172, .82), loop(.824, .087, .448), loop(.878, .377, .53)];
        case 'Y': return [
            [[.107, .088], [.316, .088], [.5, .363], [.688, .088], [.894, .088], [.578, .539], [.421, .539]],
            rectangle(.417, .48, .165, .429),
        ];
        case 'U': return [horseshoe(.357, .194, .91)];
        default: return crosstownInk(key);
    }
}

// The F and L kick out at the ends, the T carries a narrower cap
// and the O sits above the feet of its neighbors on the retiled wall.
// https://commons.wikimedia.org/wiki/File:Fulton_Street_NYC_Subway_IND_8th_Avenue_Line_Tiles.jpg
export function fultonInk(key: string): Polygon[] | undefined {
    switch (key) {
        case 'F': return [
            upright(.219, .098, .914),
            [[.29, .098], [.855, .098], [.855, .29], [.82, .267], [.29, .267]],
            rectangle(.29, .397, .364, .17),
        ];
        case 'U': return [horseshoe(.365, .184, .901)];
        case 'L': return [upright(.226, .1),
            [[.296, .734], [.825, .734], [.87, .708], [.87, .907], [.296, .907]]];
        case 'T': return [
            [[.129, .097], [.86, .097], [.86, .282], [.823, .265], [.169, .265], [.129, .286]],
            upright(.497, .221, .897),
        ];
        case 'O': return bowl(.478, .394, .382, .546, .546);
        case 'N': return [upright(.226), upright(.757),
            [[.211, .092], [.302, .092], [.694, .675], [.776, .907], [.663, .907], [.253, .301]]];
        default: return nassauInk(key);
    }
}
