import { rectangle, type Polygon } from '../../rendering/geometry.ts';
import { crosstownInk } from './crosstown-ink.ts';
import { curve } from './print-curves.ts';

// The hook curls up beside a low crossbar. The right fork of
// the Y nearly meets the edge of the adjacent white tile.
// https://www.nycsubway.org/perl/show?41032
// https://commons.wikimedia.org/wiki/File:Jay_money_train_door_jeh.JPG
export function jayInk(key: string): Polygon[] | undefined {
    switch (key) {
        case 'J': return [[
            [.621, .078], [.821, .078],
            ...curve([.815, .607], [.814, .821], [.694, .939], [.448, .939]),
            ...curve([.448, .939], [.247, .939], [.134, .839], [.119, .649]),
            ...curve([.309, .63], [.331, .817], [.616, .779], [.616, .62]),
        ]];
        case 'A': return [
            [[.055, .918], [.404, .075], [.548, .075], [.867, .918], [.674, .918],
                [.468, .399], [.253, .918]],
            rectangle(.234, .649, .477, .166),
        ];
        case 'Y': return [[
            [.064, .09], [.284, .09], [.472, .372], [.663, .09], [.892, .09],
            [.56, .544], [.56, .917], [.377, .917], [.377, .544],
        ]];
        default: return crosstownInk(key);
    }
}

// On the rebuilt wall the stem of the J stops higher and the
// crossbar sits above two visibly separate feet on the A.
// https://commons.wikimedia.org/wiki/File:Jay_Street_MetroTech_td_12_-_IND.jpg
// https://commons.wikimedia.org/wiki/File:Jay_Street_Metrotech_Station_002.jpg
export function jayRebuiltInk(key: string): Polygon[] | undefined {
    switch (key) {
        case 'J': return [[
            [.652, .065], [.839, .066],
            ...curve([.838, .608], [.838, .808], [.702, .906], [.492, .906]),
            ...curve([.492, .906], [.287, .906], [.162, .806], [.155, .605]),
            ...curve([.342, .594], [.349, .78], [.652, .788], [.652, .601]),
        ]];
        case 'A': return [
            [[.093, .907], [.435, .067], [.566, .067], [.909, .907], [.716, .907],
                [.503, .397], [.292, .907]],
            rectangle(.245, .632, .517, .161),
        ];
        case 'Y': return [[
            [.091, .063], [.317, .063], [.497, .369], [.689, .063], [.914, .063],
            [.591, .553], [.591, .902], [.406, .902], [.406, .553],
        ]];
        default: return crosstownInk(key);
    }
}
