import type { Design } from '../design.ts';
import { laterTilework, study } from '../study.ts';
import { exit, ind } from './ind.ts';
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

function downtown(color: 'blue' | 'red'): Design {
    const blue = color === 'blue';
    return {
        style: 'ind', text: 'DOWNTOWN', tablet: 'indStairRight', background: 'stairHall',
        palette: blue ? 1 : 3, wear: .34, colors: { field: blue ? '#0b1842' : '#74281f', letter: '#f6ecde' },
    };
}

export const eighthAvenue = [
    study('A02', 'Inwood · Original 207', {
        source: 'https://www.nycsubway.org/perl/show?115475',
        photoUrl: 'https://images.cf.nycsubway.org/images/i115000/img_115475.jpg',
    }, { ...trackNumber, background: 'inwood', text: '207' },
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
    study('A12', '145 St · Upper level', ['1c', '145th_Street_Station_001.jpg'],
        ind('upper145', '145', {
            ...number, wear: .55, colors: { field: '#313133', letter: '#afada5' }, grout: '#776b62',
        }),
        'Follow the black edges to the right of the number. The lower one drops first, widening the amber stripe by one tile.'),
    study('A15', '125 St · St Nicholas Av', ['4e', '125th_Street_Station_001.jpg'],
        ind('harlem125', '125', {
            ...number, gloss: .31, colors: { field: '#26231d', letter: '#d8cab4' },
        }),
        'Look at the slanted end of the 2 and the curved top bar on the 5. One white row separates them from the green band.'),
    study('A19', '96 St · Downtown', ['d2', '96th_St_IND_8th_Av_td_(2019-04-18)_08.jpg'], downtown('blue'),
        'On the stairs the downtown arrow and lettering sit on dark blue glass. Compare the burgundy sign at Dyckman Street.'),
    ...naturalHistory,
];
