import { band } from './band.ts';
import { passagePitch } from './geometry.ts';

const east167 = {
    grid: 'concourseBrick', aboveBand: { bond: 'running' }, tubeHeight: 3, edge: '#121012',
} as const;

const east170 = {
    grid: 'concourseBrick', gap: 2, aboveBand: { bond: 'upright' }, edge: '#0c0f0e', tubeHeight: 2.3,
} as const;

export const concourseWalls = {
    lower145: band('145 St · Lower level', '145th_Street_-_Brooklyn_Bound_Lower_Level_Platform.jpg', '#ca8322', 4),
    stairs170: band('170 St · Stairs', '170th_Street_Station_02.jpg', '#c26d29', 4,
        { pitch: passagePitch, grid: 'longBrick' }),
    stairs174: band('174–175 Sts · Mezzanine', '174th–175th_Streets_IND_Concourse;_Fenced_West_Mosaic.jpg', '#c1893b', 4,
        { pitch: passagePitch, gap: 0 }),
    eighth155: band('155 St · Eighth Av', '155_plat_8th_Av_IND_jeh.JPG', '#b86e16', 4, { grid: 'longBrick', gap: 2 }),
    river: band('161 St · River Av', '161st_Street_Mosaic_Tile.jpg', '#bb741a', 4),
    grandConcourse: band('167 St · 170 St', 'https://www.nycsubway.org/perl/show?157792', '#be6824', 4, {
        grid: 'longBrick', gap: 2, tubeHeight: 2.4,
        reflection: {
            target: 'platform', nearTubeSeparation: .105, tint: [.96, .85, .77],
            main: { course: -3.74, slope: .049, power: .49 },
            second: { course: -2.35, slope: .034, power: .24, span: { center: 2.1, radius: 5 } },
        },
        illumination: {
            ambient: .067,
            key: { x: 3.5, y: 2.18, spreadX: 4.4, spreadY: 6.87, color: [.26, .207, .187] },
            fill: { x: -3.41, y: 1.64, spreadX: 2.68, spreadY: 7.4, color: [.101, .087, .077] },
        },
    }),
    mcclellan: band('167 St · McClellan St', 'Reopening_of_167_St_on_the_B,_D_lines_(46701858951).jpg', '#a9570c', 4, {
        ...east167, glaze: '#e1dddc', beside: -5.2, step: { before: 2, stagger: 3, direction: 'down' },
        repeat: { badge: '167', centers: [{ before: 10.2 }] },
        vault: { height: 10.5, span: 13, offset: 1.3, finish: 'cream', rib: 'flush' },
        reflection: {
            target: 'platform', nearTubeSeparation: .226, tint: [1.1, .96, .87],
            main: { course: 1.88, slope: -.046, power: 2.51, span: { center: -2.5, radius: 14.3 } },
            second: { course: 1.25, slope: -.066, power: 1.53, span: { center: -4.29, radius: 8.73 } },
        },
        illumination: {
            ambient: .056,
            key: { x: -3.5, y: 9.6, spreadX: 18.3, spreadY: 8.15, color: [.98, .884, .859] },
            fill: { x: -2.1, y: -9.45, spreadX: 13, spreadY: 10, color: [.12, .087, .02] },
        },
    }),
    concourseBench: band('167 St · Bench', 'Reopening_of_167_St_on_the_B,_D_lines_(46701858381).jpg', '#b5630d', 4, {
        ...east167, gap: 2, glaze: '#e4ddd9',
        vault: { height: 17.64, span: 14, offset: 5, finish: 'cream', rib: 'flush' },
        repeat: { badge: '167', centers: [{ before: 15.1 }] },
        base: {
            kind: 'platform', courses: 11, view: { distance: 27, paving: '#fff1dd' },
            bench: { offset: .23, finish: 'oak' }, stone: { sockets: { offset: -12.6, spacing: 31 }, granite: '#ad9f95' },
        },
        reflection: {
            target: 'platform', nearTubeSeparation: .27, tint: [1.09, .98, .88],
            main: { course: 3.85, slope: -.012, power: 2.37 },
            second: { course: 4.96, slope: .011, power: 1.5, span: { center: -1, radius: 14 } },
        },
        illumination: {
            ambient: .12,
            key: { x: 1.3, y: 10.25, spreadX: 21.6, spreadY: 9.2, color: [.64, .575, .5] },
            fill: { x: -.83, y: 13.8, spreadX: 16.6, spreadY: 8.4, color: [.215, .203, .215] },
        },
    }),
    east167: band('167 St · Stepped band in 1999', 'https://www.nycsubway.org/perl/show?835', '#bf7443', 4, {
        ...east167, gap: 2, glaze: '#e9e8f1', step: { after: 3, stagger: 3, direction: 'down' },
        repeat: { badge: '167', centers: [{ before: 12.1 }, { after: 9.5 }] },
        reflection: {
            target: 'platform', nearTubeSeparation: .26,
            main: { course: 3.6, power: 3.4, span: { center: -7.57, radius: 7.4 } },
            second: { course: 4.65, power: 2.22, span: { center: -6.6, radius: 16 } },
        },
        illumination: {
            ambient: .105,
            key: { x: 7.75, y: 1.8, spreadX: 5.8, spreadY: 11.55, color: [.75, .87, 1.245] },
            fill: { x: 8.1, y: 2, spreadX: 1.9, spreadY: 2.35, color: [.37, .44, .76] },
        },
    }),
    concourse170: band('170 St · White surround', 'IND_170th_Street_Mosaic.jpg', '#a7551b', 4, {
        ...east170, glaze: '#d8dbd9',
        reflection: {
            target: 'platform', nearTubeSeparation: .3, tint: [.79, .96, 1.21],
            main: { course: 1.98, power: 2.85, slope: .005, span: { center: 3.74, radius: 3.23 } },
            second: { course: .72, power: 3.25, slope: .041, span: { center: 1.43, radius: 7.33 } },
        },
        illumination: {
            ambient: .4,
            key: { x: 2.7, y: -3.5, spreadX: 5, spreadY: 6, color: [.24, .32, .395] },
            fill: { x: -1, y: 6.4, spreadX: 12, spreadY: 4, color: [.4, .444, .472] },
        },
    }),
    concourse171: band('170 St · 171 St exit in 1999', 'https://www.nycsubway.org/perl/show?841', '#bd7c46', 4, {
        ...east170, glaze: '#f1edf0', edge: '#291e22',
        reflection: {
            target: 'platform', diffuserHeight: 1.4,
            main: { course: 11.42, power: 2.25, span: { center: -6.5, radius: 2 } },
        },
        illumination: {
            ambient: .084,
            key: { x: -4.43, y: 3.4, spreadX: 4.64, spreadY: 7.52, color: [1, 1.07, 1.3] },
            fill: { x: .37, y: 3.42, spreadX: 2.56, spreadY: 4.83, color: [.44, .456, .575] },
        },
    }),
    concourseName: band('170 St · Amber stripe', '170th_Street_Station_09.jpg', '#813e0d', 4, {
        ...east170, glaze: '#ead9d6', above: 7.5, below: 3,
        vault: { height: 5.49, span: 14, offset: .45, finish: 'ivory', rib: 'flush' },
        reflection: {
            target: 'platform', diffuserHeight: 2.65, tint: [.65, .79, 1.16],
            main: { course: 1.98, slope: -.02, power: 2.46, span: { center: 3.68, radius: 5.9 } },
            second: { course: .89, slope: -.012, power: .135, span: { center: -4.63, radius: 6.43 } },
        },
        illumination: {
            ambient: .863,
            key: { x: 2.1, y: 9, spreadX: 9.5, spreadY: 12.4, color: [.25, .29, .37] },
            fill: { x: 0, y: -8.32, spreadX: 12, spreadY: .54, color: [3.74, 6, 2.18] },
        },
    }),
    concourseVault: band('170 St · Vault in 2008', 'https://www.nycsubway.org/perl/show?90168', '#cc710c', 4, {
        ...east170, glaze: '#e8d7c9', above: 9, below: 4,
        repeat: { badge: '170', centers: [{ before: 12.6 }] },
        vault: { height: 5.53, span: 14.1, offset: .09, finish: 'cream', rib: 'flush' },
        reflection: {
            target: 'platform', nearTubeSeparation: .277, tint: [1.16, .88, .72],
            main: { course: 3.32, slope: -.068, power: 3.71, span: { center: -.62, radius: 6.77, separation: 13.4 } },
            second: { course: 4.27, slope: -.04, power: 2.68, span: { center: -9.58, radius: 7.6 } },
        },
        illumination: {
            ambient: .212,
            key: { x: 3.4, y: 7.8, spreadX: 29, spreadY: 11.8, color: [.58, .405, .28] },
            fill: { x: .88, y: -13.5, spreadX: 17.8, spreadY: 3.5, color: [.41, .285, .085] },
        },
    }),
    concourse174: band('174–175 Sts', '174th–175th_Streets_IND_Concourse_175th_Mosaics.jpg', '#c88423', 4),
    tremont: band('Tremont Av', 'https://www.nycsubway.org/perl/show?159113', '#782930', 3, { rows: 3 }),
    claret: band('182–183 Sts', 'IND_Concourse_182nd-183rd_Streets_Mosaic_Name_Tablet.jpg', '#822533', 3),
    fordham: band('Fordham Rd', 'IND_Concourse_Fordham_Road_Mosaic_and_Stair.jpg', '#3d3252', 0, { rows: 3 }),
    kingsbridge: band('Kingsbridge Rd', 'IND_Kingsbridge_Rd_11.JPG', '#303d84', 1, { edge: '#252442' }),
    bedfordPark: band('Bedford Park Blvd', 'Bedford_Pk_Blvd_IND_td_(2019-03-29)_16.jpg', '#226043', 2, { rows: 3, edge: '#174239' }),
    norwood: band('Norwood · 205 St', 'Norwood–205th_St_IND_td_(2019-03-29)_07.jpg', '#878b6b', 2, { edge: '#527c78' }),
};
