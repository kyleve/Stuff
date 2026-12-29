import { band } from './band.ts';
import { indSquare } from './geometry.ts';
import { highTrack } from './high-street.ts';

// Four black squares, then ten white. The upper and lower black
// borders on the two purple courses are each half a square.
// https://commons.wikimedia.org/wiki/File:High_Street_Brooklyn_Bridge_Station_004.jpg
const trim = {
    surface: 'satin', bandSurface: { surface: 'satin', grout: [63, 52, 68] },
    repeat: { columns: 14 }, tubeHeight: 10.3,
} as const;

export const highStreetWalls = {
    highBand: band('High St · Purple band in 1999', 'https://www.nycsubway.org/perl/show?748', '#65517c', 0, {
        ...trim, edge: '#20152c', glaze: '#ede5e3', sides: 1.95, above: 4.13, below: 1.1,
        base: highTrack({ across: 1.47, clamp: 6.59, lining: '#47335b' }),
        reflection: {
            target: 'platform', rolled: { course: -3.65, power: .038, heightScale: .47, span: { center: 2, radius: 7 } },
        },
        illumination: {
            ambient: .292,
            key: { x: 6.66, y: 5.21, spreadX: 15.89, spreadY: 5.49, color: [1.006, 1.079, 1.388] },
            fill: { x: -1.52, y: .94, spreadX: 12.95, spreadY: 10.26, color: [.608, .533, .569] },
            bounce: { x: 3.92, y: 14.63, spreadX: 14.39, spreadY: 3.46, color: [.514, .447, .403] },
        },
    }),
    highTubes: {
        ...band('High St · Lamps in 2007', 'https://www.nycsubway.org/perl/show?74756', '#715e81', 0, {
            ...trim, edge: '#1f1927', glaze: '#ebe4d9', sides: { left: 8.6, right: 18.55 }, above: 14.14, below: 8.21,
            base: highTrack({ across: 3.41, clamp: -2.2, lining: '#493f54', fitting: 'lamps' }),
            illumination: {
                ambient: .163,
                key: { x: -2.63, y: 5.93, spreadX: 17.56, spreadY: 5.22, color: [.52, .473, .372] },
                fill: { x: -7.25, y: -8.5, spreadX: 11.85, spreadY: 4.54, color: [.383, .305, .297] },
                bounce: { x: 20.53, y: 5.38, spreadX: 8.29, spreadY: 6.66, color: [.27, .222, .168] },
            },
        }),
        fixture: { kind: 'tubes' as const, height: 11.07 * indSquare, period: 34 * indSquare,
            radius: .61 * indSquare, gap: 3.5 * indSquare, offset: -1.1 * indSquare },
    },
    highBracket: band('High St · Track bracket in 2009', 'https://www.nycsubway.org/perl/show?97202', '#615463', 0, {
        ...trim, edge: '#1c191a', glaze: '#e4dcc2', sides: { left: 3.91, right: 10.96 }, above: 7.85, below: 4.94,
        base: highTrack({ across: -4, clamp: 3.38, lining: '#24211c', upper: 'triple', fitting: 'bracket' }),
        illumination: {
            ambient: .147,
            key: { x: -4.5, y: 6.23, spreadX: 15.31, spreadY: 9.57, color: [.625, .583, .301] },
            fill: { x: 17.53, y: 7.11, spreadX: 10.94, spreadY: 7.8, color: [.586, .54, .286] },
        },
    }),
    high819: band('High St · 819+00 in 2012', 'High_St_wall_vc.jpg', '#564566', 0, {
        ...trim, surface: 'streaked', edge: '#140e1c', glaze: '#eee8dd', sides: { left: 18.65, right: 5.62 }, above: 4.24, below: 15.68,
        reflection: { target: 'platform', rolled: { course: -3.19, power: .021 } },
        base: highTrack({
            across: -6.53, clamp: 5.05, lining: '#211a18',
            fitting: {
                marker: { address: '819+00', yellow: 7.25, paint: '#ffdb0d', tilt: .009 },
                wear: 'courses', lower: 'pipe',
            },
        }),
        illumination: {
            ambient: .314,
            key: { x: -4.82, y: 6.66, spreadX: 18.31, spreadY: 7.99, color: [.972, .875, .801] },
            fill: { x: -2.3, y: 5.82, spreadX: 11.38, spreadY: 4.62, color: [.365, .462, .555] },
        },
    }),
    highClose: band('High St · Close-up in 2021', 'IND_High_Street_Tile_Caption.jpg', '#55475c', 0, {
        ...trim, edge: '#120e17', glaze: '#f3e9d3', sides: 1.65, above: 4.06, below: 1.32,
        surface: 'streaked', bandSurface: { surface: 'streaked', grout: [74, 61, 75] },
        reflection: { target: 'platform', rolled: { course: -3.41, power: .029, heightScale: .98 } },
        base: highTrack({ across: -.18, clamp: 3.07, lining: '#251925', radius: 38, fitting: 'marks' }),
        illumination: {
            ambient: .494,
            key: { x: -1.47, y: 3.1, spreadX: 17.24, spreadY: 5.3, color: [.999, .949, 1.023] },
            fill: { x: -4.64, y: 1.2, spreadX: 6.22, spreadY: 9, color: [.275, .336, .43] },
        },
    }),
    high818: band('High St · 818+50 in 2024', 'High_Street_Brooklyn_Bridge_Station_004.jpg', '#696469', 0, {
        ...trim, edge: '#413c3c', glaze: '#e4daca', sides: { left: 21.32, right: 7.1 }, above: 8.4, below: 16.84,
        reflection: { target: 'platform', rolled: { course: -3.12, power: .009 } },
        base: highTrack({
            across: -1.5, clamp: 7.1, lining: '#5b5248', upper: 'lit',
            fitting: {
                marker: {
                    address: '818+50', yellow: -5.69, paint: '#ffbd1a', tilt: .119,
                    blue: { offset: -17.28, enamel: '#242a3b' },
                },
                wear: 'waterline', lower: 'cables',
            },
        }),
        illumination: {
            ambient: .307,
            key: { x: -.12, y: 5.91, spreadX: 14.45, spreadY: 6.34, color: [.639, .654, .602] },
            fill: { x: -21.84, y: 5.98, spreadX: 12.14, spreadY: 8.28, color: [.537, .469, .345] },
            bounce: { x: 19.02, y: 6.93, spreadX: 12, spreadY: 7.28, color: [.387, .318, .24] },
        },
    }),
    high820: band('High St · 820+00 in 2026', 'High_Street_Brooklyn_Bridge_Station_014.jpg', '#60516d', 0, {
        ...trim, edge: '#171221', glaze: '#e8e3dc', sides: { left: 12.66, right: 17.8 }, above: 8.72, below: 16.77,
        reflection: { target: 'platform', rolled: { course: -3.8, power: .012 } },
        base: highTrack({
            across: -5.8, clamp: 3.07, lining: '#161419', upper: 'dark',
            fitting: {
                marker: {
                    address: '820+00', yellow: 18.5, paint: '#ffbd1a', tilt: -.012, wire: true,
                    blue: { offset: 7.15, enamel: '#1f4d90', repaint: true },
                },
                wear: 'drips', lower: 'cables',
            },
        }),
        illumination: {
            ambient: .049,
            key: { x: -5.35, y: 6.8, spreadX: 16.15, spreadY: 5.06, color: [.817, .823, .822] },
            fill: { x: -11.97, y: -4.13, spreadX: 14.67, spreadY: 8.64, color: [.394, .451, .415] },
            bounce: { x: 14.57, y: 3.41, spreadX: 13.23, spreadY: 9.89, color: [.342, .389, .382] },
        },
    }),
};
