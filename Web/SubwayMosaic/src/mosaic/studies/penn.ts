import type { Design } from '../design.ts';
import { laterTilework, study, subwayPhoto } from '../study.ts';

const penn: Design = {
    style: 'ind', tablet: 'indPenn', background: 'penn', palette: 3,
    text: '34TH STREET', line2: 'PENN. STATION', layout: 'subtitle',
    colors: { field: '#481615', rim: '#612528', outer: '#0e1010', letter: '#dad6c9' },
    wear: .23, grout: '#b29b88', gloss: .68,
};

export const pennStation = [
    study('A28', '34 St – Penn Station', ['d1', '34th_Street_Penn_Station_Mosaic_Tile.jpg'], penn,
        'The glass 34 and STREET stand twelve rows high. A second, black border surrounds the older red tiles.',
        laterTilework),
    study('A28', '34 St · Penn in 1999', subwayPhoto(692), {
        ...penn, tablet: 'indPennEarly', background: 'pennEarly', wear: .37, gloss: .47,
        colors: { field: '#501c22', outer: '#641a24', letter: '#dedde1' },
    }, 'Above the Madison Square Garden sign, the burgundy border meets three rows of red tile. The black edging is absent.'),
];
