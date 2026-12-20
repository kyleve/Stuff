import type { Design } from './design.ts';
import type { Station } from './stations.ts';
import { backgrounds, type Background } from './walls/catalog.ts';

// Names preserve the editor's existing favorite keys. The route follows
// the original alignment across 42 Street, before the H system opened.
export const openingStops = [
    'Old City Hall', 'Brooklyn Bridge', 'Worth St', 'Canal St · IRT', 'Spring St', 'Bleecker St', 'Astor Place',
    '14 St – Union Square', '18 St', '23 St · Lexington Av', '28 St · Lexington Av', '33 St', 'Grand Central · IRT',
    'Times Sq – 42 St', '50 St · Broadway', 'Columbus Circle', '66 St', '72 St · Historic panel', '79 St',
    '86 St · Broadway', '91 St', '96 St – Broadway', '103 St · Broadway', '110 St · Cathedral Pkwy',
    'Columbia University', '125 St · Viaduct', '137 St · Broadway', '145 St · Broadway',
];

// Interpret the documented color schemes in the station survey. The
// photographs span different decades, including replacement tablets.
// https://www.nycsubway.org/wiki/Architectural_Designs_for_New_York%27s_First_Subway_%28Framberger%29
function example(stop: number, background: Background, text: string, field: string, outer: string, trim: string,
    options: Partial<Design> = {}): Station {
    return {
        name: openingStops[stop - 1], source: backgrounds[background].photo,
        design: {
            style: 'irt', text, palette: 1, wear: 0.36, background,
            colors: { field, outer, trim, rim: '#d8c49a', accent: '#b08954', letter: '#fcf1da' },
            ...(/^[0-9]+(?:ST|ND|RD|TH) /.test(text) && { ordinals: true }),
            ...options,
        },
    };
}

export const openingExamples: Station[] = [
    example(2, 'bridge1904', 'BROOKLYN BRIDGE', '#162933', '#87999b', '#445d61'),
    example(3, 'worth1904', 'WORTH ST', '#153a3c', '#c8a369', '#426757'),
    example(4, 'canal1904', 'CANAL ST', '#193637', '#728770', '#344949'),
    example(9, 'irt18', '18TH ST', '#183936', '#c4aa7b', '#49425d'),
    example(10, 'irt23', '23RD ST', '#222123', '#927490', '#51435f'),
    example(11, 'irt28', 'TWENTY-EIGHTH', '#173858', '#254d72', '#102b4a', {
        tablet: 'stepped', line2: 'STREET', layout: 'equal',
    }),
    example(12, 'eagle', '33RD ST', '#141e41', '#bfa260', '#435877'),
    example(13, 'grand1904', 'GRAND CENTRAL', '#1d2c3c', '#897464', '#9a382b'),
    example(15, 'irt50', '50TH ST', '#1c4134', '#376350', '#193329', { tablet: 'stepped' }),
    example(17, 'irt66', '66TH ST', '#d8b44e', '#9f7831', '#815927', {
        tablet: 'stepped', colors: { field: '#d8b44e', outer: '#9f7831', trim: '#815927', rim: '#fae6a5', letter: '#3f3023' },
    }),
    example(19, 'irt79', '79TH ST', '#163d2d', '#b49967', '#445a38'),
    example(20, 'irt86', '86TH ST', '#19254c', '#ceb486', '#475774'),
    example(21, 'irt91', '91ST ST', '#161f3e', '#7c9274', '#344f4a'),
    example(23, 'irt103', '103RD ST', '#223928', '#ac6259', '#567959'),
    example(24, 'cathedral', 'CATHEDRAL PARKWAY', '#253e28', '#cb9b78', '#a15845'),
    // The viaduct was above ground. The cream enamel board and open
    // railings are based on the National Archives' later platform view.
    example(26, 'viaduct', '125 STREET', '#f5edd6', '#1b2d2d', '#192926', {
        tablet: 'viaduct', wear: 0.24,
        colors: { field: '#f5edd6', letter: '#201f1e', outer: '#243536', rim: '#544941', trim: '#151b1b' },
    }),
    example(27, 'irt137', '137TH ST', '#263c62', '#b9c0bc', '#5b6a7f'),
    example(28, 'irt145', '145TH ST', '#1f3149', '#51728b', '#244965'),
];
