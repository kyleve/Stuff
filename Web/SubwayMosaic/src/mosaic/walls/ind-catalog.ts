import { passagePitch, indSquare } from './geometry.ts';
import { band, polishedBand } from './band.ts';
import { crosstownWalls } from './crosstown-catalog.ts';

export const indWalls = {
    penn: band('34 St · Penn', '34_Street_IND_wall_vc.jpg', '#78282c', 3, { beside: 1.5, sides: 6 }),
    pennEarly: band('34 St · Penn in 1999', 'https://www.nycsubway.org/perl/show?692', '#68212c', 3, {
        beside: 0, sides: 6, rows: 3, edge: null, glaze: '#e6e6ea',
    }),
    pennRed: band('34 St · Red band in 1999', 'https://www.nycsubway.org/perl/show?693', '#681a24', 3, {
        rows: 3, edge: null, sides: 14, below: 3, glaze: '#e0e0ea', repeat: { columns: 13 },
    }),
    pennClaret: band('34 St · Claret band in 2007', 'https://www.nycsubway.org/perl/show?67548', '#511924', 3, {
        ...polishedBand, sides: 15, below: 3, edge: '#120f11', glaze: '#e7e2d8', repeat: { columns: 14 },
    }),
    pennLights: {
        ...band('34 St · Across the tracks', '34_Street_IND_wall_vc.jpg', '#53171e', 3, {
            beside: 1.5, sides: 12, below: 3, grid: 'halfRow', edge: '#151215', glaze: '#f0e7df', tubeHeight: .65,
        }),
        badge: '34', badgeRow: 5.5,
        fixture: {
            kind: 'tubes' as const, height: 2.1 * indSquare, period: 23 * indSquare,
            gap: 1.2 * indSquare, radius: .22 * indSquare,
        },
        reflection: { target: 'rail' as const, course: .8, falloff: .33 },
    },
    pennPassage: band('34 St · Garden passage', '34_Street_IND_MSG_vc.jpg', '#572024', 3, {
        ...polishedBand, edge: '#100e0d', sides: 3, glaze: '#ece5da',
    }),
    green: band('Carroll St', 'IND_Carroll_Street_Mosaic.jpg', '#20532c', 2, { edge: '#0f341d' }),
    maize: band('Nostrand Av', 'IND_Fulton_Nostrand_Avenue_Mosaic_Name_Tablet.jpg', '#d99220', 4, { edge: '#743a23', rows: 3 }),

    // Eighth Avenue
    inwoodBand: band('207 St · 1999', '207_Street_vc.jpg', '#6c2c29', 3, { edge: '#c8c7c2', halfTiles: true, sides: 15, below: 3 }),
    heights168: band('168 St · Broadway', 'IND_Eighth_168th_Street_Tile_Caption.jpg', '#793b47', 3, {
        ...polishedBand, edge: '#111e26', glaze: '#eceadf',
    }),
    upper145: band('145 St · Upper level', '145th_Street_Station_001.jpg', '#8c5b2f', 4, {
        ...polishedBand, sides: 11, edge: '#313236', glaze: '#b3b0a8', surface: 'track',
        step: { direction: 'down', after: 4, stagger: 3 },
    }),
    harlem125: band('125 St · St Nicholas Av', '125th_Street_Station_001.jpg', '#303b2a', 2, {
        ...polishedBand, edge: '#232522', glaze: '#dbceb9', surface: 'track',
    }),
    circle59: band('59 St · Original blue', 'https://www.nycsubway.org/perl/show?709', '#172053', 1, { sides: 14, below: 4 }),
    orchid42: band('42 St · Original orchid', 'https://www.nycsubway.org/perl/show?784', '#462856', 0, { sides: 14, below: 4 }),

    // Concourse
    lower145: band('145 St · Lower level', '145th_Street_-_Brooklyn_Bound_Lower_Level_Platform.jpg', '#ca8322', 4),
    stairs170: band('170 St · Stairs', '170th_Street_Station_02.jpg', '#c26d29', 4,
        { pitch: passagePitch, grid: 'longBrick' }),
    stairs174: band('174–175 Sts · Mezzanine', '174th–175th_Streets_IND_Concourse;_Fenced_West_Mosaic.jpg', '#c1893b', 4,
        { pitch: passagePitch, gap: 0 }),
    eighth155: band('155 St · Eighth Av', '155_plat_8th_Av_IND_jeh.JPG', '#b86e16', 4, { grid: 'longBrick', gap: 2 }),
    river: band('161 St · River Av', '161st_Street_Mosaic_Tile.jpg', '#bb741a', 4),
    grandConcourse: band('167 St · 170 St', 'IND_Concourse_Line_-_East_167th_Street_Station.jpg', '#be6824', 4, { grid: 'longBrick', gap: 2 }),
    concourse170: band('170 St · White surround', 'IND_170th_Street_Mosaic.jpg', '#a7551b', 4, {
        grid: 'concourseBrick', gap: 2, glaze: '#d8dbd9', edge: '#0c0f0e', tubeHeight: 2.3,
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
    concourse174: band('174–175 Sts', '174th–175th_Streets_IND_Concourse_175th_Mosaics.jpg', '#c88423', 4),
    tremont: band('Tremont Av', 'https://www.nycsubway.org/perl/show?159113', '#782930', 3, { rows: 3 }),
    claret: band('182–183 Sts', 'IND_Concourse_182nd-183rd_Streets_Mosaic_Name_Tablet.jpg', '#822533', 3),
    fordham: band('Fordham Rd', 'IND_Concourse_Fordham_Road_Mosaic_and_Stair.jpg', '#3d3252', 0, { rows: 3 }),
    kingsbridge: band('Kingsbridge Rd', 'IND_Kingsbridge_Rd_11.JPG', '#303d84', 1, { edge: '#252442' }),
    bedfordPark: band('Bedford Park Blvd', 'Bedford_Pk_Blvd_IND_td_(2019-03-29)_16.jpg', '#226043', 2, { rows: 3, edge: '#174239' }),
    norwood: band('Norwood · 205 St', 'Norwood–205th_St_IND_td_(2019-03-29)_07.jpg', '#878b6b', 2, { edge: '#527c78' }),

    ...crosstownWalls,

    // Queens Boulevard
    seventh: band('7 Av · 53 St', 'Seventh_Avenue_Mosaics-2.JPG', '#292642', 0, { rows: 3, tubeHeight: 3.2, halfTiles: true, sides: 6, below: 4 }),
    lostEly: band('23 St · Ely Avenue', 'Court_Square_NYC_Subway_Complex_-_014.jpg', '#98492b', 3, { edge: '#361e1a' }),
    queensPlaza: band('Queens Plaza', 'Queens_Plaza_Station_004.jpg', '#161327', 0, { rows: 3, gap: 2 }),
    purple: band('46 St · Steinway St', 'IND_Queens_Boulevard_46th_Street_Northbound_Platform.jpg', '#443d66', 0),
    fortySixExit: band('46 St · 48 St exit', 'IND_Queens_Boulevard_46th_Street_Mosaic.jpg', '#322c4a', 0, {
        glaze: '#eae3db', edge: '#100f15', tubeHeight: 4.5,
        reflection: {
            target: 'platform', nearTubeSeparation: .303, tint: [.94, 1.02, 1.22],
            main: { course: 1.47, power: 2.88, slope: -.009 },
            second: { course: .68, power: 1.99, span: { center: .6, radius: 10 } },
        },
        illumination: {
            ambient: .54,
            key: { x: -1.6, y: -1.1, spreadX: 12, spreadY: 4, color: [.379, .366, .414] },
            fill: { x: 4, y: 5.5, spreadX: 20, spreadY: 3.1, color: [.45, .43, .412] },
        },
    }),
    northern: band('Northern Blvd', 'Northern_Blvd_Station_Mosaic_Tile_002.jpg', '#77566a', 0),
    lostRowan: band('Rowan Street', 'https://forgotten-ny.com/wp-content/uploads/2012/01/rowan.jpg', '#6a4f74', 0),
    roosevelt: band('Roosevelt Av', 'Roosevelt-74th_Mosaic.jpg', '#19395d', 1, { rows: 3, gap: 2 }),
    elmhurst: band('Elmhurst Av', 'Elmhurst_Avenue_Station_Mosaic_Tile_003.jpg', '#3d7399', 1),
    elmhurstHospital: band('Elmhurst · City Hospital', 'Elmhurst_Avenue_-_City_Hospital_Mosaic-1.jpg', '#3d7399', 1),
    blue: band('Grand Av', 'Grand_Av_wall_vc.jpg', '#427fb0', 1),
    woodhaven: band('Woodhaven Blvd', 'Wood_haven_Blvd_Station_Mosaic_Tile.jpg', '#89acc4', 1, { gap: 2 }),
    rego: band('63 Dr · Rego Park', '63rd_Drive–Rego_Park_IND_4339900990_1316d075c1.jpg', '#5499b5', 1),
    forest: band('67 Av', '67th_Avenue_Station.JPG', '#45809d', 1),
    continentalBand: band('Forest Hills · 71 Av', '71st-Forest_Hills_Subway_Station_by_David_Shankbone.jpg', '#7baa8c', 2, { rows: 3 }),
    seventyFive: band('75 Av', '75th_Avenue_IND_Queens_Mosaics.JPG', '#8fac88', 2),
    turnpike: band('Kew Gardens · Union Tpke', 'Kew_Gardens_-_Jamaica_Bound_Platform.jpg', '#cf9d32', 4, { rows: 3 }),
    lostVan: band('Van Wyck Boulevard', 'Van_Wyck_Blvd.JPG', '#dbab49', 4),
    sutphin: band('Sutphin Blvd', 'Sutphin_Blvd_Station_Mosaic_Tile.jpg', '#e9c342', 4),
    parsons: band('Parsons Blvd', 'Parsons_Blvd;_IND_Queens_Blvd;_Crooked_Mosaic_Stripe.jpg', '#b83f2b', 3, { rows: 3 }),
    jamaica169: band('169 St', 'IND_Queens_Boulevard_169th_Street_Northbound_Platform.jpg', '#b93d24', 3),
};

export type IndWall = keyof typeof indWalls;
