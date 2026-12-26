const commons = 'https://commons.wikimedia.org/wiki/File:';

export const platformWalls = {
    bridge181: { title: '181 St · Broadway', photo: commons + '181st_Street_Mosaic_Tile.jpg' },
    ferry: { title: 'South Ferry · Loop', photo: commons + 'South_Ferry_ship_relief_2_vc.jpg', badge: 'SF' },
    sheridan: { title: 'Christopher St', photo: commons + 'Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg' },
    hunter: { title: '68 St · Hunter', photo: commons + '68th_Street_Hunter_College_Mosaic_Tile.jpg' },
    college137: { title: '137 St · City College', photo: commons + '137th_Street_City_College_Mosaic_Tile.jpg' },
    eastern: { title: 'Eastern Pkwy', photo: commons + 'Eastern_Parkway_Brooklyn_Museum_Mosaic_Tile.jpg' },
    bushwick: { title: 'Bushwick Av', photo: commons + 'Bushwick_Avenue_Aberdeen_Street_Station_Mosaic_Tile.jpg', badge: 'B' },
    dekalb: { title: 'DeKalb Av · L', photo: commons + 'DeKalb_Avenue_Mosaic_Tile.jpg' },
    vernon: { title: 'Vernon–Jackson', photo: commons + 'Vernon_Jackson_Mosaic_Tile.jpg' },
    chelsea: { title: '23 St · Eighth Av', photo: commons + '23rd_St_IND_Eighth_Av_td_(2018-11-23)_05.jpg' },
    eighth50: { title: '50 St · Eighth Av', photo: commons + '50th_St_IND_8th_Av_04.jpg', badge: '50' },
};
export type PlatformWall = keyof typeof platformWalls;
