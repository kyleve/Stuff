const commons = 'https://commons.wikimedia.org/wiki/File:';
const subway = 'https://www.nycsubway.org/perl/show?';

export const midtownWalls = {
    midtownTile: { title: 'Eighth Av · White squares', photo: commons + '50th_Street_Station_Mosaic_Tile.jpg', glaze: '#e8e2d5' },
    fiftyJunction: { title: '50 St · Electrical cabinets', photo: subway + '87964', glaze: '#d9d6ce' },
    fiftyPatch: { title: '50 St · Tile patch', photo: commons + '50th_Street_IND_8th_Avenue_Line_0631.JPG', glaze: '#d4d0c4' },
    fiftyTrack: { title: '50 St · Track wall', photo: subway + '119054', glaze: '#d8d3c7' },
    chelsea: {
        title: '23 St · Eighth Av', photo: commons + 'IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg',
        glaze: '#f7f7f8', surface: 'satin',
        reflection: {
            target: 'platform', tint: [.99, 1, 1.08], nearTubeSeparation: .184,
            main: { course: .78, power: 2.07, slope: -.005, heightScale: 1.22 },
            second: { course: 3.71, power: .42, slope: .012, span: { center: -.64, radius: 8.72 } },
        },
        illumination: {
            ambient: .32,
            key: { x: -4.51, y: -1.43, spreadX: 6.68, spreadY: 4.19, color: [.4, .43, .51] },
            fill: { x: 6.18, y: 1.49, spreadX: 6.36, spreadY: 6.37, color: [.5, .49, .45] },
            bounce: { x: -2.82, y: 3.94, spreadX: 10.16, spreadY: 3.91, color: [.15, .15, .17] },
        },
    },
    chelseaGate: {
        title: '23 St · Iron gate', photo: commons + '23rd_St_IND_Eighth_Av_td_(2018-11-23)_05.jpg',
        glaze: '#f3ecdb', surface: 'satin', badge: '23', base: { kind: 'platform', frame: 'caption' },
        reflection: {
            target: 'platform', tint: [.98, .97, 1.07], nearTubeSeparation: .207,
            main: { course: 1.83, power: 1.49, slope: -.014, heightScale: .82 },
            second: { course: 1.37, power: 1.1, slope: -.016 },
        },
        illumination: {
            ambient: .25,
            key: { x: 8.32, y: -.38, spreadX: 6.41, spreadY: 7.53, color: [.12, .12, .19] },
            fill: { x: -19.7, y: 1.67, spreadX: 7.12, spreadY: 8.14, color: [.33, .33, .3] },
            bounce: { x: -3.65, y: 3.52, spreadX: 9.06, spreadY: 9.55, color: [.13, .13, .12] },
        },
    },
    mini23: { title: '23 St · Miniature', photo: commons + '23rd_St_IND_Eighth_Av_td_(2019-11-15)_06.jpg', glaze: '#e4dfd6' },
    mezzanine14: { title: '14 St · Mezzanine', photo: commons + '14th_St–8th_Av_td_(2019-01-03)_23_-_Mezzanine_Mosaic.jpg', glaze: '#e6e0d7' },
    mini14: { title: '14 St · Miniature', photo: commons + '14th_St–8th_Av_td_(2018-08-16)_05_-_Mezzanine.jpg', glaze: '#e3dbd0' },
    fourteenBand: { title: '14 St · Track wall', photo: subway + '638', glaze: '#d8d6cd' },
} as const;

export type MidtownWall = keyof typeof midtownWalls;

export function isMidtownWall(id: string): id is MidtownWall {
    return Object.hasOwn(midtownWalls, id);
}
