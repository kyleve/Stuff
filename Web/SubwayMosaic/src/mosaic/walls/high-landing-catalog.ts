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
} as const;
