import { vintageExamples } from './vintage-stations.ts';
import { lostExamples } from './lost-stations.ts';
import { openingExamples } from './opening.ts';
import { broadway, princeStreet, type Design } from './design.ts';

export interface Station {
    name: string;
    source?: string;
    design: Design;
}

// Each photograph anchors the spelling, colors and arrow direction to one
// platform. The opposite platform may point to a different exit.
const commons = 'https://commons.wikimedia.org/wiki/File:';

export const stations: Station[] = [
    {
        name: '81 St – Museum of Natural History',
        source: commons + '81_Street_wall_vc.jpg',
        design: {
            background: 'museum',
            style: 'ind', palette: 0, wear: 0.4,
            text: '81ST ST.·MUSEUM OF', line2: 'NATURAL HISTORY.', layout: 'equal',
            directions: [{ text: 'MUSEUM', arrow: 'left' }],
            motif: 'monarch',
            colors: { field: '#221f4b', outer: '#101314', letter: '#f6ebd3' },
        },
    },
    {
        name: 'Prince St',
        source: commons + 'Prince_Street_BMT_002.JPG',
        design: princeStreet,
    },
    {
        name: '72 St · Historic panel',
        source: commons + '72nd_Street_IRT_Broadway_001.JPG',
        design: { ...broadway, tablet: 'panel' },
    },
    {
        name: '72 St · Lettering adaptation',
        source: commons + '72nd_Street_IRT_9263.JPG',
        design: { ...broadway, tablet: 'broadway' },
    },
    {
        name: 'Columbus Circle',
        source: commons + 'Columbus_Circle_Mosaic_Tile.jpg',
        design: {
            background: 'columbus',
            style: 'irt', palette: 0, wear: 0.3, text: 'COLUMBUS CIRCLE',
            colors: { field: '#163621', outer: '#767766', rim: '#ebdbc1', trim: '#4c5d4c', accent: '#bd9067' },
        },
    },
    {
        name: 'Columbus Circle · Faience',
        source: 'https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg',
        design: {
            style: 'irt', background: 'caravels', tablet: 'caravel',
            text: 'COLUMBUS', line2: 'CIRCLE', layout: 'equal', wear: 0.3, gloss: 0.74, palette: 0,
            colors: {
                outer: '#203724', field: '#163827', trim: '#455f3b', rim: '#829568',
                accent: '#5f7a4f', letter: '#f0ebda',
            },
        },
    },
    {
        name: '23 St',
        source: commons + 'IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg',
        design: {
            background: 'chelsea',
            style: 'ind', palette: 4, wear: 0.2, text: '23RD ST.',
            directions: [{ text: '25', arrow: 'right' }],
        },
    },
    {
        name: 'Columbia University',
        source: commons + '116th_Street_Columbia_University_Mosaic_Tile.jpg',
        design: {
            background: 'columbia',
            style: 'irt', palette: 1, wear: 0.45,
            text: 'COLUMBIA', line2: 'UNIVERSITY', layout: 'equal',
            directions: [{ text: '116TH ST', arrow: 'left' }],
            colors: { field: '#141329', outer: '#315782', rim: '#5e624b', trim: '#374c4b', accent: '#b18b5a' },
        },
    },
    {
        name: 'Canal St',
        source: commons + 'Canal_Street_Mosaic_Tile.jpg',
        design: {
            background: 'canal',
            style: 'dual', palette: 3, wear: 0.35, text: 'CANAL ST.',
            colors: { field: '#dcca82', outer: '#9b5741', rim: '#7a3729', trim: '#6a9280', accent: '#bf8a59' },
        },
    },
    {
        name: 'Grand Av – Newtown',
        source: commons + 'IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg',
        design: {
            background: 'blue',
            style: 'ind', palette: 1, wear: 0.25,
            text: 'GRAND AVE.', line2: 'NEWTOWN', layout: 'subtitle',
            directions: [{ text: '54TH AVE', arrow: 'left' }],
            colors: { outer: '#427fb0' },
        },
    },
    {
        name: 'Wall St',
        source: commons + 'Wall_Street_Mosaic_Tile.jpg',
        design: {
            background: 'stockade',
            style: 'irt', palette: 0, wear: 0.25, text: 'WALL ST',
            colors: { field: '#19152f', outer: '#9ea685', rim: '#8a9677', trim: '#354843', accent: '#d8ad63' },
        },
    },
    {
        name: 'Montrose Av',
        source: commons + 'Montrose_Avenue_Mosaic_Tile_005.jpg',
        design: {
            background: 'montrose',
            style: 'dual', palette: 4, wear: 0.55, text: 'MONTROSE AVE',
            colors: { field: '#3a3355', outer: '#9f8860', rim: '#413f73', trim: '#d6a448', accent: '#383462' },
        },
    },
    {
        name: '46 St',
        source: commons + 'IND_Queens_Boulevard_46th_Street_Mosaic.jpg',
        design: {
            background: 'purple',
            style: 'ind', palette: 0, wear: 0.3, text: '46TH ST.',
            directions: [{ text: '48TH ST', arrow: 'left' }],
            colors: { outer: '#49436c' },
        },
    },
    {
        name: 'Christopher St – Sheridan Sq',
        source: commons + 'Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg',
        design: {
            background: 'sheridan',
            style: 'dual', palette: 1, wear: 0.55,
            text: 'CHRISTOPHER ST.', line2: 'SHERIDAN SQ.', layout: 'equal',
            colors: { field: '#1c3126', outer: '#223441', rim: '#42504e', trim: '#636f66', accent: '#d0ba79' },
        },
    },
    {
        name: 'Spring St',
        source: commons + 'Spring_Street_Station_Mosaic_Tile_007.jpg',
        design: {
            background: 'spring1904',
            style: 'irt', palette: 1, wear: 0.5, text: 'SPRING ST',
            colors: { field: '#181829', outer: '#90999c', rim: '#738985', trim: '#455d6c', accent: '#c58a4e' },
        },
    },
    {
        name: 'Astor Place',
        source: commons + 'NYCS_IRT_LexAve_AstorPl_WallTiles01.jpg',
        design: {
            background: 'astor',
            style: 'irt', palette: 1, wear: 0.45, text: 'ASTOR PL.', tablet: 'astor',
            colors: {
                field: '#191d2a', letter: '#bf995d', outer: '#365438',
                rim: '#987948', trim: '#203323', accent: '#834636',
            },
        },
    },
    {
        name: 'Bleecker St',
        source: commons + 'Bleecker_Street_IRT_001.JPG',
        design: {
            background: 'bleecker',
            style: 'irt', palette: 1, wear: 0.35,
            text: 'BLEECKER', line2: 'STREET', layout: 'equal', tablet: 'bleecker', gloss: 0.8, grout: '#433d38',
            colors: {
                field: '#163e80', outer: '#101626', trim: '#122b50', rim: '#254b82',
                accent: '#467397', letter: '#ffedc8',
            },
        },
    },
    {
        name: '14 St – Union Square',
        source: commons + 'NYC_subway_Union_Square_49.JPG',
        design: {
            background: 'union1904',
            style: 'irt', palette: 0, wear: 0.2, text: 'UNION SQUARE', tablet: 'union',
            colors: { field: '#30472f', letter: '#fcf3df', outer: '#ede8da', trim: '#bbb2a3', rim: '#dcd7c9', accent: '#f4f0e5' },
        },
    },
    {
        name: 'Old City Hall',
        source: commons + 'City_Hall_Station_(32092)b.jpg',
        design: {
            background: 'city',
            style: 'irt', palette: 1, wear: 0.5, text: 'CITY HALL', tablet: 'city',
            colors: {
                field: '#f2ead7', letter: '#0c2554', outer: '#d68d27',
                trim: '#445b47', rim: '#678471', accent: '#a3ac89',
            },
        },
    },
    {
        name: 'Times Sq – 42 St',
        source: commons + 'Times_Square_Mosaic_Tile.jpg',
        design: {
            background: 'times1904',
            style: 'irt', palette: 1, wear: 0.4, text: 'TIMES SQUARE',
            colors: { field: '#21223c', outer: '#90785a', rim: '#63584b', trim: '#53625d', accent: '#ad976a' },
        },
    },
    {
        name: '96 St – Broadway',
        source: commons + 'IRT_Broadway-Seventh_96th_Street_Mosaic_Name_Tablet.jpg',
        design: {
            background: 'irt96', ordinals: true,
            style: 'irt', palette: 2, wear: 0.3, text: '96TH ST',
            colors: { field: '#531c19', outer: '#e2cdb6', rim: '#caa383', trim: '#9e513d', accent: '#657349' },
        },
    },
    {
        name: '181 St – George Washington Bridge',
        source: commons + '181st_Street_Mosaic_Tile.jpg',
        design: {
            background: 'bridge181', ordinals: true,
            style: 'irt', palette: 1, wear: 0.3,
            text: '181ST STREET.', line2: 'GEORGE WASHINGTON BRIDGE', layout: 'subtitle',
            colors: { field: '#191748', outer: '#d5a19b', rim: '#e3cfb6', trim: '#796759', accent: '#7e8a80' },
        },
    },
    {
        name: 'South Ferry (loop)',
        source: commons + 'South_Ferry_loop_mosaics.jpg',
        design: {
            background: 'ferry',
            style: 'irt', palette: 2, wear: 0.5, text: 'SOUTH FERRY',
            colors: { field: '#4c2021', outer: '#bb8652', rim: '#dbb768', trim: '#303c27', accent: '#a17d3b' },
        },
    },
    {
        name: '68 St – Hunter College',
        source: commons + '68th_Street_Hunter_College_Mosaic_Tile.jpg',
        design: {
            background: 'hunter',
            style: 'dual', palette: 0, wear: 0.25,
            text: '68TH STREET', line2: 'HUNTER COLLEGE', layout: 'equal',
            colors: { field: '#252d68', outer: '#708044', rim: '#baaf69', trim: '#305650', accent: '#bcab76' },
        },
    },
    {
        name: '137 St – City College',
        source: commons + '137th_Street_City_College_Mosaic_Tile.jpg',
        design: {
            background: 'college137',
            style: 'dual', palette: 3, wear: 0.45,
            text: '137TH STREET', line2: 'CITY COLLEGE', layout: 'equal',
            colors: {
                field: '#c48f80', letter: '#181b24', outer: '#66494c',
                rim: '#28222f', trim: '#b88477', accent: '#392938',
            },
        },
    },
    {
        name: 'Eastern Pkwy – Brooklyn Museum',
        source: commons + 'Eastern_Parkway_Brooklyn_Museum_Mosaic_Tile.jpg',
        design: {
            background: 'eastern',
            style: 'dual', palette: 0, wear: 0.35,
            text: 'EASTERN PARKWAY', line2: 'BROOKLYN MUSEUM', layout: 'equal',
            colors: { field: '#38456a', outer: '#443831', rim: '#bca668', trim: '#586450', accent: '#c3b980' },
        },
    },
    {
        name: 'Bushwick Av – Aberdeen St',
        source: commons + 'Bushwick_Avenue_Aberdeen_Street_Station_Mosaic_Tile.jpg',
        design: {
            background: 'bushwick',
            style: 'dual', palette: 2, wear: 0.5,
            text: 'BUSHWICK AVE.', line2: 'ABERDEEN ST.', layout: 'equal',
            colors: { field: '#4d3733', outer: '#84674c', rim: '#382b24', trim: '#ccad44', accent: '#57432d' },
        },
    },
    {
        name: 'DeKalb Av',
        source: commons + 'DeKalb_Avenue_Mosaic_Tile.jpg',
        design: {
            background: 'dekalb',
            style: 'dual', palette: 0, wear: 0.4, text: 'DEKALB AVE.',
            colors: { field: '#2b3262', outer: '#1f2e53', rim: '#d3b770', trim: '#507e71', accent: '#e2d7bc' },
        },
    },
    {
        name: 'Vernon Blvd – Jackson Av',
        source: commons + 'Vernon_Jackson_Mosaic_Tile.jpg',
        design: {
            background: 'vernon',
            style: 'dual', palette: 4, wear: 0.4, text: 'VERNON-JACKSON AVE\'S',
            colors: { field: '#3c334a', outer: '#674840', rim: '#997a45', trim: '#baa66f', accent: '#d9cfab' },
        },
    },
    {
        name: 'Cypress Av',
        source: commons + 'Cypress_mosaic_straight_view.jpg',
        design: {
            background: 'cypress',
            style: 'dual', palette: 4, wear: 0.45, text: 'CYPRESS AVE.',
            colors: { field: '#241f32', outer: '#59775f', rim: '#637556', trim: '#d4ab51', accent: '#433528' },
        },
    },
    {
        name: '34 St – Penn Station',
        source: commons + '34th_Street_Penn_Station_Mosaic_Tile.jpg',
        design: {
            background: 'penn',
            style: 'ind', palette: 3, wear: 0.3,
            text: '34TH STREET', line2: 'PENN. STATION', layout: 'equal',
            colors: { field: '#78282c', outer: '#17171a', letter: '#f5edda' },
        },
    },
    {
        name: '50 St – Eighth Av',
        source: commons + '50th_Street_Station_Mosaic_Tile.jpg',
        design: {
            background: 'eighth50',
            style: 'ind', palette: 0, wear: 0.2, text: '50TH ST.',
            directions: [{ text: '49', arrow: 'right' }],
            colors: { field: '#40295c', outer: '#121118' },
        },
    },
    {
        name: 'Steinway St',
        source: commons + 'IND_Queens_Boulevard_Steinway_Street_Mosaic.jpg',
        design: {
            background: 'purple',
            style: 'ind', palette: 0, wear: 0.25, text: 'STEINWAY ST.',
            directions: [{ text: 'BROADWAY', arrow: 'left' }],
            colors: { outer: '#38345d' },
        },
    },
    {
        name: 'Woodhaven Blvd – Slattery Plaza',
        source: commons + 'Woodhaven_Blvd_Mosaic_Tile.jpg',
        design: {
            background: 'woodhaven',
            style: 'ind', palette: 1, wear: 0.2,
            text: 'WOODHAVEN BLVD.', line2: 'SLATTERY PLAZA', layout: 'subtitle',
            colors: { outer: '#89acc4' },
        },
    },
    {
        name: 'Carroll St',
        source: commons + 'IND_Carroll_Street_Mosaic.jpg',
        design: {
            background: 'green',
            style: 'ind', palette: 2, wear: 0.3, text: 'CARROLL ST.',
            directions: [{ text: 'SECOND PL', arrow: 'left' }],
            colors: { field: '#103619', outer: '#20532c', letter: '#f2eddf' },
        },
    },
    {
        name: 'Nostrand Av',
        source: commons + 'IND_Fulton_Nostrand_Avenue_Mosaic_Name_Tablet.jpg',
        design: {
            background: 'maize',
            style: 'ind', palette: 4, wear: 0.3, text: 'NOSTRAND AVE.',
            colors: { field: '#874123', outer: '#d99220' },
        },
    },
    {
        name: '182–183 Sts',
        source: commons + 'IND_Concourse_182nd-183rd_Streets_Mosaic_Name_Tablet.jpg',
        design: {
            background: 'claret',
            style: 'ind', palette: 3, wear: 0.25, text: '182ND-183RD ST.',
            directions: [{ text: '182ND ST', arrow: 'right' }],
            colors: { outer: '#822533' },
        },
    },
    ...openingExamples,
    ...lostExamples,
    ...vintageExamples,
    {
        name: 'Coney Island (concept)',
        design: {
            style: 'irt', palette: 1, wear: 0.4,
            text: 'CONEY ISLAND', line2: 'STILLWELL AV', layout: 'subtitle',
            directions: [{ text: 'BEACH', arrow: 'left' }, { text: 'TRAINS', arrow: 'right' }],
        },
    },
];
