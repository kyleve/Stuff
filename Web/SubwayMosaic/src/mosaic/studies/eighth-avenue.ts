import type { Design } from '../design.ts';
import { study } from '../study.ts';
import { exit } from './ind.ts';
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

export const eighthAvenue = [
    study('A03', 'Dyckman St · 200th Street', ['02', 'Dyckman–200th_St_IND_td_(2019-04-27)_01.jpg'], burgundy('dyckman', 'DYCKMAN-200TH ST.'),
        'The platform name includes the old 200 Street designation. Look for the small TH after the two zeros.'),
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
    ...naturalHistory,
];
