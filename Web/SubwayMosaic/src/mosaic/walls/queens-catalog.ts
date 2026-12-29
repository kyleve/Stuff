import { band } from './band.ts';

export const queensWalls = {
    seventh: band('7 Av · 53 St', 'Seventh_Avenue_Mosaics-2.JPG', '#292642', 0, { rows: 3, tubeHeight: 3.2, halfTiles: true, sides: 6, below: 4 }),
    lostEly: band('23 St · Ely Avenue', 'Court_Square_NYC_Subway_Complex_-_014.jpg', '#98492b', 3, { edge: '#361e1a' }),
    queensPlaza: band('Queens Plaza', 'Queens_Plaza_Station_004.jpg', '#161327', 0, { rows: 3, gap: 2 }),
    purple: band('36 St · Violet band', '36th_Street_Station_Mosaic_Tile_002.jpg', '#443d66', 0),
    steinwayBroadway: band('Steinway St · Broadway', 'IND_Queens_Boulevard_Steinway_Street_Mosaic.jpg', '#292844', 0, {
        bandSurface: 'satin', edge: '#0c0c10', glaze: '#ede6e0', tubeHeight: 4.5, sides: 2,
        repairs: [
            { after: -7, course: 0, count: 2, color: '#2e1929' },
            { after: -7, course: 1, count: 2, color: '#291927' },
        ],
        reflection: {
            target: 'platform', nearTubeSeparation: .296, tint: [.82, .95, 1.38],
            main: { course: .9, power: 2.94, slope: .005 },
            second: { course: .31, power: 2.67, span: { center: -1.3, radius: 20 } },
        },
        illumination: {
            ambient: .6,
            key: { x: .3, y: .1, spreadX: 11.9, spreadY: 4.4, color: [.38, .43, .49] },
            fill: { x: -1.1, y: 6.5, spreadX: 21.1, spreadY: 3.7, color: [.43, .43, .45] },
        },
    }),
    steinwayUpper: band('Steinway St · Broadway in 2011', 'https://www.nycsubway.org/perl/show?130075', '#39353d', 0, {
        bandSurface: 'satin', edge: '#241f26', glaze: '#e8e0d3', tubeHeight: 4.45, aboveBand: { bond: 'running' }, above: 5.3, below: 4,
        reflection: {
            target: 'platform', nearTubeSeparation: .297, tint: [1.02, .98, .97],
            main: { course: 1.86, power: 2.86, slope: -.007 },
        },
        illumination: {
            ambient: .2,
            key: { x: -1.3, y: 2.8, spreadX: 13.2, spreadY: 7, color: [.48, .47, .44] },
            fill: { x: -1.5, y: 5.7, spreadX: 11.1, spreadY: 5.3, color: [.4, .41, .48] },
        },
    }),
    steinwayRight: band('Steinway St · 34 Av right', 'Steinway_Street_Station_Mosaic_Tile_001.jpg', '#413a46', 0, {
        bandSurface: 'satin', edge: '#1f1d1a', glaze: '#ece5d7', tubeHeight: 4.35, sides: { left: 1, right: 3 }, below: 5,
        reflection: {
            target: 'platform', nearTubeSeparation: .299, tint: [1.05, 1, .98],
            main: { course: 4.52, power: 3.64, slope: -.005 },
            second: { course: 6.46, power: .42, slope: -.009 },
        },
        illumination: {
            ambient: .47,
            key: { x: -6.3, y: 5.2, spreadX: 16.3, spreadY: 4.9, color: [.32, .32, .33] },
            fill: { x: 10, y: 4.1, spreadX: 13.4, spreadY: 7.7, color: [.4, .39, .4] },
        },
    }),
    steinwayLeft: band('Steinway St · 34 Av left', 'Steinway_Street_Station_Mosaic_Tile_002.jpg', '#191822', 0, {
        bandSurface: 'satin', edge: '#0b0b10', glaze: '#e7dfce', tubeHeight: 4.59, sides: { left: 3, right: 1 }, below: 5,
        reflection: {
            target: 'platform', nearTubeSeparation: .238, tint: [1.02, 1, 1.08],
            main: { course: 3.14, power: 2.17, slope: -.012 },
            second: { course: 4.71, power: .26 },
        },
        illumination: {
            ambient: .22,
            key: { x: -6, y: 6.4, spreadX: 10.1, spreadY: 5.8, color: [.38, .39, .46] },
            fill: { x: .9, y: 2.7, spreadX: 9.5, spreadY: 5, color: [.28, .28, .23] },
        },
    }),
    steinwayVault: band('Steinway St · 1998 vault', 'https://www.nycsubway.org/perl/show?1057', '#322f47', 0, {
        bandSurface: 'satin', edge: '#1e1829', glaze: '#f3eeea', tubeHeight: 4.3,
        above: 11.55, aboveBand: { bond: 'running', gap: 1 },
        repeat: { streetGap: 5, posters: 'empty' },
        vault: { height: 7.27, span: 14, offset: .18, finish: 'whitewash' },
        base: {
            kind: 'platform', courses: 12, view: { distance: 32, paving: '#7b7265', light: 'diffuse' },
            stone: { granite: '#635d65' },
        },
        reflection: {
            target: 'platform', nearTubeSeparation: .2, tint: [1, 1.02, 1.16],
            main: { course: .49, power: 1.91, slope: -.021, span: { center: 2.1, radius: 9.15 } },
        },
        illumination: {
            ambient: .35,
            key: { x: 4.8, y: 4, spreadX: 10.6, spreadY: 14.2, color: [.69, .75, .84] },
            fill: { x: -8.7, y: 1.4, spreadX: 6.9, spreadY: 12.2, color: [.31, .32, .28] },
        },
    }),
    steinwayPatch: band('Steinway St · 1999 repair', 'https://www.nycsubway.org/perl/show?1058', '#43244c', 0, {
        bandSurface: 'satin', edge: '#21152f', glaze: '#f4ece3', tubeHeight: 4.05,
        sides: { left: 30, right: 2 }, above: 11.36, aboveBand: { bond: 'running', gap: 1 },
        repeat: { columns: 26, panel: 'steinway' },
        repairs: [
            { before: 23, fill: '#2d1935', edge: '#1e1326' },
            { before: 11, course: 'full', count: 11, color: '#6c4f72' },
            { before: 0, fill: '#392753', edge: '#190f21' },
        ],
        vault: { height: 7.25, span: 14, offset: -5.45, finish: 'whitewash' },
        illumination: {
            ambient: .085,
            key: { x: -3.1, y: -.8, spreadX: 12.1, spreadY: 17.6, color: [.94, 1.06, 1.24] },
            fill: { x: -21.6, y: 11.1, spreadX: 8.1, spreadY: 14.2, color: [.76, .57, .32] },
        },
    }),
    steinwayPlatform: band('Steinway St · 2009 platform', 'https://www.nycsubway.org/perl/show?107681', '#393552', 0, {
        bandSurface: 'satin', edge: '#252437', glaze: '#f0e9e6', tubeHeight: 4.3,
        above: 11.1, aboveBand: { bond: 'running', gap: 1 },
        repeat: { streetGap: 3, posters: 'steinway2009' },
        vault: { height: 6.48, span: 14, offset: -.9, finish: 'smoke' },
        base: {
            kind: 'platform', courses: 12, view: { distance: 30, paving: '#563e36', light: 'diffuse' },
            stone: { granite: '#897f83' },
        },
        reflection: {
            target: 'platform', diffuserHeight: 2.34, tint: [.81, .98, 1.39],
            main: { course: 2.4, power: 4.9, slope: -.004 },
            second: { course: 2.49, power: 3.7, span: { center: 4.3, radius: 5.6, separation: 6.2 } },
        },
        illumination: {
            ambient: .44,
            key: { x: 2.6, y: 6.4, spreadX: 26.3, spreadY: 9.1, color: [.46, .54, .78] },
            fill: { x: -17.1, y: 9.1, spreadX: 10.6, spreadY: 9.7, color: [.24, .25, .21] },
        },
    }),
    steinwayName: band('Steinway St · Name tablet', 'Steinway_Street_Station_Mosaic_Tile_004.jpg', '#413f4b', 0, {
        bandSurface: 'satin', edge: '#2b2a30', glaze: '#e4dbd3', tubeHeight: 4.05,
        reflection: {
            target: 'platform', nearTubeSeparation: .286, tint: [1, .96, 1.05],
            main: { course: 2.52, power: 3.31, slope: -.029 },
            second: { course: 4.58, power: .6 },
        },
        illumination: {
            ambient: .26,
            key: { x: 5.2, y: .5, spreadX: 15.1, spreadY: 3.9, color: [.48, .44, .42] },
            fill: { x: -5.4, y: 3.6, spreadX: 13.5, spreadY: 4, color: [.33, .36, .39] },
        },
    }),
    fortySixExit: band('46 St · 48 St exit', 'IND_Queens_Boulevard_46th_Street_Mosaic.jpg', '#322c4a', 0, {
        glaze: '#eae3db', edge: '#100f15', above: 5.14, tubeHeight: 4.79,
        aboveBand: { bond: 'running', gap: 1 },
        reflection: {
            target: 'platform', nearTubeSeparation: .303, tint: [.94, 1.02, 1.22],
            main: { course: 1.42, power: 2.58, heightScale: 1.03, slope: -.014 },
            second: { course: .59, power: 1.98, heightScale: .95, span: { center: .6, radius: 10.98 } },
        },
        illumination: {
            ambient: .54,
            key: { x: -1.6, y: -1.1, spreadX: 12, spreadY: 4, color: [.357, .327, .342] },
            fill: { x: 4, y: 5.5, spreadX: 20, spreadY: 3.1, color: [.45, .43, .412] },
        },
    }),
    fortySixPaired: band('46 St · Paired tubes', 'https://www.nycsubway.org/perl/show?130052', '#37313c', 0, {
        glaze: '#e6dcd1', edge: '#131214', tubeHeight: 4.25, sides: 3, below: 1,
        aboveBand: { bond: 'running', gap: 1 }, above: 5.82,
        reflection: {
            target: 'platform', nearTubeSeparation: .225, tint: [1.02, 1, .97],
            main: { course: 2.36, power: 2.39, slope: -.006 },
            second: { course: 3.67, power: .5, span: { center: -.5, radius: 7.6 } },
        },
        illumination: {
            ambient: .45,
            key: { x: -1.2, y: 2.22, spreadX: 10.36, spreadY: 4.76, color: [.306, .311, .35] },
            fill: { x: 1.16, y: 5.49, spreadX: 9.7, spreadY: 4.89, color: [.279, .295, .275] },
        },
    }),
    fortySixRight: band('46 St · 46 St exit', '46th_Street_Station_Mosaic_Tile.jpg', '#453b53', 0, {
        glaze: '#ebe1d2', edge: '#181519', tubeHeight: 4.5,
        aboveBand: { bond: 'running', gap: 1 },
        reflection: {
            target: 'platform', nearTubeSeparation: .265, tint: [1.01, .99, 1.04],
            main: { course: 1.38, power: 2.32, slope: -.024 },
            second: { course: 1.91, power: 1.56, span: { center: 3.7, radius: 5.5 } },
        },
        illumination: {
            ambient: .595,
            key: { x: -1.17, y: 1.56, spreadX: 14.05, spreadY: 4.97, color: [.34, .343, .338] },
            fill: { x: 1.42, y: 7.54, spreadX: 11.78, spreadY: 5.5, color: [.42, .421, .419] },
        },
    }),
    fortySixHigh: band('46 St · Upper reflection', '46th_Street_Station_Mosaic_Tile_003.jpg', '#4a4958', 0, {
        glaze: '#e5dfd6', edge: '#131218', tubeHeight: 4.2, sides: { left: 1, right: 4 }, below: 1,
        aboveBand: { bond: 'running', gap: 1 },
        reflection: {
            target: 'platform', nearTubeSeparation: .255, tint: [.96, 1, 1.05],
            main: { course: .31, power: 2.02, heightScale: 1.3, slope: -.006, span: { center: -4.22, radius: 7.41 } },
            second: { course: -.14, power: 2.4, heightScale: 1.32, span: { center: -.06, radius: 5.62, separation: 11.63 } },
        },
        illumination: {
            ambient: .52,
            key: { x: -1.16, y: 2.74, spreadX: 11.82, spreadY: 3.37, color: [.185, .216, .233] },
            fill: { x: 4.91, y: 9.43, spreadX: 10.2, spreadY: 6, color: [.267, .273, .26] },
        },
    }),
    fortySixName: band('46 St · Name tablet', '46th_Street_Station_Mosaic_Tile_001.jpg', '#433b4d', 0, {
        glaze: '#f1e6d2', edge: '#101116', tubeHeight: 6.48, sides: 3, above: 6.77, below: 1.72,
        aboveBand: { bond: 'running', gap: 1 },
        vault: { height: 6.67, span: 14, offset: 2.47, finish: 'cream', rib: 'flush' },
        reflection: {
            target: 'platform', nearTubeSeparation: .29, tint: [1, .97, 1.09],
            main: { course: 2.28, power: 2.38, slope: -.012, heightScale: .93 },
            second: { course: 1.95, power: .62, span: { center: -.75, radius: 8.76 } },
        },
        illumination: {
            ambient: .46,
            key: { x: -5.26, y: 2.86, spreadX: 9.85, spreadY: 5.33, color: [.39, .4, .333] },
            fill: { x: 7.65, y: 2.86, spreadX: 9.94, spreadY: 4.64, color: [.35, .352, .331] },
        },
    }),
    fortySixEarly: band('46 St · 2003', 'https://www.nycsubway.org/perl/show?27769', '#504964', 0, {
        glaze: '#e3deda', edge: '#211c1c', tubeHeight: 7.26, sides: 6, above: 7.18, below: 4,
        aboveBand: { bond: 'running', gap: 1 },
        vault: { height: 6.22, span: 13.85, offset: -.52, finish: 'whitewash', rib: 'flush' },
        reflection: {
            target: 'platform', tint: [1, 1.07, 1.36],
            spot: { center: -.68, course: 4.55, spreadX: 1.42, spreadY: 1.8, power: 2.64 },
        },
        illumination: {
            ambient: .25,
            key: { x: -.082, y: .49, spreadX: 7.4, spreadY: 6.7, color: [.49, .477, .46] },
            fill: { x: .9, y: 4.3, spreadX: 8.56, spreadY: 7.21, color: [.459, .464, .475] },
        },
    }),
    fortySixBench: band('46 St · Bench', '46th_St_IND_td_(2022-10-03)_07.jpg', '#393853', 0, {
        glaze: '#e8e4d7', edge: '#121214', tubeHeight: 4.35,
        sides: { left: 10, right: 16 }, step: { after: 10, direction: 'down', stagger: 3 },
        aboveBand: { bond: 'running', gap: 1 },
        vault: { height: 5.43, span: 14, offset: -2, finish: 'concrete', rib: 'flush' },
        repeat: { nameAfter: 10, spacing: 14, year: 2022 },
        base: {
            kind: 'platform', courses: 12, view: { distance: 29, paving: '#807259', light: 'diffuse' },
            bench: { offset: .79, finish: 'walnut', timber: 'divided' },
            stone: { sockets: { offset: -1.5, spacing: 14, face: 'covered' }, height: 3, step: { after: 13, direction: 'down' }, granite: '#b29e7e' },
        },
        reflection: {
            target: 'platform', nearTubeSeparation: .265, tint: [.99, 1.04, 1.14],
            main: { course: 2.89, power: 2.95, slope: .012 },
            second: { course: 4.66, power: .63, span: { center: 1, radius: 9.6 } },
        },
        illumination: {
            ambient: .59,
            key: { x: -1.24, y: 3.13, spreadX: 15.92, spreadY: 3.96, color: [.378, .395, .42] },
            fill: { x: 8.28, y: 8.44, spreadX: 13.77, spreadY: 6.57, color: [.404, .37, .355] },
        },
    }),
    fortySixOpen: band('46 St · Bench in 2007', '46th_Street_Station_by_David_Shankbone.jpg', '#3e3647', 0, {
        glaze: '#e5e2cc', edge: '#131318', tubeHeight: 4.9,
        sides: { left: 9, right: 17 }, step: { after: 10, direction: 'down', stagger: 3 },
        aboveBand: { bond: 'running', gap: 1 },
        vault: { height: 5.43, span: 14, offset: -2, finish: 'concrete', rib: 'flush' },
        repeat: { nameAfter: 10, spacing: 14, year: 2007 },
        base: {
            kind: 'platform', courses: 12, view: { distance: 27.9, paving: '#6a6459', light: 'diffuse' },
            bench: { offset: 1.36, finish: 'stripped', timber: 'open' },
            stone: { sockets: { offset: -1.5, spacing: 14, face: 'open' }, step: { after: 13, direction: 'down' }, granite: '#d7ccc3' },
        },
        reflection: {
            target: 'platform', nearTubeSeparation: .24, tint: [1.17, 1.04, .71],
            main: { course: .63, power: .45, slope: .006 },
            second: { course: 1.37, power: .43, span: { center: 21, radius: 11.1 } },
        },
        illumination: {
            ambient: .22,
            key: { x: -8.2, y: .9, spreadX: 13.1, spreadY: 8.7, color: [.52, .51, .47] },
            fill: { x: 13.21, y: 4.8, spreadX: 10.4, spreadY: 10.5, color: [.27, .235, .18] },
        },
    }),
    northern: band('Northern Blvd', 'Northern_Blvd_Station_Mosaic_Tile_002.jpg', '#77566a', 0),
    lostRowan: band('Rowan Street', 'https://forgotten-ny.com/wp-content/uploads/2012/01/rowan.jpg', '#6a4f74', 0),
    roosevelt: band('Roosevelt Av', 'Roosevelt-74th_Mosaic.jpg', '#19395d', 1, { rows: 3, gap: 2 }),
    elmhurst: band('Elmhurst Av', 'Elmhurst_Avenue_Station_Mosaic_Tile_003.jpg', '#3d7399', 1),
    elmhurstHospital: band('Elmhurst · City Hospital', 'Elmhurst_Avenue_-_City_Hospital_Mosaic-1.jpg', '#3d7399', 1),
    blue: band('Grand Av · Patched glass', 'Grand_Avenue_Newtown_Mosaic_Tile_001.jpg', '#49677e', 1, {
        surface: 'satin', edge: '#141018', bandSurface: 'satin', glaze: '#e4e2dc', tubeHeight: 4.16,
        reflection: {
            target: 'platform', tint: [.96, 1.03, 1.15], nearTubeSeparation: .216,
            main: { course: 2.59, heightScale: 1.27, power: 4.13, slope: -.033, span: { center: .08, separation: 9.5, radius: 3.6 } },
            second: { course: 2.06, heightScale: 1.23, power: 1.4, slope: -.037 },
        },
        illumination: {
            ambient: .29,
            key: { x: -6.74, y: .93, spreadX: 7.32, spreadY: 6.33, color: [.4, .44, .5] },
            fill: { x: 6.53, y: 5.24, spreadX: 8.34, spreadY: 5.17, color: [.42, .45, .46] },
        },
    }),
    grandBroadway: band('Grand Av · Broadway left', 'Grand_Avenue-Newtown_-_Manhattan_Bound_Platform.jpg', '#466787', 1, {
        glaze: '#ece7dc', surface: 'satin', bandSurface: 'satin', edge: '#110e15', tubeHeight: 4.72,
        repeat: { group: 'four', first: 21.5, columns: 29, spacing: 20, name: 'GRAND', posters: 'newtown' },
        base: {
            kind: 'platform', frame: 'caption', courses: 8, stone: { height: 2.5, granite: '#a7937b' },
            view: { distance: 30, eyeHeight: 10.36, paving: '#62554b' },
        },
        reflection: {
            target: 'platform', nearTubeSeparation: .28, tint: [1, 1, 1.05],
            main: { course: 2.61, power: 4.29, heightScale: 1.36, slope: .004, span: { center: -2.5, radius: 45.24 } },
            second: {
                course: 3.92, power: 2.81, heightScale: 2.24, span: { center: 8.28, radius: 1.88 },
                panelColor: [.058, .14, 1.17],
            },
        },
        illumination: {
            ambient: .38,
            key: { x: -5.12, y: 1.71, spreadX: 13.54, spreadY: 6.46, color: [.39, .4, .375] },
            fill: { x: 9.11, y: 5.91, spreadX: 15.72, spreadY: 5.13, color: [.29, .344, .304] },
        },
    }),
    grandBench: band('Grand Av · Broadway bench', 'IND_Queens_Boulevard_Grand_Avenue-Newton_Northbound_Platform.jpg', '#515970', 1, {
        glaze: '#d5c7b0', surface: 'satin', bandSurface: 'satin', edge: '#18121a', above: 6.75, tubeHeight: 5.84,
        base: {
            kind: 'platform', frame: 'caption', courses: 9, stone: { height: 2.47, granite: '#8b7b70' },
            view: { distance: 27, eyeHeight: 10.33, paving: '#826c5e', light: 'diffuse' },
            bench: { offset: 3.11, finish: 'chestnut', timber: 'fullBack' },
        },
        reflection: {
            target: 'platform', nearTubeSeparation: .18, tint: [1, .96, 1.21],
            main: { course: 1.62, power: 7.87, heightScale: .95, slope: -.118, span: { center: -.18, radius: 12.91 } },
            second: { course: 10.51, power: .67, heightScale: 1.15, slope: -.031, span: { center: 2.11, radius: 13.35 } },
        },
        illumination: {
            ambient: .15,
            key: { x: -6.7, y: -1.15, spreadX: 11.72, spreadY: 3.74, color: [.34, .287, .228] },
            fill: { x: 9.16, y: .22, spreadX: 9.78, spreadY: 3.91, color: [.371, .307, .284] },
            bounce: { x: 4.89, y: 13.84, spreadX: 10.72, spreadY: 3.19, color: [.62, .571, .64] },
        },
    }),
    grandStep: band('Grand Av · Stepped band', 'Grand_Av_Newtown_td_(2019-11-02)_01.jpg', '#40587b', 1, {
        step: { after: 1, direction: 'up', stagger: 3 }, above: 7.3, sides: 7, below: 6,
        surface: 'satin', bandSurface: 'satin', edge: '#11121d', glaze: '#f4e8d3', tubeHeight: 6.25,
        illumination: {
            ambient: .165, shade: { y: -.68, radius: .99, transmission: [.254, .185, .115] },
            key: { x: -3.9, y: .52, spreadX: 12.68, spreadY: 4.82, color: [.62, .6, .56] },
            fill: { x: 14, y: .52, spreadX: 5.49, spreadY: 5.74, color: [.365, .41, .497] },
            bounce: { x: -.52, y: 8.25, spreadX: 19, spreadY: 4.38, color: [.8, .831, .868] },
        },
    }),
    grandPearl: band('Grand Av · 54 Av right', 'Grand_Avenue_Newtown_Mosaic_Tile_002.jpg', '#596f87', 1, {
        surface: 'satin', edge: '#1c1921', bandSurface: 'satin', glaze: '#ede6de', tubeHeight: 4.4,
        reflection: {
            target: 'platform', tint: [1, .96, .95], nearTubeSeparation: .315,
            main: { course: 1.23, heightScale: .96, power: 1.81, slope: -.004 },
            second: { course: .44, heightScale: .83, power: 2.67, slope: .009, span: { center: .2, separation: 24.14, radius: 2.7 } },
        },
        illumination: {
            ambient: .51,
            key: { x: -6.53, y: 1.44, spreadX: 9.62, spreadY: 6.82, color: [.32, .32, .34] },
            fill: { x: 7.53, y: 4.34, spreadX: 9.34, spreadY: 6.27, color: [.32, .31, .31] },
        },
    }),
    grand54: band('Grand Av · 54 Av left', 'IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg', '#487898', 1, {
        glaze: '#e5dfd0', surface: 'satin', bandSurface: 'satin', edge: '#121017', tubeHeight: 4.15,
        reflection: {
            target: 'platform', nearTubeSeparation: .275, tint: [.98, 1, 1.16],
            main: { course: 1.07, heightScale: .94, power: 3.24, slope: .004, span: { center: 0, radius: 8.44 } },
            second: { course: .83, heightScale: .74, power: 1.03, span: { center: .27, separation: 11.12, radius: 3.2 } },
        },
        illumination: {
            ambient: .39,
            key: { x: -4.73, y: 1.45, spreadX: 7, spreadY: 3.71, color: [.56, .5, .59] },
            fill: { x: 5.9, y: 3.74, spreadX: 7.82, spreadY: 5.16, color: [.49, .49, .6] },
            bounce: { x: -7.63, y: 8, spreadX: 8.56, spreadY: 3.75, color: [.35, .3, .29] },
        },
    }),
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
