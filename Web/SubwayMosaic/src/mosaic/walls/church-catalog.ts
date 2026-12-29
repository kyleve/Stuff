import { band } from './band.ts';

// The half-height trim is level with the first and last rows of
// glass. The three-by-two eye panels begin one row below that band.
// https://www.nycsubway.org/perl/show?760
// https://www.nycsubway.org/perl/show?813
// https://www.nycsubway.org/perl/show?814
export type ChurchPassage = 'conduit' | 'eyes';

const passage = (church: ChurchPassage) => ({
    rows: 1, grid: 'halfRow', beside: .5, edge: '#160f1c', glaze: '#ede8ee',
    surface: { surface: 'satin', grout: [211, 210, 221] },
    bandSurface: 'satin', tubeHeight: 4.6, above: 3.34, below: 3.63,
    vault: { height: 2.44, span: 13.38, offset: -2.57, finish: 'concrete', rib: 'flush' },
    base: {
        kind: 'platform', church, courses: 13, frame: 'caption', stone: { height: 1.13, granite: '#747072' },
        view: { distance: 51, paving: '#83796b' },
    },
} as const);

export const churchWalls = {
    churchWire: band('World Trade Center · Passage in 1998', 'https://www.nycsubway.org/perl/show?760', '#211734', 0, {
        ...passage('conduit'), sides: { left: 3.39, right: 9.27 },
        reflection: {
            target: 'platform', tint: [1.092, .938, .451],
            main: { course: 4.47, slope: -.215, power: 4.54, heightScale: .666, span: { center: 12.85, radius: 3.91 } },
            second: { course: .404, power: .351, heightScale: 1.08, span: { center: -5.2, radius: 1.22 } },
        },
        illumination: {
            ambient: .127,
            key: { x: -3.74, y: 4.01, spreadX: 8.12, spreadY: 11.88, color: [1.1, 1.219, 1.38] },
            fill: { x: -18.22, y: 5.16, spreadX: 7.89, spreadY: 9.41, color: [.474, .551, .679] },
            bounce: { x: 5.28, y: 6.14, spreadX: 6.5, spreadY: 4.47, color: [.228, .2, .126] },
        },
    }),
    churchEyes: band('World Trade Center · Passage in 1999', 'https://www.nycsubway.org/perl/show?813', '#170e2d', 0, {
        ...passage('eyes'), sides: 8.25, glaze: '#e9e8ef', edge: '#130e26',
        reflection: {
            target: 'platform', tint: [1.139, 1.012, .655],
            main: { course: 3.22, slope: .114, power: .654, heightScale: .648, span: { center: -13.69, radius: 4.56 } },
            second: { course: .417, power: .316, heightScale: 1.03, span: { center: 2.14, radius: 1.56 } },
        },
        illumination: {
            ambient: .039,
            key: { x: 8.96, y: 7.92, spreadX: 9.1, spreadY: 8.36, color: [.82, .869, 1.074] },
            fill: { x: -6, y: 5.85, spreadX: 7.96, spreadY: 4.21, color: [.338, .293, .258] },
            bounce: { x: -.32, y: -6.87, spreadX: 11.45, spreadY: 5.16, color: [.137, .129, .292] },
        },
    }),
};
