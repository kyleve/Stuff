import type { Design } from '../design.ts';
import { laterTilework, study, subwayPhoto } from '../study.ts';
import { ind } from './ind.ts';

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

export const midtown = [
    study('A24', 'Columbus Circle · Original 59', subwayPhoto(709), ind('circle59', '59', caption),
        'In this 1999 view, a row of white squares separates the small numbers from the dark blue band.'),
    study('A24', 'Columbus Circle · Inlaid 59', ['a6', '59th_Street_NYC_subway_tilework.jpg'], circle,
        'Six courses of cream tile form the 59. The black edging stops against each figure, leaving the round ends visible above and below it.',
        laterTilework),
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
];
