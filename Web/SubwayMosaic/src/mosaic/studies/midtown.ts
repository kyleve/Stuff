import type { Design } from '../design.ts';
import { laterTilework, study, subwayPhoto } from '../study.ts';
import { exit, ind } from './ind.ts';
import { pennStation } from './penn.ts';

const caption = { tablet: 'indNumber', wear: .32, gloss: .35, grout: '#907f72' } as const;
const circle: Design = {
    style: 'ind', tablet: 'indInlay', background: 'columbusCircle', palette: 1, text: '59', wear: .27,
    colors: { field: '#263552', outer: '#120d0b', letter: '#f2e1c3' }, grout: '#c1ac8b',
    light: .505, gloss: .33,
};
const terminal: Design = {
    style: 'ind', tablet: 'indInlay', background: 'portAuthority', palette: 0, text: '42', wear: .21,
    colors: { field: '#353345', outer: '#0c0a0f', letter: '#e5e0d6' }, grout: '#8e8376',
    light: .47, gloss: .61,
};

const lower: Design = {
    style: 'ind', tablet: 'indLower', text: '42ND ST.', background: 'lower42', palette: 0,
    directions: [{ text: '42ND ST.', arrow: 'left' }, { text: '40TH ST.', arrow: 'right' }],
    colors: { field: '#ddbd88', letter: '#14141e' }, wear: .46, gloss: .4, light: .415, grout: '#ab8e67',
};

const fifty: Design = {
    style: 'ind', tablet: 'indMidtown', background: 'midtownTile', palette: 0, text: '50TH ST.', wear: .31,
    colors: { field: '#2c1a42', letter: '#d7d0c4', outer: '#090909' }, grout: '#a48e84', gloss: .59,
};
const chelsea: Design = {
    style: 'ind', tablet: 'indChelsea', background: 'chelsea', palette: 4, text: '23RD ST.', wear: .28,
    colors: { field: '#c6800c', letter: '#dbdfe1', outer: '#d08b11' }, grout: '#9c7848', gloss: .68,
};
export const originalChelsea = study('A30', '23 St', ['5c', 'IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg'], {
    ...chelsea, ...exit('25', 'right'), wear: .36, grout: '#413632', light: .456, gloss: .66,
    colors: { field: '#c98700', letter: '#dadce2', outer: '#d28c00' },
}, 'Count the glass under the raised RD. Both letters share a single underline, thirteen pieces long.');

const fourteenth: Design = {
    style: 'ind', tablet: 'indFourteenth', background: 'mezzanine14', palette: 4, text: '14TH ST.', wear: .25,
    colors: { field: '#ce932d', letter: '#ede3d0', outer: '#782d11' }, grout: '#d2ad7c', gloss: .32,
};
const track: Design = {
    ...caption, style: 'ind', background: 'fiftyTrack', palette: 0, text: '50',
    colors: { field: '#131212', letter: '#e3dfd1' },
};

