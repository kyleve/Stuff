const commons = 'https://commons.wikimedia.org/wiki/File:';
const subway = 'https://www.nycsubway.org/perl/show?';

export const midtownWalls = {
    midtownTile: { title: 'Eighth Av · White squares', photo: commons + '50th_Street_Station_Mosaic_Tile.jpg', glaze: '#e8e2d5' },
    fiftyJunction: { title: '50 St · Electrical cabinets', photo: subway + '87964', glaze: '#d9d6ce' },
    fiftyPatch: { title: '50 St · Tile patch', photo: commons + '50th_Street_IND_8th_Avenue_Line_0631.JPG', glaze: '#d4d0c4' },
    fiftyTrack: { title: '50 St · Track wall', photo: subway + '119054', glaze: '#d8d3c7' },
    mini23: { title: '23 St · Miniature', photo: commons + '23rd_St_IND_Eighth_Av_td_(2019-11-15)_06.jpg', glaze: '#e4dfd6' },
    mezzanine14: { title: '14 St · Mezzanine', photo: commons + '14th_St–8th_Av_td_(2019-01-03)_23_-_Mezzanine_Mosaic.jpg', glaze: '#e6e0d7' },
    mini14: { title: '14 St · Miniature', photo: commons + '14th_St–8th_Av_td_(2018-08-16)_05_-_Mezzanine.jpg', glaze: '#e3dbd0' },
    fourteenBand: { title: '14 St · Track wall', photo: subway + '638', glaze: '#d8d6cd' },
};

export type MidtownWall = keyof typeof midtownWalls;

export function isMidtownWall(id: string): id is MidtownWall {
    return Object.hasOwn(midtownWalls, id);
}
