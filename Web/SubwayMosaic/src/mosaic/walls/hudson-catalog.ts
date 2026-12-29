import { band } from './band.ts';

// The old H AND M sits one course below a band of three squares
// and two half-tiles. Above them is a row of squares before the
// smaller white bricks begin. The 1998 skin covers that brickwork.
// https://www.nycsubway.org/perl/show?5673
// https://www.nycsubway.org/perl/show?5644
// https://www.nycsubway.org/perl/show?759
// https://www.nycsubway.org/perl/show?761
const original = {
    rows: 3, aboveBand: { bond: 'running', gap: 1 }, tubeHeight: 14.29,
    vault: { height: 12.32, span: 13.41, offset: -.42, finish: 'iron', rib: 'flush' },
} as const;

const bays = {
    kind: 'track', columns: 8, interval: 40, recess: { rows: 7 }, frame: 'caption', skirt: '#1d171d',
    bed: { distance: 51, paving: '#888072', channel: 'dry', edge: 'painted' },
} as const;

export const hudsonWalls = {
    hudsonTerminal: band('World Trade Center · E platform in 1971', 'https://www.nycsubway.org/perl/show?5673', '#4b2e3f', 0, {
        ...original, edge: '#604550', glaze: '#e9e4e4', repeat: { columns: 20 },
        sides: 6.63, above: 7.33, below: 5.84,
        base: {
            ...bays, offset: 1.21, skirt: '#654651', columns: 9, recess: { rows: 7, paint: '#ddc64c' },
            bed: {
                ...bays.bed, distance: 64, paving: '#77837c',
                piers: { depth: 35.7, badge: 'CHMBRS', plate: 'enamel' },
            },
        },
        illumination: {
            ambient: .442,
            key: { x: -5.86, y: 5.56, spreadX: 8.54, spreadY: 6.42, color: [.772, .841, .949] },
            fill: { x: 7.2, y: 14, spreadX: 16.24, spreadY: 10.4, color: [.37, .322, .193] },
            bounce: { x: 7.94, y: -6.49, spreadX: 34.57, spreadY: 7.12, color: [.137, .14, .151] },
        },
    }),
    hudsonPrune: band('World Trade Center · Prune in 1997', 'https://www.nycsubway.org/perl/show?759', '#595551', 0, {
        ...original, edge: '#463f50', glaze: '#efeee8', surface: 'satin', bandSurface: 'glazed',
        sides: 7.1, above: 8.82, below: 6.84,
        base: { ...bays, offset: -18.41, detail: 'hudsonPrune' },
        reflection: {
            target: 'platform', tint: [1.13, 1, .705], diffuserHeight: 2.21,
            main: { course: -3.8, power: 1.61, heightScale: 2.63, span: { center: -8.01, radius: 7.24, separation: 20.08 } },
            second: { course: -3.11, power: .156, heightScale: 5.13, span: { center: -.83, radius: 36.93 } },
        },
        illumination: {
            ambient: .616,
            key: { x: 6.38, y: 5.33, spreadX: 19.7, spreadY: 9.72, color: [1.013, 1.036, 1.145] },
            fill: { x: -16.86, y: -2.31, spreadX: 10.39, spreadY: 7.42, color: [.349, .377, .262] },
            bounce: { x: 20.78, y: -5.16, spreadX: 9, spreadY: 8.61, color: [.31, .388, .468] },
        },
    }),
    hudsonRetile: band('World Trade Center · Retiling in 1998', 'https://www.nycsubway.org/perl/show?761', '#513b46', 0, {
        ...original, edge: '#352337', glaze: '#ded7d6', bandSurface: 'glazed',
        sides: { left: 8, right: 15.2 }, above: 12, below: 12,
        base: { ...bays, offset: 1, detail: 'hudsonRetile' },
        reflection: {
            target: 'platform', tint: [1.14, .828, .504],
            main: { course: -3.66, slope: -.063, power: .791, heightScale: 2.5, span: { center: -4.1, radius: 5.54, separation: 15.5 } },
            second: {
                course: -1.67, power: 1.718, heightScale: 4.32, panelColor: [.637, .702, 1.259],
                span: { center: 12.55, radius: 4.19 },
            },
        },
        illumination: {
            ambient: .412,
            key: { x: -3, y: 3.12, spreadX: 10.24, spreadY: 9.96, color: [.694, .551, .522] },
            fill: { x: 15.7, y: 6.84, spreadX: 14.4, spreadY: 10.32, color: [.563, .645, .871] },
            bounce: { x: -24.31, y: 6.78, spreadX: 11.28, spreadY: 10.4, color: [.534, .532, .746] },
        },
    }),
};
