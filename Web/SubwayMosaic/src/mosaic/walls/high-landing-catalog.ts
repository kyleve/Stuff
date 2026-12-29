import { passagePitch as pitch } from './geometry.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_';
// From the F in the wide photograph, fourteen courses of white tile
// lead down to the granite. Its foot falls just over two courses lower.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_07.jpg
const lower = {
    glaze: '#ece6d9', surface: { surface: 'satin', grout: [102, 87, 68] }, tubeHeight: 3.36,
    base: {
        kind: 'platform', frame: 'caption', courses: 14, stone: { height: 2.36, granite: '#938574' },
        view: { eyeHeight: 9.7, distance: 28, paving: '#806c5b' },
    },
} as const;

// The two western walls have one more white course below the arrows.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-08-23)_08.jpg
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2023-04-17)_04_-_Lower_Mezzanine.jpg
const west = {
    ...lower.base, courses: 15,
    stone: { height: 1.95, granite: '#9c8970' },
} as const;

const bounce = { x: -2.8, y: 12.7, spreadX: 24, spreadY: 3.79, color: [1.35, 1.28, 1.17] } as const;

// The strongest reflection crosses the white tile between exits.
// In each closer view it falls nearer the edge facing the other name.
function strip(center: number, radius: number, course: number) {
    return {
        target: 'platform', tint: [1.05, 1.07, 1.19], nearTubeSeparation: .118,
        main: { course, power: 1.92, heightScale: .72, span: { center, radius } },
        glassSpots: [{ shape: 'strip', center, course: course + .02, power: 1.04, spreadX: .62 * radius, spreadY: .39 }],
    } as const;
}