export const midtown = [
    study('A24', 'Columbus Circle · Original 59', subwayPhoto(709), ind('circle59', '59', caption),
        'In this 1999 view, a row of white squares separates the small numbers from the dark blue band.'),
    study('A24', 'Columbus Circle · Inlaid 59', ['a6', '59th_Street_NYC_subway_tilework.jpg'], circle,
        'Six courses of cream tile form the 59. The black edging stops against each figure, leaving the round ends visible above and below it.',
        laterTilework),
    study('A25', '50 St · 49 Street exit', ['b1', '50th_Street_Station_Mosaic_Tile.jpg'], { ...fifty, ...exit('49', 'right') },
        'Fifty is set in violet glass with a black surround. Look down a row to see the arrow to 49 Street.'),
    study('A25', '50 St · Double arrow', subwayPhoto(79615), { ...fifty, ...exit('50', 'both') },
        'Two complete arrows flank the number. Count ten black squares, four for each arrow and one for each digit.'),
    study('A25', '50 St · 52 Street exit', subwayPhoto(87964), { ...fifty, background: 'fiftyJunction', ...exit('52', 'right') },
        'Two painted electrical cabinets sit beside the arrow to 52 Street. The S in the glass has an almost upright upper end.'),
    study('A25', '50 St · Patched caption', ['73', '50th_Street_IND_8th_Avenue_Line_0631.JPG'], { ...fifty, background: 'fiftyPatch' },
        'A patch of six pale squares fills the space where other tablets carry a street number and an arrow.'),
    study('A25', '50 St · Track wall', subwayPhoto(119054), track,
        'Across the rails the number appears on two black tiles in each bay. The white field ends at two different heights.'),
    study('A27', '42 St · Original orchid', subwayPhoto(784), ind('orchid42', '42', caption),
        'Two courses of orchid tile run between narrow black edges. Before the new wall went in, white figures on black squares identified the stop.'),
    study('A27', '42 St · Inlaid 42', subwayPhoto(45885), terminal,
        'The crossbar of the 4 takes the place of the lower border. Two much smaller numbers flank the opening below the band.',
        laterTilework),
    study('A27', '42 St · High inlay', ['b6', '42nd_Street_NYC_subway_tilework.jpg'], { ...terminal, tablet: 'indHigh' },
        'Here the diagonal starts two squares above the stripe. The foot of the 2 cuts into the black border.',
        laterTilework),
    study('A27', '42 St · Low inlay', subwayPhoto(50296), { ...terminal, tablet: 'indLow' },
        'In this bay the crown of the 2 just meets the top edge. The crossbar of the 4 almost disappears into the white tiles below.',
        laterTilework),
    study('A27', '42 St · Lower platform, paired exits', subwayPhoto(772), lower,
        'At the closed lower platform the name is in dark glass. In this 1997 view the two street arrows share one line.',
        laterTilework),
    study('A27', '42 St · Lower platform, stacked exits', subwayPhoto(95451), { ...lower, tablet: 'indLowerStack' },
        'Elsewhere on the same level, the two arrows share five tiles. Read 42 Street above 40 Street. Each street number fits on a single upright.',
        laterTilework),
    study('A27', '42 St · Lower track wall', subwayPhoto(26345), {
        text: '42', tablet: 'indMarker', style: 'ind', palette: 0, background: 'lowerTrack42',
        colors: { field: '#e1dcd2', letter: '#1f1c21' }, wear: .27, gloss: .29, grout: '#aea190',
    }, 'Across the track, the black 42 sits one white course below the band. The narrow purple tiles stand on end.',
    laterTilework),
    ...pennStation,
    study('A30', '23 St · 23 Street exit', ['4f', 'Mosaic_at_23rd_Street_station_(8th_Ave),_June_12_2026.jpg'], { ...chelsea, ...exit('23', 'right') },
        'The field and border are both gold. The large numerals in glass repeat in white on the right arrow.'),
    study('A30', '23 St · 24 Street exit', ['09', '23rd_Street_Station_Mosaic.jpg'], { ...chelsea, ...exit('24', 'left') },
        'At this tablet, the left arrow gives the middle of three exit streets.'),
    study('A30', '23 St · 25 Street exit', ['9d', '23rd_Street_Mosaic_Tile_003.jpg'], {
        ...chelsea, ...exit('25', 'right'), background: 'midtownTile', light: .32, gloss: .35, grout: '#62584d',
        colors: { field: '#a35f1d', letter: '#d8d4c9', outer: '#ab6a1f' },
    }, 'In this view the white reflection runs above the frame. The gold glass looks almost brown.'),
    study('A30', '23 St · Iron gate', ['ef', '23rd_St_IND_Eighth_Av_td_(2018-11-23)_05.jpg'], {
        ...chelsea, ...exit('23', 'right'), background: 'chelseaGate', fullPlatform: true,
        gloss: .61, wear: .43, grout: '#4a3728',
        colors: { field: '#ac7521', outer: '#bd8017', letter: '#fef7ed' },
    }, 'A short pipe bends down above the name. Beside the gate, the gold surrounding WOMEN has lost some of its glaze.'),
    study('A30', '23 St · Miniature', ['f7', '23rd_St_IND_Eighth_Av_td_(2019-11-15)_05.jpg'], { ...chelsea, background: 'mini23', ...exit('23', 'right') },
        'In this 2019 view a tiny orange copy of the tablet fits in the gap above the exit number. Look for a second arrow on it.'),
    study('A30', '23 St · Name tablet', ['91', '23rd_Street_Mosaic_Tile_002.jpg'], chelsea,
        'No arrow appears below this tablet. The underline below RD runs across the full width of the two letters.'),
    study('A31', '14 St · Track wall', subwayPhoto(638), { ...track, background: 'fourteenBand', text: '14', palette: 4 },
        'In this older view, the black squares sit one course below three rows of gold tile. Look above the stripe for the upright white bricks.'),
    study('A31', '14 St · Mezzanine', ['eb', '14th_St–8th_Av_td_(2019-01-03)_23_-_Mezzanine_Mosaic.jpg'], fourteenth,
        'The 1 has a curved flag and the S has two nearly circular turns. A narrow white space separates the brown frame from the gold stripe.',
        laterTilework),
    study('A31', '14 St · Miniature', ['67', '14th_St–8th_Av_td_(2018-08-16)_04_-_Mezzanine.jpg'], { ...fourteenth, background: 'mini14' },
        'A photograph from 2018 shows a little copy below the big tablet. It has its own gold stripe over a brown frame.',
        laterTilework),
    study('A31', '14 St · White wall', ['0b', '14th_St–8th_Av_td_(2022-01-31)_03_-_IND.jpg'], { ...fourteenth, background: 'midtownTile' },
        'Here white squares surround the name on all four sides. Only six small rows of glass make up the raised TH.',
        laterTilework),
];
