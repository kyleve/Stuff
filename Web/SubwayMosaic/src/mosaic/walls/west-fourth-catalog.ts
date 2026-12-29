import { band } from './band.ts';
import { indSquare as pitch } from './geometry.ts';

// At West 4 St the dark half tiles frame three full courses. There
// is one row of white squares above the green and another below it.
// The upper and lower levels use the same 42-square bay. In some bays
// the second caption sits one square closer to the first.
// https://commons.wikimedia.org/wiki/File:West_4th_St_td_(2018-05-23)_15.jpg
// https://commons.wikimedia.org/wiki/File:West_4th_Street_Station_View_017.jpg
const interval = 42;
const green = {
    rows: 3, surface: 'track', bandSurface: 'glazed', aboveBand: { bond: 'running', gap: 1 },
} as const;
const edge = { distance: 36.5, paving: '#8b7760' };
const upper = { kind: 'track', bed: { ...edge, channel: 'dry' }, offset: 3, columns: 10, interval, skirt: '#110f14' } as const;
const lower = { kind: 'track', bed: { ...edge, channel: 'wet' }, offset: 3.35, columns: 8, interval, skirt: '#322523' } as const;
const close = {
    sides: 2, repeat: { columns: interval / 2, alternateOffset: -1 },
    illumination: {
        ambient: .35,
        key: { x: -2.5, y: .34, spreadX: 25, spreadY: 3.16, color: [.58, .59, .62] },
        fill: { x: 7, y: -1.4, spreadX: 8, spreadY: 4.3, color: [.07, .065, .085] },
    },
} as const;

