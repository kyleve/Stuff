const commons = 'https://commons.wikimedia.org/wiki/File:';
// Leo Shirky's platform views show the steel bays and the panels on
// either side of each initial. See the Canarsie Line walk in the guide.
const platform = 'https://secretsofthesubway.com/wp-content/uploads/2020/08/';

// The larger shards within the frieze have their own glazes. They stay
// on the wall when the editor changes the palette of the name tablet.
function wall(title: string, badge: string, file: string, border: string[], glass: string[], stripe: string) {
    return { title, badge, photo: file.startsWith('https:') ? file : commons + file, border, glass, stripe };
}

export function glass(field: string, accent: string, outer: string, rim: string, trim: string) {
    return { field, accent, outer, rim, trim, letter: '#f5ebd5' };
}

// Track walls have no separate plaque field. The character shown on the
// face of the frieze is the editable name, including on a transparent export.
export const trackWalls = {
    eighthL: { title: '8 Av · L', photo: commons + '8_Avenue_end_vc.jpg', edge: '#173c35', side: '#5b2029',
        colors: glass('#233334', '#4b684f', '#896343', '#c5a66e', '#c49558') },
    sixthL: { title: '6 Av · L', photo: commons + '14th_St–6th_Av_td_(2022-01-31)_04_-_BMT.jpg',
        edge: '#928261', side: '#453d34',
        colors: glass('#314260', '#4b736c', '#65533b', '#c39948', '#a48c61') },
    unionL: { title: 'Union Square · L', photo: platform + '00100lrportrait_00100_burst20200811155421859_cover-01.jpeg?w=576',
        edge: '#8c957d', side: '#768078',
        colors: glass('#302935', '#69847a', '#67513d', '#c3a041', '#c7ac6a') },
    bedfordL: { title: 'Bedford Av · L', photo: platform + '00000img_00000_burst20200811160218740_cover-01.jpeg?w=576',
        edge: '#bd9566', side: '#453931',
        colors: glass('#763a29', '#9a714b', '#605038', '#899263', '#a88055') },
    myrtleL: { title: 'Myrtle–Wyckoff · L', photo: platform + '00100lrportrait_00100_burst20200811164143795_cover-01-1.jpeg?w=576',
        edge: '#542f22', side: '#122238',
        colors: glass('#562e28', '#b59456', '#542e22', '#bda36d', '#bb8d56') },
};
export type TrackWall = keyof typeof trackWalls;

export function isTrackWall(id: string): id is TrackWall {
    return Object.hasOwn(trackWalls, id);
}

export const canarsieWalls = {
    third: wall('3 Av · L', '3', 'Third_Avenue_Mosaic_Tile.jpg',
        ['#564136', '#725444', '#caaa77', '#342722'], ['#976a49', '#544331', '#76928e', '#a59175', '#91a3a5'], '#302720'),
    first: wall('1 Av · L', '1', '1st_Avenue_BMT_IMG_9162.JPG',
        ['#293b59', '#43526c', '#c49b3f', '#748054'], ['#657487', '#83948d', '#a49475', '#ddd6ba', '#b5afa0'], '#233448'),
    lorimer: wall('Lorimer St · L', 'L', 'Lorimer_Street_BMT_IMG_9159.JPG',
        ['#613226', '#495d5d', '#d0a854', '#8f593b'], ['#c49b6a', '#756453', '#b6a791', '#e7d6b1', '#897961'], '#b77c32'),
    graham: wall('Graham Av', 'G', 'Graham_Avenue_Mosaic_Tile.jpg',
        ['#24355a', '#484752', '#c6a055', '#826950'], ['#59667f', '#283857', '#b9a87a', '#8895a4', '#354666'], '#867349'),
    grand: wall('Grand St · L', 'G', 'Grand_Street;_BMT_Canarsie_Line;_G_Mosaics_and_MTA_Help_Point.jpg',
        ['#103c44', '#24556a', '#ca8244', '#64422e'], ['#a55e35', '#8d7458', '#548276', '#62634e', '#ce8256'], '#325550'),
    montrose: {
        title: 'Montrose Av', badge: 'M', photo: commons + 'Montrose_Av_mosaic_vc.jpg',
        base: { kind: 'platform', frame: 'caption' }, glaze: '#f3eee0', surface: 'satin',
        // The reflected tubes cross at the top of the glass. The
        // ceiling casts a shadow over the little blue M above them.
        reflection: {
            target: 'platform', tint: [.98, 1, 1.05], nearTubeSeparation: .195,
            main: { course: .87, heightScale: 1.37, power: 1.53, slope: -.018, span: { center: -.8, radius: 6.62 } },
            second: { course: -.24, heightScale: 1.35, power: 1.58, slope: .017, span: { center: -4, radius: 5.86 } },
        },
        illumination: {
            ambient: .31,
            key: { x: -7.12, y: .41, spreadX: 7.19, spreadY: 2.3, color: [.48, .54, .64] },
            fill: { x: 6.55, y: 1.26, spreadX: 7.86, spreadY: 3.55, color: [.44, .47, .51] },
            bounce: { x: -4.55, y: 6.61, spreadX: 13, spreadY: 4.4, color: [.6, .6, .55] },
        },
    } as const,
    morgan: wall('Morgan Av', 'M', 'Morgan_Avenue_BMT_003.JPG',
        ['#b99050', '#814626', '#d9c796', '#754429'], ['#c8bda6', '#b89462', '#8a7157', '#ede2c9', '#d1b782'], '#8c693e'),
    jefferson: wall('Jefferson St', 'J', 'NYC,_Jefferson_St.jpg',
        ['#232839', '#5e3532', '#ddab53', '#39596a'], ['#c79662', '#e0bc7c', '#748884', '#708ba3', '#d8d8ba'], '#203442'),
    dekalb: wall('DeKalb Av · L', 'D', 'DeKalb_Avenue_L_DeKalb_Mosaic.JPG',
        ['#253659', '#374e5a', '#b29055', '#396054'], ['#d4c4a5', '#c3a574', '#ac9275', '#f4e5c7', '#eac456'], '#243749'),
    halsey: wall('Halsey St · L', 'H', 'Halsey_St_vc.jpg',
        ['#1c3931', '#293f54', '#ccae57', '#63735e'], ['#769993', '#647d94', '#c0ac7a', '#d8d9be', '#ddd6ba'], '#274334'),
    wilson: wall('Wilson Av', 'W', platform + 'mvimg_20200811_165819-01-1.jpeg?w=1024',
        ['#206455', '#884929', '#da9c46', '#253251'], ['#2a4e58', '#95532d', '#664036', '#c68054', '#50928d'], '#205246'),
    bushwick: wall('Bushwick Av', 'B', 'Bushwick_Aberdeen_tile_jeh.JPG',
        ['#62362a', '#9d6a44', '#cca24e', '#282326'], ['#38231e', '#b59963', '#987556', '#d1b989', '#737455'], '#46362d'),
};
export type CanarsieWall = keyof typeof canarsieWalls;

export function isCanarsieWall(id: string): id is CanarsieWall {
    return Object.hasOwn(canarsieWalls, id);
}
