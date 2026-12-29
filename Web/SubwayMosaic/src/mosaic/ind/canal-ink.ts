import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { crosstownInk } from './crosstown-ink.ts';
import { curve } from './print-curves.ts';

// On both sides of the joint the new C has a short horizontal
// mouth. The old letters showing underneath almost fill their tiles.
// https://www.nycsubway.org/perl/show?140376
export function canalInk(key: string): Polygon[] | undefined {
    switch (key) {
        case 'C': return [[
            ...curve([.788, .383], [.759, .25], [.654, .17], [.51, .17]),
            ...curve([.51, .17], [.334, .17], [.207, .297], [.207, .498]),
            ...curve([.207, .498], [.207, .7], [.334, .83], [.51, .83]),
            ...curve([.51, .83], [.66, .83], [.761, .75], [.795, .623]),
            ...curve([.675, .623], [.651, .694], [.591, .733], [.51, .733]),
            ...curve([.51, .733], [.397, .733], [.329, .644], [.329, .498]),
            ...curve([.329, .498], [.329, .355], [.4, .268], [.51, .268]),
            ...curve([.51, .268], [.59, .268], [.644, .305], [.672, .383]),
        ]];
        case 'A': return [
            [[.202, .813], [.436, .183], [.564, .183], [.798, .813],
                [.673, .813], [.497, .302], [.323, .813]],
            rectangle(.353, .581, .294, .096),
        ];
        case 'N': return [[
            [.229, .813], [.229, .183], [.358, .183], [.654, .634],
            [.654, .183], [.771, .183], [.771, .813], [.643, .813],
            [.345, .362], [.345, .813],
        ]];
        case 'L': return [[
            [.276, .183], [.4, .183], [.4, .71], [.726, .71], [.726, .813], [.276, .813],
        ]];
    }
    // Fit other names to this smaller inscription. The older fired
    // capitals give each bowl of B its own selectable path, with no
    // extra stroke buried at the join.
    if (/^[A-Z]$/.test(key)) {
        return crosstownInk(key)?.map(path => path.map(([x, y]) => [.5 + .76 * (x - .5), .5 + .765 * (y - .5)]));
    }
}
