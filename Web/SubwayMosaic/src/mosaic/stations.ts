import { canarsie } from './canarsie-stations.ts';
import { originalChelsea } from './studies/midtown.ts';
import { eighthAvenue } from './studies/eighth-avenue.ts';
import { lowerWestFourth } from './studies/west-fourth.ts';
import { crosstown } from './studies/crosstown.ts';
import { concourseLine } from './studies/concourse.ts';
import { queensBoulevard } from './studies/queens-boulevard.ts';
import { vintageExamples } from './vintage-stations.ts';
import { lostExamples } from './lost-stations.ts';
import { openingExamples } from './opening.ts';
import { laterTilework, study, subwayPhoto } from './study.ts';
import { broadway, princeStreet, type Design } from './design.ts';
import type { ArtworkExample } from '../signs/signs.ts';

export type Station = ArtworkExample<Design>;

// Each photograph anchors the spelling, colors and arrow direction to one
// platform. The opposite platform may point to a different exit.
const commons = 'https://commons.wikimedia.org/wiki/File:';

export const routes = [
    {
        name: 'Canarsie Line',
        note: 'Follow the L from Eighth Avenue to Bushwick. Compare the name tablets, exit arrows and pillar lettering.',
        entries: canarsie,
    },
    {
        name: 'Queens Boulevard',
        note: 'Follow the colors from 53 Street to Jamaica. Look below the tablets for earlier street names and alternate exits.',
        entries: queensBoulevard,
    },
    {
        name: 'Concourse Line',
        note: 'From the lower level at 145 St to Norwood, compare stairways, exits and trackside captions.',
        entries: concourseLine,
    },
    {
        name: 'Eighth Avenue',
        note: 'On the original IND line, compare the numbers under the arches with the full street names.',
        entries: eighthAvenue,
    },
    {
        name: 'Crosstown Line',
        note: 'From Court Square to Fulton Street, compare the mezzanine arrows, glass tablets and small names below the green bands.',
        entries: crosstown,
    },
];

const canal: Design = {
    background: 'canal', tablet: 'canal', style: 'dual', palette: 3, wear: .25, text: 'CANAL ST.',
    colors: {
        field: '#e5c268', letter: '#182041', outer: '#762733', rim: '#be663f', trim: '#7fada1', accent: '#e3984f',
    },
};

const columbus: Design = {
    background: 'circleBeam', tablet: 'columbusVine',
    style: 'irt', palette: 0, wear: .18, text: 'COLUMBUS CIRCLE', grout: '#625345',
    colors: { field: '#143015', outer: '#716f63', rim: '#f7e5c8', trim: '#424736', accent: '#d59965', letter: '#f9efd6' },
};

const columbia: Design = {
    background: 'columbiaExit', tablet: 'columbiaVine', text: 'COLUMBIA', line2: 'UNIVERSITY', layout: 'equal',
    style: 'irt', palette: 1, wear: .21, grout: '#63554b',
    colors: {
        field: '#0f1024', letter: '#ffefd3', outer: '#315b89', rim: '#67664b', trim: '#3e536a', accent: '#e0ad69',
    },
};

const wallStreet: Design = {
    background: 'wallGreen', tablet: 'wallVine', text: 'WALL ST',
    style: 'irt', palette: 0, wear: .26, grout: '#655b4d',
    colors: {
        field: '#140f25', letter: '#fff1d6', outer: '#9ea27b', rim: '#8e9a7d', trim: '#32433c', accent: '#e5ae55',
    },
};

