import { band } from './band.ts';
import { trainPost } from './chambers.ts';

// Three names to a structural bay. The opening is directly under
// the left name in the 2024 view, one name further over in 1998.
// https://commons.wikimedia.org/wiki/File:Chambers_Street_Station_003.jpg
// https://www.nycsubway.org/perl/show?747
const tracks = {
    kind: 'track', columns: 7.54, offset: -10, interval: 42, opening: { gap: 6, rows: 14 },
    frame: 'caption', bed: { distance: 41, paving: '#665649', channel: 'dry' }, skirt: '#131114',
} as const;

const trackWall = {
    rows: 3, grid: 'halfColumn', surface: 'satin', bandSurface: 'satin', tubeHeight: 11.38, base: tracks,
    vault: { height: 10.14, span: 14, offset: -.25, finish: 'iron', rib: 'flush' },
} as const;

export const chambersWalls = {
    chambersLights: band('Chambers St · Platform lights', 'Chambers_Street_Station_003.jpg', '#483d49', 0, {
        ...trackWall, edge: '#3d343b', glaze: '#e9ddce', repeat: { chambers: 'lights' },
        sides: 5.83, above: 6.5, below: 4.13,
        reflection: {
            target: 'platform', tint: [1.11, 1.08, 1.07],
            rolled: {
                course: -4.16, power: 6.66, heightScale: 1.39,
                span: { center: 5.12, radius: 4.08, separation: 17.94 },
            },
            second: {
                course: -2.84, power: 2.21, slope: .014, heightScale: .89,
                span: { center: -2.42, radius: 2.22, separation: 25 },
            },
        },
        illumination: {
            ambient: .134,
            key: { x: -.3, y: 5.69, spreadX: 23, spreadY: 6.63, color: [.8, .832, .91] },
            fill: { x: -13, y: -3.78, spreadX: 8, spreadY: 4.44, color: [.138, .121, .149] },
            bounce: { x: 12.2, y: -7.7, spreadX: 9.2, spreadY: 3.42, color: [.126, .116, .115] },
        },
    }),
    chambersStep: band('Chambers St · Red reflection', 'R179_C_Train_011.jpg', '#352531', 0, {
        ...trackWall, edge: '#22191f', gap: 2, glaze: '#ded8d5', repeat: { chambers: 'step' },
        // The black return occupies the last half-square before
        // the upper row drops, four columns after the lower one.
        step: { direction: 'down', before: -3, stagger: 3.5 },
        sides: 4.92, above: 7.37, below: 3.69,
        reflection: {
            target: 'platform', tint: [1.08, .982, .886],
            rolled: { course: -4.22, power: 1.8, heightScale: .57, span: { center: 10.23, radius: 2.13 } },
            second: {
                cab: { route: [trainPost + .28, -5.27], tail: [-2.85, 6.71], post: [trainPost, 6.16] },
                panelColor: [1.35, .082, .029],
            },
        },
        illumination: {
            ambient: .276,
            key: { x: 2.51, y: 1.83, spreadX: 9.72, spreadY: 5.45, color: [.503, .538, .584] },
            fill: { x: -6.08, y: -.57, spreadX: 6.56, spreadY: 6.48, color: [.017, .073, .041] },
            bounce: { x: 7.84, y: -4.33, spreadX: 6.78, spreadY: 7.15, color: [.294, .231, .23] },
        },
    }),
    chambersTen: band('Chambers St · Ten cars in 1998', 'https://www.nycsubway.org/perl/show?747', '#2e2031', 0, {
        ...trackWall, edge: '#251d26', glaze: '#ece6e7', repeat: { chambers: 'ten' },
        base: { ...tracks, offset: 18.15 }, sides: 9.71, above: 12.64, below: 7.38,
        reflection: {
            target: 'platform', tint: [1.24, 1.053, .81],
            rolled: {
                course: -2.42, power: 6.32, heightScale: 1.75, slope: -.066,
                span: { center: 6.96, radius: 4.91 },
            },
            second: { course: -4.73, power: 2.34, slope: .054, heightScale: 1.24, span: { center: 10.79, radius: 5.93, separation: 11.5 } },
        },
        illumination: {
            ambient: .19,
            key: { x: 2.16, y: 3.77, spreadX: 11.3, spreadY: 9.75, color: [1.16, 1.02, 1.01] },
            fill: { x: 13.53, y: -3.67, spreadX: 14.36, spreadY: 6.04, color: [.441, .417, .604] },
            bounce: { x: -8, y: -9, spreadX: 14, spreadY: 4.32, color: [.276, .213, .365] },
        },
    }),
};
