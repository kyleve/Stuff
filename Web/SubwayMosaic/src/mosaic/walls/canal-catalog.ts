import { band } from './band.ts';

// Three five-square captions fit between the tall openings. A
// dark joint passes immediately before the change of course in 1999.
// https://www.nycsubway.org/perl/show?742
// https://www.nycsubway.org/perl/show?119031
const local = {
    kind: 'track', columns: 8.25, interval: 42, opening: { gap: 7, rows: 14 },
    bed: { distance: 41, paving: '#827562', channel: 'dry' }, skirt: '#151217', frame: 'caption',
} as const;

const recovered = {
    edge: '#0a080c', rows: 3, glaze: '#e2e2dc', tubeHeight: 7.69,
    vault: { height: 8.83, span: 14, offset: -.27, finish: 'iron', rib: 'flush' },
} as const;

export const canalWalls = {
    canalBlue: band('Canal St · Below the stripe', 'Canal_Street_Mosaic_Tile_001.jpg', '#2a2c40', 1, {
        rows: 1, edge: null, bandSurface: 'satin', glaze: '#ebdfc4', sides: 3, above: 3.7, below: 3,
        tubeHeight: 3.55, reflection: {
            target: 'platform', tint: [1, .929, .801],
            spot: { center: 3.03, course: 5.03, spreadX: 1.26, spreadY: .41, power: 3.18 },
            porcelain: { course: 5.58, power: 2.81, slope: -.014, span: { center: 2.51, radius: .57 } },
        },
        illumination: {
            ambient: .14,
            key: { x: 10.96, y: 4.81, spreadX: 6.42, spreadY: 3.96, color: [1.86, 2.03, 2.38] },
            fill: { x: -12.06, y: 4.22, spreadX: 7.25, spreadY: 4.14, color: [1.13, 1.06, 1] },
            bounce: { x: -.94, y: -5, spreadX: 8, spreadY: 2.87, color: [.16, .145, .081] },
        },
    }),
    canalExpress: band('Canal St · Express tracks', 'IND_Eighth_Canal_Street_Mosaic_Name_Tablet.jpg', '#0b1736', 1, {
        rows: 3, beside: 0, edge: '#030203', bandSurface: 'glazed', glaze: '#e1e0dc',
        sides: 3.8, above: 4.4, below: 4.6, tubeHeight: 2.9,
        base: {
            kind: 'partition', frame: 'caption', above: 3, below: 21, distance: 72.3, pier: '#464d50',
            noticeHeight: 16.19, board: { height: 9.53, overlap: 6.24, repeat: 2.75, phase: -.37 },
        },
        vault: { height: 5.58, span: 14.37, offset: -.03, finish: 'iron' },
        reflection: {
            target: 'platform', tint: [.78, .91, 1.15], diffuserHeight: 3.87,
            // The blue return at left reflects a pair of lamps. A much
            // narrower amber streak breaks over the white row below the S.
            main: {
                course: 5.56, power: .19, slope: -.021, span: { center: 5.68, radius: 8.5, separation: 12.67 },
                pairs: [{ top: [-15.96, .87], bottom: [-12.88, 1.17], separation: 1.01, power: .62 }],
            },
            second: {
                course: 7.32, power: 2.88, slope: -.13, span: { center: 7.72, radius: 1.51 },
                heightScale: .312, panelColor: [1.15, .49, .013],
            },
            glassSpots: [
                { center: -11.43, course: 2.22, spreadX: 1.62, spreadY: .81, power: .7 },
                { center: -5.49, course: .84, spreadX: .84, spreadY: .4, power: .47 },
                { center: -1.5, course: 1.52, spreadX: 1.92, spreadY: 1.27, power: .32, shape: 'strip' },
                { center: 2.67, course: 2.54, spreadX: 1.36, spreadY: .176, power: .58, shape: 'strip' },
            ],
        },
        illumination: {
            ambient: .55,
            key: { x: 2.12, y: 4.53, spreadX: 14, spreadY: 4.32, color: [.57, .55, .47] },
            fill: { x: -1.9, y: -4.55, spreadX: 11.2, spreadY: 3.92, color: [.19, .084, 0] },
            bounce: { x: 6.3, y: 23, spreadX: 18.71, spreadY: 6.57, color: [.44, .397, .21] },
        },
    }),
    canalStriped: band('Canal St · Striped board in 2007', 'https://www.nycsubway.org/perl/show?78009', '#3b244b', 1, {
        rows: 3, beside: 0, edge: '#050305', bandSurface: 'glazed', glaze: '#e3e2be',
        sides: 10.4, above: 6.6, below: 14.6, tubeHeight: 4,
        base: {
            kind: 'partition', frame: 'caption', above: 4, below: 19, distance: 50.5, pier: '#81715c',
            noticeHeight: 13.54, board: { height: 8.63, overlap: 5.34, repeat: 2.7, phase: -.177 },
        },
        vault: { height: 6.57, span: 14.37, offset: 0, finish: 'iron' },
        reflection: {
            target: 'platform', tint: [1.03, 1, .7], diffuserHeight: 1.45,
            main: {
                course: 6.04, power: 1.38, span: { center: 9.78, radius: .21 },
                pairs: [{ top: [-2.88, -.63], bottom: [-2.12, .65], separation: 1, power: 1.05 }],
            },
            glassSpots: [
                { center: -1.49, course: .75, spreadX: 1.08, spreadY: .67, power: 1.2 },
                { center: 2.65, course: 1.58, spreadX: 1.29, spreadY: .58, power: .66 },
                { center: 7.82, course: .74, spreadX: 1.21, spreadY: .52, power: .51 },
            ],
        },
        illumination: {
            ambient: .056,
            key: { x: 5.62, y: 14.3, spreadX: 19, spreadY: 8.81, color: [1.04, 1.115, .932] },
            fill: { x: -7.43, y: 6.88, spreadX: 12.88, spreadY: 5.73, color: [.23, .23, .072] },
        },
    }),
    canalUptown: band('Canal St · Uptown', 'https://www.nycsubway.org/perl/show?122210', '#211c30', 1, {
        rows: 1, edge: null, bandSurface: 'satin', glaze: '#ece0cb', sides: 4, above: 5.83, below: 4,
        tubeHeight: 3.9,
        reflection: {
            target: 'platform', tint: [1, .976, .943], diffuserHeight: .85,
            main: { course: -4.22, power: 2.39, span: { center: 13.02, radius: .32 } },
        },
        illumination: {
            ambient: .726,
            key: { x: 8.2, y: -1, spreadX: 9.98, spreadY: 13, color: [.18, .22, .25] },
            fill: { x: -4.6, y: 1.62, spreadX: 8, spreadY: 4.17, color: [.14, .12, .1] },
            bounce: { x: -.23, y: -12.75, spreadX: 26, spreadY: 2.5, color: [.9, .91, .94] },
        },
        base: {
            kind: 'platform', frame: 'caption', courses: 7,
            stone: { height: 2.22, granite: '#998c75' },
            view: { distance: 39, paving: '#847766', sight: { across: 13.38, down: 2.41 } },
        },
    }),
    canalStep: band('Canal St · Step in 1999', 'https://www.nycsubway.org/perl/show?742', '#231f50', 1, {
        rows: 3, gap: 2, edge: '#100818', glaze: '#f8efed',
        step: { direction: 'down', before: 4, stagger: 4 }, repeat: { canal: 1999 },
        sides: 7, above: 7, below: 3, tubeHeight: 4.75,
        base: { ...local, offset: 16.38 },
        vault: { height: 8.84, span: 14, offset: .2, finish: 'iron', rib: 'flush' },
        reflection: {
            target: 'platform', tint: [1.14, 1.01, .836], diffuserHeight: .95,
            main: {
                course: -4.71, power: 7.14, slope: .003, heightScale: .616,
                span: { center: 19.15, radius: 5.43, separation: 24.79 },
                pairs: [
                    { top: [-3.14, -4.39], bottom: [-2.85, -3.62], separation: .183, power: 1.47 },
                    { top: [.67, -3.29], bottom: [1.23, -2.76], separation: .304, power: 1.04 },
                ],
            },
            second: {
                course: -4.08, power: .61, slope: .013, heightScale: .37, span: { center: 5.79, radius: 5.83 },
            },
        },
        illumination: {
            ambient: .802,
            key: { x: -6.2, y: 2.78, spreadX: 25, spreadY: 19, color: [.526, .542, .715] },
            fill: { x: 19, y: 6.13, spreadX: 23, spreadY: 9.03, color: [.29, .277, .191] },
            bounce: { x: 5.53, y: .16, spreadX: 6.21, spreadY: 3.53, color: [.109, .12, .105] },
        },
    }),
    canalLayers: band('Canal St · Two layers in 2013', 'https://www.nycsubway.org/perl/show?140376', '#181b2d', 1, {
        ...recovered, sides: 1.5, above: 5.2, below: 4.54, repeat: { canal: 2013 },
        base: { ...local, offset: 16 },
        reflection: {
            target: 'platform', tint: [1, .999, 1.112], diffuserHeight: .95,
            main: { course: -4.04, power: 14.8, slope: .003, heightScale: .713, span: { center: 17.5, radius: 4.88 } },
            second: { course: -3.82, power: .14, slope: -.005, heightScale: .25, span: { center: 1.94, radius: 1.82 } },
        },
        illumination: {
            ambient: .535,
            key: { x: 17.7, y: 1.84, spreadX: 8.76, spreadY: 14, color: [.528, .509, .562] },
            fill: { x: -4.74, y: 8.6, spreadX: 10, spreadY: 6.74, color: [.13, .129, .129] },
        },
    }),
    canalSeam: band('Canal St · Open joint in 2011', 'https://www.nycsubway.org/perl/show?119031', '#1b1e31', 1, {
        ...recovered, bandSurface: 'glazed', sides: 2, above: 6.6, below: 7.64, repeat: { canal: 2011 },
        base: { ...local, offset: 30.52 },
        reflection: {
            target: 'platform', tint: [.956, .969, 1.14], diffuserHeight: .87,
            main: {
                course: -4.41, power: 5.8, slope: .004, heightScale: .82,
                span: { center: 0, radius: 5.27, separation: 54.5 },
            },
            second: { course: -4.06, power: .74, slope: -.01, heightScale: .48, span: { center: 11.1, radius: 2.63 } },
        },
        illumination: {
            ambient: .424,
            key: { x: 20.9, y: -1.34, spreadX: 13.15, spreadY: 16.4, color: [.65, .67, .795] },
            fill: { x: 2.78, y: 9.76, spreadX: 23, spreadY: 6.33, color: [.244, .227, .22] },
        },
    }),
};
