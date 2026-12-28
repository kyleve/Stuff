import { band } from './band.ts';

export const crossingName = 'SPRING';
const crossing = {
    gap: 2, sides: 4, above: 6.9, below: 3,
    aboveBand: { bond: 'running', gap: 1 },
    repeat: { badge: crossingName, plaques: [{ at: 'center' }] },
    edge: '#0b0f20', bandSurface: 'glazed',
} as const;

export const springWalls = {
    springSouth: band('Spring St · South end', 'Spring_Street_Station_Mosaic_Tile_002.jpg', '#153477', 1, {
        edge: '#0e1123', bandSurface: 'glazed', glaze: '#e9dfd3', sides: 3, below: 3,
        tubeHeight: 4.1, reflection: {
            target: 'platform', tint: [.95, .96, 1.08], nearTubeSeparation: .183,
            main: { course: 2.5, power: 2.5, slope: -.021, span: { center: .31, radius: 8.22, separation: 13.92 } },
        },
    }),
    springNorth: band('Spring St · North end', 'Spring_Street_Station_Mosaic_Tile_006.jpg', '#263568', 1, {
        edge: '#11132d', bandSurface: 'glazed', glaze: '#ede3d6', sides: 3, below: 3,
        tubeHeight: 3.5, reflection: {
            target: 'platform', polishedLetters: true, main: { course: 1.031, power: 2.79, slope: -.01 },
            second: { course: 4.207, power: 1.32, span: { center: -5, radius: 7 } },
        },
    }),
    springCharlton: band('Spring St · Charlton St conduit', 'Spring_St_IND_td_(2018-11-07)_09.jpg', '#061652', 1, {
        edge: '#0c0e20', bandSurface: 'glazed', glaze: '#e8d9b8', sides: 3, above: 6.2, below: 3,
        aboveBand: { bond: 'running', gap: 1 },
        vault: { height: 5.7, span: 14, offset: 1.05, finish: 'smoke', rib: 'flush' },
        tubeHeight: 3.65, reflection: {
            target: 'platform', polishedLetters: true, tint: [1, .953, .852],
            main: { course: 1.26, power: 2.96, slope: -.006 },
        },
    }),
    springVandam: band('Spring St · Vandam repairs', 'https://www.nycsubway.org/perl/show?73011', '#142869', 1, {
        edge: '#17142b', bandSurface: 'satin', glaze: '#dcd0c9', above: 5.8, below: 3,
        repairs: [
            { before: -2, course: 'full', count: 2, color: '#ebddd3' },
            { after: -7, course: 'full', count: 4, color: '#e1d9cd' },
        ],
        repeat: { badge: 'SPRING', plaques: [
            { at: { before: 5 }, repair: { missing: [2, 3, 4], above: 1, color: '#ede7ef' } },
            { at: { after: 5 } },
        ] },
        vault: { height: 5.2, span: 14, offset: -1.2, finish: 'smoke' },
        base: {
            kind: 'platform', courses: 12, frame: 'caption',
            stone: { sockets: { spacing: 14, offset: -1 }, granite: '#716555' },
            view: { distance: 39, paving: '#514938' },
        },
        tubeHeight: 3.9, reflection: {
            target: 'platform', tint: [.92, .96, 1.06], nearTubeSeparation: .215,
            main: { course: 1.58, power: 3.69, slope: -.012, span: { center: -6, radius: 24 } },
            second: { course: 3.98, power: 1.09, slope: -.02, span: { center: -9, radius: 9.25 } },
        },
    }),
    springRight: band('Spring St · Right arrow in 1999', 'https://www.nycsubway.org/perl/show?755', '#2a3678', 1, {
        edge: '#14152e', bandSurface: 'glazed', glaze: '#eee6ec', sides: { left: 12, right: 3 }, above: 6.1, below: 3,
        repeat: { badge: 'SPRING', plaques: [{ at: { before: 5 } }] },
        vault: { height: 5.72, span: 14, offset: -1.22, finish: 'concrete', rib: 'flush' },
        base: { kind: 'platform', courses: 12, frame: 'caption', stone: { granite: '#7f7069' } },
        tubeHeight: 3.85, reflection: {
            target: 'platform', main: { course: .346, power: 2.58, slope: .018, span: { center: 3, radius: 14 } },
        },
        illumination: {
            ambient: .35,
            key: { x: 6, y: 6, spreadX: 14.5, spreadY: 12.5, color: [.85, .88, .94] },
            fill: { x: -20, y: -2.3, spreadX: 8.4, spreadY: 7.6, color: [.093, .018, .004] },
        },
    }),
    springGate: band('Spring St · Gate in 2009', 'https://www.nycsubway.org/perl/show?99850', '#0c2c79', 1, {
        edge: '#0c0e18', bandSurface: 'satin', glaze: '#d2d0c9', sides: { left: 21, right: 6 }, above: 7.6, below: 5,
        repeat: { badge: 'SPRING', plaques: [{ at: { before: 3 } }] },
        aboveBand: { bond: 'running', gap: 1 },
        vault: { height: 5.1, span: 14, offset: .31, finish: 'iron' },
        base: {
            kind: 'platform', courses: 12, frame: 'caption', stone: { height: 2.3, granite: '#635e51' },
            view: { distance: 41, paving: '#3d3831' },
        },
        tubeHeight: 3.7, reflection: {
            target: 'platform', tint: [.9, .99, 1.1],
            spot: { center: -3.16, course: 2.51, spreadX: 8.36, spreadY: 1.53, power: 1.17 },
            porcelain: { course: 1.97, power: 1.21, slope: -.023 },
        },
        illumination: {
            ambient: .058,
            key: { x: 2, y: 3.25, spreadX: 20, spreadY: 5.3, color: [.716, .72, .717] },
            fill: { x: -23, y: 2, spreadX: 2.63, spreadY: 4.8, color: [1.52, 1.55, 1.46] },
            bounce: { x: -7, y: 12.8, spreadX: 20, spreadY: 6.9, color: [.168, .166, .179] },
        },
    }),
    // At the underpass the horizontal streak runs below the top of
    // the sign. The remaining tubes are visible end-on in the band.
    springUptown: band('Spring St · To uptown trains', 'Spring_St_IND_td_(2018-11-15)_19_-_Uptown_Trains.jpg', '#001867', 1, {
        ...crossing, glaze: '#e4d9ca', tubeHeight: -1.64,
        vault: { height: 6, span: 14, offset: 0, finish: 'smoke' },
        base: {
            kind: 'platform', courses: 14, frame: 'caption', stone: { granite: '#79674d' },
            view: { distance: 63, paving: '#4a3629', light: 'diffuse' }, stairs: { down: 'right', seat: 'chestnut' },
        },
        reflection: {
            target: 'platform', tint: [.94, .96, 1.1],
            main: {
                course: 1.64, power: 1.91, slope: 0, span: { center: -1.94, radius: 11.8 },
                pairs: [{ top: [.92, -4.31], bottom: [.67, -2.44], separation: .84, power: 2.54 }],
            },
            second: { course: 1.37, power: 1.84, span: { center: -26.3, radius: 10.12, separation: 12.14 } },
        },
        illumination: {
            ambient: .16,
            key: { x: 2.92, y: 1.4, spreadX: 8.82, spreadY: 6.29, color: [.63, .72, .8] },
            fill: { x: -19.7, y: 7.58, spreadX: 14.18, spreadY: 8.1, color: [.901, .898, .789] },
            bounce: { x: 10.9, y: 11.72, spreadX: 18, spreadY: 5.92, color: [1.31, 1.33, 1.44] },
        },
    }),
    springDowntown: band('Spring St · To downtown trains', 'Spring_St_IND_td_(2018-11-15)_28_-_Downtown_Trains.jpg', '#001e8b', 1, {
        ...crossing, glaze: '#e4d8c8', edge: '#07164a', tubeHeight: -2.09, stop: { after: -4 },
        vault: { height: 6, span: 14, offset: -.88, finish: 'smoke' },
        base: {
            kind: 'platform', courses: 14, frame: 'caption', stone: { granite: '#827560' },
            view: { distance: 63, paving: '#6b6458' }, stairs: { down: 'left' },
        },
        reflection: {
            target: 'platform', tint: [.93, .95, 1.04],
            spot: { center: 4.32, course: 2.1, spreadX: 3.38, spreadY: .38, power: 1.32 },
            porcelain: {
                course: 2.09, power: .62, slope: .004, span: { center: -4, radius: 13.5 },
                pairs: [{ top: [-3.88, -4.26], bottom: [-2.44, -2.56], separation: .84, power: 2.18 }],
            },
        },
        illumination: {
            ambient: .127,
            key: { x: -5.35, y: .5, spreadX: 7.1, spreadY: 6.1, color: [.76, .81, .84] },
            fill: { x: -12.1, y: 1.2, spreadX: 4.3, spreadY: 5.8, color: [.21, .2, .22] },
            bounce: { x: -8, y: 20, spreadX: 22, spreadY: 6.5, color: [.98, .87, .76] },
        },
    }),
    springPairs: band('Spring St · Twin lights', 'Spring_St_IND_td_(2018-11-05)_03.jpg', '#06236d', 1, {
        edge: '#0b1233', bandSurface: 'glazed', glaze: '#eee5d0', sides: 4, above: 8.2, below: 3,
        aboveBand: { bond: 'running', gap: 1 },
        vault: { height: 5, span: 14, offset: -.19, finish: 'amber' },
        tubeHeight: -2.51, reflection: {
            target: 'platform', tint: [1, .992, 1.057],
            main: {
                course: 2.54, power: 1.45, slope: -.005, span: { center: .34, radius: 10.23, separation: 12.84 },
                pairs: [
                    { top: [-9.46, -2.09], bottom: [-7.52, -.05], separation: .81, power: 2.16 },
                    { top: [10.8, -1.98], bottom: [9.06, -.12], separation: .82, power: 2.36 },
                ],
            },
            second: { course: 3.9, power: .67, slope: -.032, span: { center: 3, radius: 13 } },
        },
        illumination: {
            ambient: .007,
            key: { x: .4, y: 2.39, spreadX: 28, spreadY: 4.03, color: [1.31, 1.36, 1.34] },
            fill: { x: 0, y: -6.6, spreadX: 24, spreadY: 2.52, color: [.086, .034, .002] },
        },
    }),
};
