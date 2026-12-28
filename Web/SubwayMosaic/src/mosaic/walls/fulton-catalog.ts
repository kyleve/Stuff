import { band } from './band.ts';
import { fultonPipes } from './fulton-pipes.ts';

const track = {
    kind: 'track', frame: 'caption', skirt: '#201d20', below: 14, span: 42,
    bore: { radius: 20, center: 9.5, above: 5 },
    bed: { distance: 46, paving: '#78674e', channel: 'dry' },
} as const;

const curved = {
    surface: 'streaked', bandSurface: 'streaked', tubeHeight: 9.3,
} as const;

export const fultonWalls = {
    nassauAmber: band('Broadway–Nassau · Train shadow in 1990', 'https://www.nycsubway.org/perl/show?108105', '#2a343e', 0, {
        ...curved, edge: '#19151b', glaze: '#efe9dc', repeat: { columns: 42 },
        sides: 5.8, above: 6.42, below: 4.46,
        base: { ...track, below: 15, draw: fultonPipes('shadow') },
        reflection: {
            target: 'platform', tint: [.81, .785, .42],
            rolled: { course: -3.19, power: .036, heightScale: .63, span: { center: 6.13, radius: 4.8 } },
            second: {
                cab: { tail: [7.36, .17], slope: -.905, interval: 7.1, power: .19, from: -.78 },
                panelColor: [2.71, .37, .039],
            },
        },
        illumination: {
            ambient: .016,
            key: { x: -4.16, y: 8.46, spreadX: 4.57, spreadY: 10.36, color: [.622, .51, .181] },
            fill: { x: 10.09, y: 9.6, spreadX: 9.09, spreadY: 12.57, color: [1.294, 1.157, .364] },
            bounce: { x: -11.27, y: 14.97, spreadX: 3.93, spreadY: 4.87, color: [.475, .412, .177] },
        },
    }),
    nassauLong: band('Broadway–Nassau · Long wall in 2009', 'https://www.nycsubway.org/perl/show?98431', '#54526a', 0, {
        ...curved, edge: '#1e212c', glaze: '#e5dfdc', repeat: { columns: 42 },
        sides: { left: 5.5, right: 19.5 }, above: 5.85, below: 14.56,
        base: { ...track, below: 16, bore: { ...track.bore, above: 4.5 }, draw: fultonPipes('long') },
        reflection: {
            target: 'platform', rolled: { course: -2.83, power: .031, heightScale: 1.29, span: { center: 6.18, radius: 5.5 } },
        },
        illumination: {
            ambient: .186,
            key: { x: 2.23, y: 6.93, spreadX: 31.05, spreadY: 5.44, color: [.798, .885, .804] },
            fill: { x: -3.13, y: -3.93, spreadX: 12.13, spreadY: 3.46, color: [.328, .372, .358] },
            bounce: { x: 2.5, y: 9.95, spreadX: 19.93, spreadY: 4.79, color: [.271, .331, .442] },
        },
    }),
    fultonTail: band('Fulton St · Tail light in August 2010', 'https://www.nycsubway.org/perl/show?114078', '#544464', 0, {
        ...curved, edge: '#241d33', glaze: '#e5d9d1', repeat: { columns: 21 },
        sides: { left: 5, right: 19 }, above: 7.2, below: 6.42,
        base: { ...track, below: 15, bore: { ...track.bore, lining: 'steel' }, draw: fultonPipes('tail') },
        reflection: {
            target: 'platform', tint: [1.03, .965, 1.16],
            rolled: { course: -4.24, power: .72, heightScale: 1.86, span: { center: 1.19, separation: 5.12, radius: .37 } },
            second: {
                cab: { tail: [9.15, -1.87], slope: -.47, interval: 8.42, power: 1, from: -10 },
                panelColor: [2.15, .001, .042],
            },
        },
        illumination: {
            ambient: .391,
            key: { x: 6.88, y: 12.62, spreadX: 21.75, spreadY: 8.25, color: [1.519, 1.451, 1.39] },
            fill: { x: 1.68, y: -5.12, spreadX: 4.99, spreadY: 1.71, color: [.88, .68, .389] },
            bounce: { x: 5.33, y: 3.08, spreadX: 9.96, spreadY: 3.85, color: [.255, .201, .125] },
        },
    }),
    fultonHook: band('Fulton St · Yellow pipe in 2015', 'Fulton_St_wall_vc.jpg', '#645b79', 0, {
        ...curved, edge: '#1a192b', glaze: '#e6e0d3', repeat: { columns: 21 },
        sides: { left: 5.6, right: 26.6 }, above: 4.66, below: 11.84,
        base: { ...track, bore: { ...track.bore, above: 4.5 }, draw: fultonPipes('six') },
        reflection: {
            target: 'platform', rolled: { course: -2.1, power: .057, heightScale: 2.41, span: { center: 10.4, radius: 5.68 } },
        },
        illumination: {
            ambient: .412,
            key: { x: 12.16, y: 8.75, spreadX: 32.6, spreadY: 8.42, color: [1.28, 1.262, 1.156] },
            fill: { x: 2.84, y: -4.79, spreadX: 23.05, spreadY: 1.85, color: [.798, .653, .389] },
            bounce: { x: 12.4, y: 8.07, spreadX: 22.35, spreadY: 3.66, color: [.231, .325, .519] },
        },
    }),
    fultonLilac: band('Fulton St · Lilac band in 2024', 'Fulton_Street_NYC_Subway_IND_8th_Avenue_Line_Tiles.jpg', '#665b6b', 0, {
        ...curved, edge: '#1b1622', glaze: '#e9e1d5', repeat: { columns: 21 },
        sides: 1.91, above: 4.65, below: 2.86,
        base: { ...track, draw: fultonPipes('lilac') },
        reflection: {
            target: 'platform',
            rolled: { course: -3.29, power: 2.46, heightScale: .63, span: { center: .49, radius: .551 } },
            second: { course: -2.19, power: .251, heightScale: 4.02, span: { center: 1.67, radius: 3.42 } },
        },
        illumination: {
            ambient: .25,
            key: { x: .8, y: 4.29, spreadX: 19.73, spreadY: 4.38, color: [1.014, 1.074, 1.085] },
            fill: { x: -.45, y: -1.14, spreadX: 12.46, spreadY: 3.65, color: [.372, .431, .464] },
            bounce: { x: -.75, y: -4.96, spreadX: 18.73, spreadY: .845, color: [.965, 1.055, 1.134] },
        },
    }),
    fultonBrace: band('Fulton St · Wall bracket in 2025', 'Fulton_Street_Station_January_2025_001.jpg', '#645c6e', 0, {
        ...curved, edge: '#322f3e', glaze: '#e8dfd1', repeat: { columns: 21 },
        sides: 12.14, above: 5.67, below: 9.36,
        base: { ...track, draw: fultonPipes('brace') },
        reflection: {
            target: 'platform', rolled: { course: -1.86, power: .026, heightScale: 1.61, span: { center: -2.13, radius: 2.1 } },
        },
        illumination: {
            ambient: .212,
            key: { x: .43, y: 7.31, spreadX: 24.29, spreadY: 6.63, color: [.966, .96, 1.028] },
            fill: { x: -.13, y: -5.33, spreadX: 19.13, spreadY: 1.71, color: [.432, .342, .297] },
        },
    }),
};
