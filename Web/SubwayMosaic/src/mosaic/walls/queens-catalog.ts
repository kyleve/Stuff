import { band } from './band.ts';

export const queensWalls = {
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
    fortySixPaired: band('46 St · Paired tubes', 'https://www.nycsubway.org/perl/show?130052', '#37313c', 0, {
        glaze: '#e6dcd1', edge: '#131214', tubeHeight: 4.25, sides: 3, below: 1,
        reflection: {
            target: 'platform', nearTubeSeparation: .225, tint: [1.02, 1, .97],
            main: { course: 2.36, power: 2.87, slope: -.006 },
            second: { course: 3.67, power: .5, span: { center: -.5, radius: 7.6 } },
        },
        illumination: {
            ambient: .45,
            key: { x: -1.2, y: 2.22, spreadX: 10.36, spreadY: 4.76, color: [.271, .274, .321] },
            fill: { x: 1.16, y: 5.49, spreadX: 9.7, spreadY: 4.89, color: [.279, .295, .275] },
        },
    }),
    fortySixRight: band('46 St · 46 St exit', '46th_Street_Station_Mosaic_Tile.jpg', '#453b53', 0, {
        glaze: '#ebe1d2', edge: '#181519', tubeHeight: 4.5,
        reflection: {
            target: 'platform', nearTubeSeparation: .265, tint: [1.01, .99, 1.04],
            main: { course: 1.37, power: 2.78, slope: -.024 },
            second: { course: 1.91, power: 1.86, span: { center: 3.7, radius: 5.5 } },
        },
        illumination: {
            ambient: .595,
            key: { x: -1.17, y: 1.56, spreadX: 14.05, spreadY: 4.97, color: [.34, .343, .338] },
            fill: { x: 1.42, y: 7.54, spreadX: 11.78, spreadY: 5.5, color: [.42, .421, .419] },
        },
    }),
    fortySixHigh: band('46 St · Upper reflection', '46th_Street_Station_Mosaic_Tile_003.jpg', '#4a4958', 0, {
        glaze: '#e5dfd6', edge: '#131218', tubeHeight: 4.2, sides: { left: 1, right: 4 }, below: 1,
        reflection: {
            target: 'platform', nearTubeSeparation: .255, tint: [.96, 1, 1.05],
            main: { course: .41, power: 3.48, slope: -.006, span: { center: -3.58, radius: 6.22 } },
            second: { course: -.04, power: 1.97, span: { center: -.96, radius: 5.1, separation: 12.3 } },
        },
        illumination: {
            ambient: .52,
            key: { x: -1.16, y: 2.74, spreadX: 11.82, spreadY: 3.37, color: [.185, .216, .233] },
            fill: { x: 4.91, y: 9.43, spreadX: 10.2, spreadY: 6, color: [.267, .273, .26] },
        },
    }),
    fortySixEarly: band('46 St · 2003', 'https://www.nycsubway.org/perl/show?27769', '#504964', 0, {
        glaze: '#e3deda', edge: '#211c1c', tubeHeight: 4.1, sides: 6, below: 2,
        reflection: {
            target: 'platform', nearTubeSeparation: .27, tint: [1.08, 1.11, 1.28],
            main: { course: 4.53, power: 3.74, span: { center: -.77, radius: 1.58 } },
            second: { course: 3.11, power: .92, span: { center: -.77, radius: 3.45 } },
        },
        illumination: {
            ambient: .25,
            key: { x: -.082, y: .49, spreadX: 7.4, spreadY: 6.7, color: [.49, .477, .46] },
            fill: { x: .9, y: 4.3, spreadX: 8.56, spreadY: 7.21, color: [.459, .464, .475] },
        },
    }),
    fortySixBench: band('46 St · Bench', '46th_St_IND_td_(2022-10-03)_07.jpg', '#393853', 0, {
        glaze: '#e8e4d7', edge: '#121214', tubeHeight: 4.35,
        sides: { left: 10, right: 14 }, step: { after: 10, direction: 'down', stagger: 1 },
        reflection: {
            target: 'platform', nearTubeSeparation: .265, tint: [.99, 1.04, 1.14],
            main: { course: 2.89, power: 3.64, slope: .012 },
            second: { course: 4.66, power: .63, span: { center: 1, radius: 9.6 } },
        },
        illumination: {
            ambient: .59,
            key: { x: -1.24, y: 3.13, spreadX: 15.92, spreadY: 3.96, color: [.378, .395, .42] },
            fill: { x: 8.28, y: 8.44, spreadX: 13.77, spreadY: 6.57, color: [.404, .37, .355] },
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
