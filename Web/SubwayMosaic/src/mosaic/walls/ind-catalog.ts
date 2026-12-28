const commons = 'https://commons.wikimedia.org/wiki/File:';
const black = '#17171a';

// Count the solid courses separately from the two half-height edges.
// Photographs show the glaze as installed, including later replacements.
// https://www.nycsubway.org/wiki/IND_Station_Tile_Colors
function band(title: string, file: string, fill: string, palette: number, options: {
    rows?: number; gap?: number; edge?: string;
} = {}) {
    const { rows = 2, gap = 1, edge = black } = options;
    return { title, photo: file.startsWith('https:') ? file : commons + file, fill, palette, rows, gap, edge };
}

export const indWalls = {
    museum: band('81 St · Museum', '81_Street_wall_vc.jpg', '#221f4b', 0, { rows: 1, gap: 3 }),
    penn: band('34 St · Penn', '34_Street_IND_wall_vc.jpg', '#78282c', 3, { gap: 0 }),
    green: band('Carroll St', 'IND_Carroll_Street_Mosaic.jpg', '#20532c', 2, { edge: '#0f341d' }),
    claret: band('182–183 Sts', 'IND_Concourse_182nd-183rd_Streets_Mosaic_Name_Tablet.jpg', '#822533', 3),
    maize: band('Nostrand Av', 'IND_Fulton_Nostrand_Avenue_Mosaic_Name_Tablet.jpg', '#d99220', 4, { edge: '#743a23', rows: 3 }),

    // Queens Boulevard
    seventh: band('7 Av · 53 St', 'Seventh_Avenue_Mosaics-2.JPG', '#292642', 0, { rows: 3 }),
    lostEly: band('23 St · Ely Avenue', 'Court_Square_NYC_Subway_Complex_-_014.jpg', '#98492b', 3, { edge: '#361e1a' }),
    queensPlaza: band('Queens Plaza', 'Queens_Plaza_Station_004.jpg', '#161327', 0, { rows: 3, gap: 2 }),
    purple: band('46 St · Steinway St', 'IND_Queens_Boulevard_46th_Street_Northbound_Platform.jpg', '#443d66', 0),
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