export const stations: Station[] = [
    {
        name: '81 St – Museum of Natural History',
        source: commons + '81_Street_wall_vc.jpg',
        note: 'This interpretation brings the glass monarch and bronze fossils together. Compare the two exits for views of individual walls.',
        design: {
            background: 'museum', tablet: 'indMuseumGlass',
            style: 'ind', palette: 0, wear: .34, grout: '#847565', gloss: .57,
            text: '81ST ST.·MUSEUM OF', line2: 'NATURAL HISTORY.', layout: 'equal',
            directions: [{ text: 'MUSEUM', arrow: 'left' }],
            motif: 'monarch',
            colors: { field: '#221f4b', outer: '#101314', letter: '#f6ebd3' },
        },
    },
    {
        name: 'Prince St',
        source: commons + 'Prince_Street_BMT_002.JPG',
        note: 'Two diamond pendants interrupt the white surround. Two brick courses separate the name and the checked line.',
        design: princeStreet,
    },
    study('R22', 'Prince St · Bench', ['00', 'NYC_Subway_-_Prince_Street_Station_-_Sign_2.jpg'], {
        ...princeStreet, text: 'PRINCE ST.', tablet: 'princeStop', background: 'princeBench', fullPlatform: true,
        colors: { field: '#172752', trim: '#909659', accent: '#db9d4d', letter: '#f3ddb4' },
    }, 'A single ivory piece follows the T. Two original figures recall the steel and stone inlays along the checked line.'),
    {
        name: '72 St · Historic panel',
        note: 'Follow the cream line around five blue squares. The original has no name. Full platform view adds the riveted posts.',
        source: commons + '72nd_Street_IRT_Broadway_001.JPG',
        design: { ...broadway, tablet: 'panel' },
    },
    {
        name: '72 St · Lettering adaptation',
        note: 'An imagined name tablet between two panels. The twisted ropes and gold flowers come from the original wall.',
        source: commons + '72nd_Street_IRT_9263.JPG',
        design: { ...broadway, tablet: 'broadway' },
    },
    study('125', 'Columbus Circle', ['1f', '2026-11-18_10_57_06_The_tile_sign_next_to_the_platform_of_the_59th_Street_-_Columbus_Circle_stop_on_the_IRT_Broadway_-_Seventh_Avenue_Line_in_Manhattan,_New_York_City,_New_York.jpg'], columbus,
        'Two four-petal rosettes flank the vine. Full platform view shows the beam that shades the green glass.'),
    study('125', 'Columbus Circle · Number pier', ['ab', 'Columbus_Circle_IRT_004.JPG'], {
        ...columbus, background: 'columbus', wear: .13, grout: '#857f73',
        colors: { field: '#10210b', outer: '#7a7868', trim: '#494b3c', rim: '#d7c7aa', accent: '#b59255', letter: '#d6cdba' },
    }, 'A white 59 projects from the olive cornice. Change Plaque lettering to give the yellow brick pier your own number.'),
    study('125', 'Columbus Circle · Vine cornice', ['13', 'Columbus_Circle_Mosaic_Tile.jpg'], {
        ...columbus, background: 'caravels',
    }, 'The green glass interrupts a continuous band. The carved cornice above it has urns and coiling vines.'),
    {
        name: 'Columbus Circle · Faience',
        note: 'A cast panel with semicircular fans. The wider setting interprets an early drawing of the ship plaques.',
        source: 'https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg',
        design: {
            style: 'irt', background: 'caravels', tablet: 'caravel',
            text: 'COLUMBUS', line2: 'CIRCLE', layout: 'equal', wear: .27, gloss: .72, palette: 0, grout: '#706850',
            colors: {
                outer: '#1f2b15', field: '#102919', trim: '#4e613a', rim: '#7f905d',
                accent: '#506b43', letter: '#f2eacc',
            },
        },
    },
    originalChelsea,
    study('117', 'Columbia University', ['eb', '116th_Street_Columbia_University_Mosaic_Tile.jpg'], {
        ...columbia, directions: [{ text: '116TH ST', arrow: 'left' }],
    }, 'A lamp and an open book flank the two-line name. The exit below it has a raised, underlined TH.'),
    study('117', 'Columbia University · Seal', ['0b', '116th_Street_Columbia_University_IRT_002.JPG'], {
        ...columbia, background: 'columbia',
    }, 'The blue border continues into the wall. Full platform view shows the 116 shield and the university seal.'),
    study('R23', 'Canal St', ['1a', 'Canal_Street_Mosaic_Tile.jpg'], canal,
        'The name interrupts the blue and green band. The characters 華埠 for Chinatown flank the lettering.', laterTilework),
    study('Q01', 'Canal St · Manhattan Bridge', subwayPhoto(1662), { ...canal, background: 'canalBridge', tablet: 'canalBraid' },
        'On the N and Q platforms, a pair of gold diamonds hangs above the name. Braided glass frames the two characters.', laterTilework),
    study('419', 'Wall St', ['1c', 'Wall_Street_Mosaic_Tile.jpg'], wallStreet,
        'Eight gold diamonds line the bottom of the tablet. Look for pale bellflowers along the two edges.'),
    study('419', 'Wall St · Stockade', ['2a', 'Wall_Street_IRT_003.JPG'], {
        ...wallStreet, background: 'stockade',
        colors: { ...wallStreet.colors, outer: '#999979', rim: '#a4a794', trim: '#374863', accent: '#c59957' },
    }, 'The blue border meets a pair of gold flowers. Full platform view shows the stockade reliefs and the W panels below them.'),
    {
        name: 'Christopher St – Sheridan Sq',
        note: 'The tail of the Q loops back into the letter. Turn on Full platform view to see the wooden bench against the pink tiles.',
        source: commons + 'Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg',
        design: {
            background: 'sheridan', tablet: 'sheridan',
            style: 'dual', palette: 1, wear: .27, grout: '#716c60',
            text: 'CHRISTOPHER ST.', line2: 'SHERIDAN SQ.', layout: 'equal',
            colors: { field: '#242922', outer: '#323d4b', rim: '#4b5149', trim: '#656d61', accent: '#bba77d', letter: '#dcc38d' },
        },
    },
    study('638', 'Spring St', ['d2', 'Spring_Street_Station_Mosaic_Tile_007.jpg'], {
        background: 'spring1904', tablet: 'springVine', text: 'SPRING ST',
        style: 'irt', palette: 1, wear: .26, grout: '#695c51',
        colors: { field: '#13132d', outer: '#708093', rim: '#a2a29a', trim: '#384e61', accent: '#ce9251', letter: '#f8ebcf' },
    }, 'Copper-colored knots flank the vine above the name. Full platform view shows the S shields and the bench.'),
    study('638', 'Spring St · Exit arrow', ['bf', 'SpringmosaicDWN.JPG'], {
        background: 'springExit', tablet: 'springTile', text: 'SPRING ST',
        style: 'irt', palette: 1, wear: .25, grout: '#776959',
        directions: [{ text: 'SPRING ST', arrow: 'right' }],
        colors: { field: '#191c36', outer: '#8998aa', rim: '#64675c', letter: '#faf1dc' },
    }, 'A narrow blue edge replaces the vine. A short white shaft starts the exit sign below the name.', laterTilework),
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
    ...openingExamples,
    ...lostExamples,
    ...vintageExamples,
    ...routes.flatMap(route => route.entries),
    ...lowerWestFourth,
    {
        name: 'Coney Island (concept)',
        design: {
            style: 'irt', palette: 1, wear: 0.4,
            text: 'CONEY ISLAND', line2: 'STILLWELL AV', layout: 'subtitle',
            directions: [{ text: 'BEACH', arrow: 'left' }, { text: 'TRAINS', arrow: 'right' }],
        },
    },
];