export const highLandings = {
    highExitsEarly: {
        ...lower, title: 'High St · Street exits in 2009', above: 2.49, below: 4.82, sides: 1.15,
        photo: 'https://forgotten-ny.com/2012/03/high-street-station/',
        reflection: { target: 'platform', main: { course: 1.15, power: .08, span: { center: 7.7, radius: 8 } } },
        illumination: {
            ambient: .223, bounce: { ...bounce, color: [.81, .73, .63] },
            key: { x: 9.56, y: 3.4, spreadX: 10.84, spreadY: 6.52, color: [1.218, 1.403, 1.826] },
            fill: { x: -7.37, y: 4.15, spreadX: 12.14, spreadY: 3.37, color: [.771, .604, .359] },
        },
    },
    highExits: {
        ...lower, title: 'High St · Street exits in 2019', above: 2.46, below: 4.73, sides: 1.2,
        photo: commons + '03.jpg',
        reflection: {
            ...strip(-.48, 5.29, 1.64),
            second: { course: 1.66, power: 4, heightScale: .52, span: { center: .5, radius: 1.08 } },
        },
        illumination: {
            ambient: .017, bounce,
            key: { x: -3.03, y: 3.87, spreadX: 10.08, spreadY: 2.02, color: [1.116, 1.38, 1.737] },
            fill: { x: -2.39, y: 3.75, spreadX: 9.44, spreadY: 2.78, color: [.61, .344, .041] },
        },
    },
    highFultonLeft: {
        ...lower, title: 'High St · Fulton St close-up', above: 1.23, below: 1.29, sides: .92,
        photo: commons + '05.jpg', reflection: strip(.85, 5.21, 1.69),
        illumination: {
            ambient: .016, bounce,
            key: { x: -.28, y: 3.46, spreadX: 6.52, spreadY: 2.4, color: [1.68, 1.294, .703] },
            fill: { x: .72, y: 3.26, spreadX: 7.81, spreadY: 1.7, color: [.351, .737, 1.352] },
        },
    },
    highAdamsRight: {
        ...lower, title: 'High St · Adams St close-up', above: 1.3, below: 1.24, sides: .93,
        photo: commons + '04.jpg', reflection: strip(-3.54, 3.43, 1.52),
        illumination: {
            ambient: .048, bounce,
            key: { x: -1.82, y: 3.23, spreadX: 6.71, spreadY: 2.71, color: [1.736, 1.369, .746] },
            fill: { x: -3.03, y: 3.24, spreadX: 7.87, spreadY: 1.71, color: [.351, .782, 1.531] },
        },
    },
    highCranberry: {
        ...lower, surface: { surface: 'glazed', grout: [76, 65, 60] },
        title: 'High St · Fulton by Cranberry St', above: 3.11, below: 2.97, sides: 1.68,
        photo: 'https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-08-23)_12.jpg',
        base: { ...west, stone: { ...west.stone, sockets: { offset: 1.15, spacing: 10.57 } } },
        reflection: {
            target: 'platform', tint: [1.04, 1.02, .91], nearTubeSeparation: .117,
            main: { course: 1.81, power: .83, heightScale: .76, span: { center: -2.62, radius: 3.52 } },
            second: { course: 2.29, power: 2.8, heightScale: .68, span: { center: .05, radius: 1.47 } },
            glassSpots: [{ shape: 'strip', center: -2.3, course: 1.86, power: .32, spreadX: 2.57, spreadY: .34 }],
        },
        illumination: {
            ambient: .016,
            key: { x: -.92, y: 4.42, spreadX: 10.66, spreadY: 1.99, color: [1.538, 1.525, 1.495] },
            fill: { x: -2.05, y: -1.05, spreadX: 5.18, spreadY: 4.83, color: [.221, .151, .087] },
            bounce: { x: -9.76, y: 12.32, spreadX: 34.41, spreadY: 5.7, color: [1.468, 1.454, 1.327] },
        },
    },
    highGeorge: {
        ...lower, surface: { surface: 'satin', grout: [93, 73, 47] },
        base: { ...west, stone: { ...west.stone, sockets: { offset: .29, spacing: 16.2 } } },
        title: 'High St · Hotel St. George', above: 5.84, below: 2.1, sides: 1.1,
        photo: 'https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2023-04-17)_05_-_Lower_Mezzanine.jpg',
        reflection: { target: 'platform', main: { course: 1.25, power: .23, span: { center: 7.7, radius: 8 } } },
        illumination: {
            ambient: .016,
            key: { x: -.6, y: 5.29, spreadX: 5.14, spreadY: 3, color: [.677, .563, .303] },
            fill: { x: 9.81, y: .2, spreadX: 9.29, spreadY: 6.18, color: [.706, .568, .321] },
            bounce: { x: 6.42, y: 15.12, spreadX: 25.63, spreadY: 6.57, color: [1.66, 1.694, 1.738] },
        },
    },
    highAdamsBench: {
        ...lower, title: 'High St · Adams St bench', above: 4.82, below: 1.91, sides: 2.81,
        photo: commons + '17.jpg', tubeHeight: 3.33,
        fixture: {
            kind: 'tubes', height: 3.26 * pitch, period: 56 * pitch, gap: 36.48 * pitch,
            radius: .237 * pitch, offset: -20.51 * pitch,
        },
        base: {
            ...lower.base, courses: 15,
            stone: { height: 1.86, granite: '#695847', sockets: { offset: -9.73, spacing: 63 } },
            view: { eyeHeight: 12.18, distance: 30.28, across: -7.51, paving: '#836e55' },
        },
        reflection: {
            target: 'platform', tint: [.85, .89, 1.03],
            main: { course: .17, power: .124, heightScale: 1.41, span: { center: 3.14, radius: 7.4 } },
        },
        illumination: {
            ambient: .134,
            key: { x: 6.19, y: .64, spreadX: 6.98, spreadY: 2.29, color: [3.39, 3.52, 3.89] },
            fill: { x: -3.17, y: 7.49, spreadX: 11.24, spreadY: 5.95, color: [1.417, 1.457, 1.33] },
            bounce: { x: 7.22, y: 18.69, spreadX: 14.04, spreadY: 6.83, color: [1.29, 1.412, 1.361] },
        },
    },
} as const;