export const westFourthWalls = {
    westUpper: band('West 4 St · Upper level', 'West_4th_Street_Station_View_006.jpg', '#2b413f', 2, {
        ...green, ...close, base: { ...upper, frame: 'caption' }, glaze: '#dbd3cc', edge: '#213330',
        repairs: [
            { before: 6, course: 0, count: 2, color: '#355046' },
            { before: 6, course: 1, count: 2, color: '#374e47' },
            { before: 6, course: 2, count: 2, color: '#365148' },
        ],
        tubeHeight: 3.92, reflection: {
            target: 'platform', tint: [.97, 1, 1.08], main: { course: -3.94, power: 2.4, slope: .013, span: { center: -6, radius: 12 } },
            second: { course: -4.99, power: 1.34, span: { center: -1.42, radius: 3.6, separation: 9.45 } },
        },
    }),
    westUpperBay: band('West 4 St · Upper recess', 'West_4th_Street_Station_View_009.jpg', '#395041', 2, {
        ...green, repeat: { columns: interval / 2 }, base: { ...upper, frame: 'wall', detail: 'westUpper' }, sides: { left: 11, right: 22 },
        glaze: '#ece1d8', edge: '#192921', above: 11.5, tubeHeight: 4.03,
        repairs: [
            { before: 2, course: 0, count: 1, color: '#212c29' },
            { before: 2, course: 1, count: 3, color: '#20272b' },
            { before: 2, course: 2, count: 3, color: '#1b2423' },
            { before: 2, course: 'bottom', count: 3, color: '#0d1815' },
        ],
        reflection: {
            target: 'platform', main: { course: -4.76, power: 2.24, slope: .008 },
            second: { course: -4.05, power: 1.43, span: { center: 2.5, radius: 16, separation: 21 } },
        },
        illumination: {
            ambient: .39,
            key: { x: -6, y: 3.8, spreadX: 33, spreadY: 9.8, color: [.61, .6, .58] },
            fill: { x: 8, y: -1.3, spreadX: 18, spreadY: 7.8, color: [.09, .105, .14] },
        },
        vault: { height: 11.35, span: 14, offset: .05, finish: 'iron', rib: 'flush' },
    }),
    westLower: band('West 4 St · Lower level', 'West_4th_Street_Station_View_017.jpg', '#536a60', 2, {
        ...green, ...close, base: { ...lower, frame: 'caption' }, glaze: '#ded1c3', edge: '#435049',
        tubeHeight: 4.77, reflection: {
            target: 'platform', main: { course: -4.6, power: 2.65, slope: .011, span: { center: -.56, radius: 4.3, separation: 7.55 } },
            second: { course: -2.33, power: 1.38, slope: .009, span: { center: 5.93, radius: 5.96 } },
        },
    }),
    westLowerStep: band('West 4 St · Lower step', 'West_4th_Street_Station_View_025.jpg', '#4c5d4e', 2, {
        ...green, ...close, sides: { left: 7, right: 10 }, gap: 0, aboveBand: { bond: 'running', gap: 2 },
        base: { ...lower, frame: 'caption', offset: 23 }, edge: '#273829', glaze: '#e9d5c4', below: 2,
        step: { direction: 'up', before: 4, stagger: 4 },
        repairs: [
            { before: 0, course: 'top', count: 14, color: '#0c1310' },
            { before: 0, course: 0, count: 14, color: '#1e272a' },
            { before: 0, course: 1, count: 14, color: '#1c2829' },
            { before: -5, course: 2, count: 8, color: '#162123' },
            { before: -5, course: 'bottom', count: 5, color: '#11241d' },
        ],
        tubeHeight: 4.8, reflection: {
            target: 'platform', tint: [1.12, 1, .91], main: { course: -4.3, power: 1.69, slope: -.012, span: { center: 3.45, radius: 5.1, separation: 9.6 } },
            second: { course: -3.03, power: 1.32, slope: -.031, span: { center: 1.74, radius: 4.9, separation: 9.8 } },
        },
    }),
    westLowerBay: band('West 4 St · Lower recess', 'West_4th_St_td_(2018-03-22)_03.jpg', '#557669', 2, {
        ...green, repeat: { columns: interval / 2, alternateOffset: -1 },
        base: { ...lower, frame: 'wall', offset: -18.03, detail: 'westLower' }, sides: { left: 24, right: 6 }, edge: '#1b3229', glaze: '#e5d7c7',
        above: 8.1, tubeHeight: 4.16,
        reflection: {
            target: 'platform', diffuserHeight: 1.04, tint: [1, 1.03, 1.08],
            main: { course: -4.15, power: 1.68, span: { center: -9, radius: 17 } },
            second: { course: -2.68, power: 1.12, slope: -.018, span: { center: -16, radius: 14 } },
        },
        illumination: {
            ambient: .42,
            key: { x: -22, y: .4, spreadX: 17, spreadY: 7.7, color: [.5, .466, .35] },
            fill: { x: -2, y: -3.1, spreadX: 16, spreadY: 7.5, color: [.4, .45, .55] },
        },
        vault: { height: 7.35, span: 14, offset: 0, finish: 'smoke', tray: { height: 8.4, drop: 1.14 } },
    }),
    // In the July 2018 view the recess is directly under WEST 4 and
    // the following name rises a course. The camera is back far enough
    // to put the lip about 21 wall squares below the inscription.
    westPlatform: {
        ...band('West 4 St · Across the platform', 'West_4_Street_NYC_Subway.jpg', '#5d776b', 2, {
            // The closer crop keeps the editable W4 plate in view.
            ...green, repeat: { columns: 20.5, alternateOffset: -.5 }, sides: { left: 41, right: 21 },
            base: {
                ...lower, frame: 'wall', offset: 3, interval: 41, detail: 'westPlatform', skirt: '#3d322d',
                bed: { channel: 'wet', distance: 68.5, paving: '#877867', piers: { depth: 42.32, badge: 'W4' } },
            },
            above: 16.72, edge: '#25332e', glaze: '#fcefd9', tubeHeight: 7.75,
            step: { direction: 'up', after: 10, stagger: 4 },
            vault: { height: 18.8, span: 34, offset: 0, finish: 'concrete' },
            reflection: {
                target: 'platform', tint: [1.06, 1, .94], main: { course: -7.04, power: 1.81, slope: .006 },
                second: { course: -8.33, power: 2.8, span: { center: -1.4, radius: 9, separation: 23 } },
            },
            illumination: {
                ambient: .65,
                key: { x: -5, y: .2, spreadX: 57, spreadY: 22, color: [.47, .39, .25] },
                fill: { x: 23, y: -4, spreadX: 12, spreadY: 5, color: [.17, .2, .28] },
            },
        }),
        fixture: {
            kind: 'tubes' as const, height: 15.06 * pitch, period: 26 * pitch,
            gap: 2.23 * pitch, radius: .28 * pitch, offset: -1.74 * pitch,
        },
    },
};
