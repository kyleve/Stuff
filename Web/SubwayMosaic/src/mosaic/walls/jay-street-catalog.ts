import { band } from './band.ts';
import { indSquare as p, type WallSubject } from './geometry.ts';
import { jayDoor } from './jay-door.ts';
import { jayNotice } from './jay-notice.ts';
import { jayPipes } from './jay-pipes.ts';
import { jaySelector } from './jay-selector.ts';
import type { TrackFitting } from './trackside.ts';

// Measure fittings from the first of the three black squares.
// A wider edit moves the entire obstruction by whole columns.
const jayColumns = 3;

function besideJay(fit: (origin: number, bottom: number, sign: WallSubject['sign']) => TrackFitting) {
    return ({ sign, bounds }: WallSubject, bottom: number) => {
        const columns = Math.round((bounds.x + bounds.width - sign.x) / p);
        return fit(sign.x + Math.max(0, columns - jayColumns) * p, bottom, sign);
    };
}

const bed = { channel: 'dry', distance: 49, paving: '#817773' } as const;
const old = {
    rows: 3, tubeHeight: 10.2, repeat: { columns: 14 }, surface: 'streaked', bandSurface: 'glazed',
    vault: { height: 11.6, span: 13.8, offset: 1.7, finish: 'iron', rib: 'flush' },
} as const;

const rebuilt = {
    rows: 3, tubeHeight: 10.9, surface: 'satin', bandSurface: { surface: 'glazed', grout: [97, 92, 105] },
    vault: { height: 12.2, span: 13.35, offset: -.9, finish: 'iron', rib: 'flush' },
} as const;

const bays = {
    kind: 'track', frame: 'caption', headroom: 16.8, fixedColumns: jayColumns, columns: 8, interval: 42, offset: 1.5, skirt: '#211d20', bed,
} as const;

export const jayStreetWalls = {
    jaySelector: band('Jay St · Route selector', 'https://www.nycsubway.org/perl/show?41032', '#233777', 0, {
        ...old, edge: '#222f62', glaze: '#ded6be',
        above: 9.51, below: 3.77, sides: { left: 4.3, right: 9.78 },
        base: { ...bays, offset: 10, recess: { rows: 8, gap: 5 }, fitting: () => ({ draw: jaySelector }) },
        reflection: { target: 'platform', rolled: { course: -4.81, power: .44, heightScale: 1.36, span: { center: 8.94, radius: 9 } } },
        illumination: {
            ambient: .142,
            key: { x: 10.35, y: .71, spreadX: 6.61, spreadY: 6.15, color: [.851, .83, .939] },
            fill: { x: -6.19, y: 3.88, spreadX: 9.7, spreadY: 6.36, color: [.811, .806, .855] },
            bounce: { x: -.71, y: -7.12, spreadX: 2.82, spreadY: 4.23, color: [.274, .271, .297] },
        },
    }),
    jayDoor: band('Jay St · Money train door', 'Jay_money_train_door_jeh.JPG', '#375f97', 0, {
        ...old, edge: '#344884', glaze: '#ece3d0',
        above: 10.87, below: 15.85, sides: { left: 5.41, right: 41.57 },
        vault: { ...old.vault, finish: 'whitewash' },
        base: {
            ...bays, offset: 14.9, recess: { rows: 10, gap: 4, trim: 'ochre' },
            fitting: besideJay(jayDoor),
        },
        reflection: { target: 'platform', rolled: { course: -4.73, power: 2.21, heightScale: 1.31, span: { center: 3.5, radius: 12.4 } } },
        illumination: {
            ambient: .374,
            key: { x: 2.33, y: 1.12, spreadX: 14.89, spreadY: 15.41, color: [.645, .723, .771] },
            fill: { x: 29.41, y: -1.54, spreadX: 3.74, spreadY: 5.76, color: [3.08, 3.42, 3.92] },
            bounce: { x: -2.66, y: 9.52, spreadX: 16.39, spreadY: 5.05, color: [.456, .546, .834] },
        },
    }),
    jayStripes: band('Jay St · Warning stripes', 'NYC,_Jay_St.jpg', '#181531', 0, {
        ...rebuilt, edge: ['#282a2a', '#394757'], glaze: '#ebe3d5',
        above: 8.19, below: 15.75, sides: { left: 21.2, right: 10.25 }, repeat: { columns: 19 },
        base: { ...bays, interval: 38, recess: { rows: 9, gap: 3, trim: 'diagonal' } },
        reflection: {
            target: 'platform', rolled: { course: -6.14, power: 2.6, slope: -.018, heightScale: 1.41 },
            second: { course: -5.65, power: 1.1, slope: -.02, heightScale: 1.29 },
        },
        illumination: {
            ambient: .331,
            key: { x: -4.71, y: 8.56, spreadX: 21.05, spreadY: 10.5, color: [.699, .597, .68] },
            fill: { x: 6.5, y: -5.74, spreadX: 11.05, spreadY: 9.35, color: [.269, .237, .285] },
            bounce: { x: -27.45, y: 1.09, spreadX: 11.01, spreadY: 11.18, color: [.512, .534, .6] },
        },
    }),
    jayPipes: band('Jay St · Exposed pipes', 'Jay_Street_MetroTech_td_12_-_IND.jpg', '#201d43', 0, {
        ...rebuilt, edge: ['#363133', '#596576'], glaze: '#eeeadd',
        above: 7.35, below: 10.85, sides: { left: 6.71, right: 16.89 }, repeat: { columns: 19 },
        base: {
            ...bays, interval: 38, columns: 7, recess: { rows: 9, gap: 3, trim: 'diagonal' },
            fitting: besideJay(jayPipes),
        },
        reflection: {
            target: 'platform', rolled: { course: -5.24, power: 2.41, slope: .012, heightScale: 1.32 },
            second: { course: -5.88, power: 2.06, slope: .014, heightScale: 1.37 },
        },
        illumination: {
            ambient: .331,
            key: { x: -1.17, y: -1.35, spreadX: 14.95, spreadY: 15.11, color: [.737, .73, .747] },
            fill: { x: 8.04, y: 6.72, spreadX: 7.16, spreadY: 4.64, color: [.534, .535, .554] },
            bounce: { x: -12.37, y: 7.2, spreadX: 8.92, spreadY: 5.31, color: [.484, .479, .476] },
        },
    }),
    jayBlack: band('Jay St · Rebuilt caption', 'Jay_Street_Metrotech_Station_002.jpg', '#2a2a3f', 0, {
        ...rebuilt, edge: ['#353036', '#53617a'], glaze: '#ece4dc',
        above: 6.34, below: 3.06, sides: 4.41, repeat: { columns: 21 },
        base: {
            ...bays, offset: .87, recess: { rows: 9, gap: 2 }, fitting: () => ({ draw: jayNotice }),
            bed: { ...bed, distance: 68.5, piers: { depth: 41.4, plate: 'side' } },
        },
        reflection: {
            target: 'platform', rolled: { course: -6.83, power: 2.52, heightScale: 1.4 },
            second: { course: -6.23, power: 1.36, heightScale: 1.22 },
        },
        illumination: {
            ambient: .438,
            key: { x: -.79, y: 8.98, spreadX: 31.16, spreadY: 5.73, color: [.684, .691, .746] },
            fill: { x: -24.73, y: -.36, spreadX: 22.21, spreadY: 11.79, color: [.686, .63, .674] },
            bounce: { x: 27.48, y: -2.3, spreadX: 16.41, spreadY: 7.34, color: [.397, .423, .433] },
        },
    }),
};
