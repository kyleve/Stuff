import type { Design } from '../design.ts';
import { laterTilework, study, subwayPhoto } from '../study.ts';
import { exit, ind } from './ind.ts';
import { broadwayNassau } from './broadway-nassau.ts';
import { jayStreet } from './jay-street.ts';
import { highStreet } from './high-street.ts';
import { chambersStreet } from './chambers-street.ts';
import { canalStreet } from './canal-street.ts';
import { springStreet } from './spring-street.ts';
import { upperWestFourth } from './west-fourth.ts';
import { midtown } from './midtown.ts';
import { naturalHistory } from './natural-history.ts';

function burgundy(background: Design['background'], text: string): Design {
    const deep = background === 'overlookArch' || background === 'overlook';
    return {
        style: 'ind', tablet: 'indEighth', palette: 3, wear: .36, gloss: .42,
        background, text, light: deep ? .45 : .5,
        colors: { field: deep ? '#370b0a' : '#581918', outer: '#060808', letter: deep ? '#b9bdbe' : '#d7d1c7' },
        grout: deep ? '#988e83' : '#897e6a',
    };
}

const number = { tablet: 'indNumber', gloss: .5, light: .52 } as const;
const trackNumber = {
    ...number, style: 'ind', wear: .36, palette: 3,
    colors: { field: '#101116', letter: '#e6e0d3' },
} as const;

function platform(text: string, field: string, palette = 1, gloss = .52): Design {
    return {
        text, style: 'ind', tablet: 'indEighth', background: palette === 1 ? 'parkWest' : 'sugarHill',
        palette, wear: .34, gloss, colors: { field, letter: '#d4d4cc', outer: '#090a0b' },
        grout: '#9e9388',
    };
}

const amsterdam: Design = {
    ...platform('163RD STREET', '#ac6417', 4, .45), line2: 'AMSTERDAM AVE.', layout: 'subtitle',
};
const cathedral: Design = {
    ...platform('110TH STREET', '#0b0c24', 1, .54), line2: "CATHEDRAL P'KWAY.", layout: 'subtitle',
};

const sugarHill = platform('155TH ST.', '#945312', 4);
const harlem = { ...platform('135TH ST.', '#103711', 2, .48), tablet: 'indHarlem' } as const;
const morningside = { ...platform('116TH ST.', '#0b2542', 1, .43), tablet: 'indHarlem' } as const;
const west103 = platform('103RD ST.', '#101631', 1, .61);
const west96 = platform('96TH ST.', '#061132', 1, .66);
const west86 = platform('86TH ST.', '#10102d');
const west72 = platform('72ND ST.', '#0d1e37', 1, .39);

function downtown(color: 'blue' | 'red'): Design {
    const blue = color === 'blue';
    return {
        style: 'ind', text: 'DOWNTOWN', tablet: 'indStairRight', background: 'stairHall',
        palette: blue ? 1 : 3, wear: .34, colors: { field: blue ? '#0b1842' : '#74281f', letter: '#f6ecde' },
    };
}

