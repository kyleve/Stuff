import type { Design } from '../design.ts';
import { study } from '../study.ts';
import { exit } from './ind.ts';

// For Want of a Nail, MTA Arts & Design, 2000.
// https://www.mta.info/agency/arts-design/collection/for-want-of-a-nail
const art = { era: 'For Want of a Nail · 2000', designer: 'MTA Arts & Design Collaborative' };

const tablet: Design = {
    style: 'ind', tablet: 'indMuseum', background: 'museumKiwi',
    text: '81ST ST.-MUSEUM OF', line2: 'NATURAL HISTORY.', layout: 'equal',
    palette: 0, wear: .26, gloss: .51, grout: '#837969',
    colors: { field: '#101027', outer: '#09090c', letter: '#d1c2a7' },
    ...exit('81', 'right'),
};

const museum: Design = { ...tablet, background: 'museumBand', tablet: 'indMuseumGlass', ...exit('MUSEUM', 'left') };

export const naturalHistory = [
    study('A21', '81 St · Street exit', ['d7', '81st_Street-Museum_of_Natural_History_station_mosaic,_New_York_City,_November_2024.jpg'], tablet,
        'A raised ST and short underline sit beside the narrow 1. On the upper level a glass kiwi stands below the arrow to 81 Street.', art),
    study('A21', '81 St · Museum exit', ['5b', '81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg'], museum,
        'Look closely at the left arrow. Six small mosaic letters fill the gap between the black tiles at either end.'),
];
