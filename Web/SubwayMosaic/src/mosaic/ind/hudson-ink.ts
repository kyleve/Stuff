import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { crosstownInk } from './crosstown-ink.ts';
import { curve } from './print-curves.ts';

// The H has a thin central crossbar. Three small letters sit
// slightly above its centerline on the next square.
// https://www.nycsubway.org/perl/show?5644
// https://www.nycsubway.org/perl/show?759
function upright(x: number): Polygon {
    return [[x - .01, .056], [x + .188, .056], [x + .176, .11], [x + .176, .89],
        [x + .19, .934], [x - .013, .934], [x, .89], [x, .11]];
}

export function hudsonInk(key: string): Polygon[] | undefined {
    switch (key) {
        case 'H': return [upright(.132), upright(.678), rectangle(.29, .423, .411, .158)];
        case 'M': return [
            upright(.102), upright(.721),
            [[.236, .056], [.286, .056], [.498, .566], [.711, .056], [.768, .056],
                [.768, .435], [.562, .934], [.433, .934], [.236, .443]],
        ];
        case 'AND': return [
            [[.037, .606], [.153, .244], [.216, .244], [.327, .606],
                [.247, .606], [.184, .372], [.118, .606]],
            rectangle(.115, .491, .14, .064),
            [[.345, .606], [.345, .244], [.411, .244], [.536, .458], [.536, .244],
                [.604, .244], [.604, .606], [.542, .606], [.412, .397], [.412, .606]],
            rectangle(.656, .244, .077, .362),
            [
                ...curve([.722, .244], [.896, .239], [.952, .286], [.952, .424]),
                ...curve([.952, .424], [.952, .56], [.896, .611], [.722, .606]),
                ...curve([.722, .54], [.837, .54], [.872, .508], [.872, .424]),
                ...curve([.872, .424], [.872, .344], [.839, .31], [.722, .31]),
            ],
        ];
        default: return crosstownInk(key);
    }
}