export const eighthAvenue = [
    study('A02', 'Inwood · Original 207', subwayPhoto(115475),
        { ...trackNumber, background: 'inwood', text: '207' },
        'In a photograph from the 1980s, the three black squares are the only break in the white tile behind the train.'),
    study('A02', 'Inwood · 207 after 1999', ['56', '207_Street_vc.jpg'],
        ind('inwoodBand', '207', { ...number, grout: '#c5bfb1', wear: .16 }),
        'In 1999 a narrow claret stripe with pale gray edges appeared above the number. Four small tiles span the red part.',
        laterTilework),
    study('A03', 'Dyckman St · 200th Street', ['02', 'Dyckman–200th_St_IND_td_(2019-04-27)_01.jpg'], burgundy('dyckman', 'DYCKMAN-200TH ST.'),
        'The platform name includes the old 200 Street designation. Look for the small TH after the two zeros.'),
    study('A03', 'Dyckman St · Downtown', ['96', 'Dyckman–200th_St_IND_td_(2019-04-27)_06.jpg'], downtown('red'),
        'At the head of the stairs a white arrow runs just below the letters. Look for two rows of glass in its tail.'),
    study('A05', '190 St · Arched recess', ['66', '190th_Street_IND_Eighth_Avenue_1.JPG'], burgundy('overlookArch', '190'),
        'The upright 1 is only three pieces wide. The white squares above it give way to upright rectangles under the arch.'),
    study('A05', '190 St · Overlook Terrace', ['f3', '190th_Street_IND_Eighth_Avenue_3.JPG'], burgundy('overlook', '190-OVERLOOK TER.'),
        'On the stair landing the burgundy strip names the street at the foot of the hill. The 0 and the three Os have flat sides.'),
    study('A06', '181 St · Fort Washington', ['72', 'IND_181st_Street_Mosaic_Name_Tablet.jpg'], burgundy('fortWashington', '181'),
        'Two single strokes flank an 8 with a broad lower bowl. Look for the painted pipe and its brackets beside the glass.'),
    study('A06', '181 St · 184 Street exit', ['6d', '181_St_IND_SB_platform_jeh.jpg'],
        { ...burgundy('heightsExit', '181'), ...exit('184', 'right') },
        'Look under the tablet on the southbound platform. The arrow for 184 Street runs across seven black tiles.'),
    study('A06', '181 St · 181 Street exit', ['7e', '181st_Street_Northbound_IND_8th_Avenue_Line_Platform,_December_2025.jpg'],
        { ...burgundy('heightsExit', '181'), ...exit('181', 'right') },
        'Above the bench on the northbound side, the same right arrow points toward 181 Street.'),
    study('A07', '175 St · Track wall', ['a5', 'IND_175th_Street_Platform.jpg'], { ...trackNumber, background: 'bridge175', text: '175' },
        'The track wall has no stripe. White squares continue around the corners and into the recesses.'),
    study('A09', '168 St · Broadway', ['6e', 'IND_Eighth_168th_Street_Tile_Caption.jpg'],
        ind('heights168', '168', {
            ...number, gloss: .64, colors: { field: '#111d26', letter: '#eceae2' },
        }),
        'The foot of the 1 flares a little. The two openings in the 8 are flattened ovals, narrower at the top.'),
    study('A10', '163 St · Ventilation grilles', ['1b', '163rd_Street_Amsterdam_Avenue_Mosaic_Tile.jpg'], { ...amsterdam, background: 'heightsGrilles' },
        'Beneath the grilles the upright of the 1 is two pieces wide. The small R in RD uses a single piece across its stem.'),
    study('A10', '163 St · 161 Street exit', subwayPhoto(95083), { ...amsterdam, ...exit('161', 'left') },
        'The glass names 163 Street and Amsterdam Avenue. The separate strip points left to 161 Street.'),
    study('A10', '163 St · 163 Street right', ['3a', '163rd_Street_Amsterdam_Avenue_Station_Mosaic.jpg'], { ...amsterdam, ...exit('163', 'right') },
        'The underline beneath RD is a single course of white glass. The right arrow repeats the number alone.'),
    study('A10', '163 St · 163 Street left', ['a9', '163_St-Amsterdam_Av_(43142722030).jpg'], { ...amsterdam, ...exit('163', 'left') },
        'Over a bench on this platform the 163 Street arrow points left. Each figure fills one black square.'),
    study('A10', '163 St · Downtown', subwayPhoto(95081), {
        text: 'DOWNTOWN', style: 'ind', tablet: 'indStairShort', background: 'stairHall', palette: 4,
        wear: .4, colors: { field: '#9e5418', letter: '#ead8bc' },
    }, 'Two arrowheads fit just below the letters. Ten rows of orange glass span two courses of white tile.'),
    study('A11', '155 St · 153 Street exit', ['d2', '155th_Street_-_Brooklyn_Bound_Platform.jpg'],
        { ...sugarHill, ...exit('153', 'left') },
        'The large amber tablet says 155TH. Read the arrow below it for the exit two streets south.'),
    study('A11', '155 St · 155 Street exit', subwayPhoto(108828),
        { ...sugarHill, ...exit('155', 'right') },
        'Another tablet has a right arrow to 155 Street. Across town on the Concourse Line, the 155 St tablet adds Eighth Avenue.'),
    study('A11', '155 St · Uptown', subwayPhoto(70273), {
        text: 'UPTOWN', style: 'ind', tablet: 'indStairRight', background: 'uptownBrick', palette: 4,
        wear: .33, gloss: .32, colors: { field: '#7c3916', letter: '#dddac7' },
    }, 'Four courses of long, staggered white bricks flank the orange glass at this stairway.'),
    study('A11', '155 St · Ventilation grilles', subwayPhoto(645),
        { ...sugarHill, background: 'heightsGrilles', ...exit('155', 'left') },
        'Over this left arrow the black frame sits one square below the grilles. Look for the same ironwork at 163 Street.'),
    study('A12', '145 St · Upper level', ['1c', '145th_Street_Station_001.jpg'],
        ind('upper145', '145', {
            ...number, wear: .55, colors: { field: '#313133', letter: '#afada5' }, grout: '#776b62',
        }),
        'Follow the black edges to the right of the number. The lower one drops first, widening the amber stripe by one tile.'),
    study('A14', '135 St · 137 Street left', ['7c', 'IND_135th_Street_Mosaic_Name_Tablet.jpg'], { ...harlem, ...exit('137', 'left') },
        'Count the sixteen pieces across the line under TH. A broad field of green separates the suffix from ST.'),
    study('A14', '135 St · 137 Street right', subwayPhoto(108820),
        { ...harlem, ...exit('137', 'right') },
        'Find the same 137 Street exit in the opposite direction. There is no matching color band on this wall.'),
    study('A14', '135 St · 135 Street exit', ['1e', '135th_Street_Mosaic_Tile_001.jpg'], { ...harlem, ...exit('135', 'right') },
        'Look below the tablet for 135. The 3 on the black square is much wider than the one in the glass.'),
    study('A15', '125 St · St Nicholas Av', ['4e', '125th_Street_Station_001.jpg'],
        ind('harlem125', '125', {
            ...number, gloss: .31, colors: { field: '#26231d', letter: '#d8cab4' },
        }),
        'Look at the slanted end of the 2 and the curved top bar on the 5. One white row separates them from the green band.'),
    study('A16', '116 St · Name tablet', ['94', 'IND_116th_Street_Mosaic_Name_Tablet.jpg'], morningside,
        'Six columns of blue glass separate the two strokes of 11. The raised TH has the same wide rule as 135 Street.'),
    study('A16', '116 St · 116 Street exit', ['55', '116th_Street_Station_Mosaic_Tile.jpg'], { ...morningside, ...exit('116', 'left') },
        'A white row separates the blue name tablet from this arrow. Compare the wide spacing above with the three small digits below.'),
    study('A17', 'Cathedral Pkwy · 109 Street right', ['6b', '110th_Street_Cathedral_Parkway_Mosaic_Tile.jpg'], { ...cathedral, ...exit('109', 'right') },
        'Look for the triangular apostrophe between P and K on the lower line. The right arrow names 109 Street.', laterTilework),
    study('A17', 'Cathedral Pkwy · 109 Street left', subwayPhoto(97393), { ...cathedral, ...exit('109', 'left') },
        'In this view over a wooden bench, the 109 Street arrow points left.', laterTilework),
    study('A17', 'Cathedral Pkwy · 110 Street exit', ['2d', '2026-11-18_14_19_39_Mosaic_within_the_110th_Street-Cathedral_Parkway_stop_on_the_IND_Eighth_Avenue_Line_in_Manhattan,_New_York_City,_New_York.jpg'], { ...cathedral, ...exit('110', 'right') },
        'Two narrow strokes and a broad zero identify 110 Street. The exit tiles repeat the number with an arrow.', laterTilework),
    study('A17', 'Cathedral Pkwy · 110 caption', subwayPhoto(625), { ...cathedral, ...exit('110', 'none') },
        'A 1999 photograph shows just three black squares below the tablet, with no arrow at either end.', laterTilework),
    study('A17', 'Cathedral Pkwy · Name tablet', ['bf', '2013_110th_Street_Cathedral_Parkway_Station.jpg'], cathedral,
        'Here the wall runs unbroken below the tablet. The letters in CATHEDRAL are shorter than those in STREET.', laterTilework),
    study('A18', '103 St · 102 Street exit', ['2b', '103rd_Street_IND_IMG_9258.JPG'], { ...west103, ...exit('102', 'left') },
        'The narrow 1, flat-sided 0 and curved 3 leave space for a raised RD. The arrow below points to 102 Street.'),
    study('A18', '103 St · 103 Street exit', ['9f', '103rd_Street_IND_8th_Avenue_Line_Mosaic_Name_Tablet.jpg'], { ...west103, ...exit('103', 'right') },
        'The right arrow is seven tiles long. Each of the middle three carries a single white numeral.'),
    study('A19', '96 St · 95 Street exit', subwayPhoto(77561), { ...west96, ...exit('95', 'left') },
        'The left arrow here reads 95. Other signs on these platforms point to 96 and 97 Street.'),
    study('A19', '96 St · 96 Street exit', ['e7', '96_Street_wall_vc.jpg'], { ...west96, ...exit('96', 'left') },
        'Where the exit and station numbers agree, compare the curved figures in the glass with the ones on black tile.'),
    study('A19', '96 St · 97 Street exit', ['08', '96th_St_(38176869261).jpg'], { ...west96, ...exit('97', 'right') },
        'The right arrow points one street north. The 7 has a square top and a curved downstroke.'),
    study('A19', '96 St · Downtown', ['d2', '96th_St_IND_8th_Av_td_(2019-04-18)_08.jpg'], downtown('blue'),
        'On the stairs the downtown arrow and lettering sit on dark blue glass. Compare the burgundy sign at Dyckman Street.'),
    study('A20', '86 St · 86 Street left', ['5e', 'NYC,_86_St.jpg'], { ...west86, ...exit('86', 'left') },
        'Each end of the left arrow takes up two squares, the same width as the 86 in the middle.'),
    study('A20', '86 St · 86 Street right', subwayPhoto(161576), { ...west86, ...exit('86', 'right') },
        'The broad lower half of the 8 reaches close to the 6. Below it the arrow to 86 Street points right.'),
    study('A20', '86 St · 87 Street exit', subwayPhoto(724), { ...west86, ...exit('87', 'left') },
        'In this earlier photograph the left arrow gives another exit, at 87 Street.'),
    ...naturalHistory,
    study('A22', '72 St · Central Park West', ['7b', '72nd_Street_IND_8th_Avenue_Line_0627.JPG'], { ...west72, ...exit('72', 'left') },
        'The foot of the 2 ends on a slant. A white bar the width of both letters sits under the raised ND.'),
    study('A22', '72 St · 72 Street right', subwayPhoto(714), { ...west72, ...exit('72', 'right') },
        'In the other direction the feathers start on the left. The head of the arrow spans two squares on the right.'),
    study('A22', '72 St · Name tablet', subwayPhoto(716), west72,
        'Here white squares continue directly under the black frame. There is no arrow below the name.'),
    ...midtown,
    ...upperWestFourth,
    ...springStreet,
    ...canalStreet,
    ...chambersStreet,
    ...broadwayNassau,
    ...highStreet,
    ...jayStreet,
];
