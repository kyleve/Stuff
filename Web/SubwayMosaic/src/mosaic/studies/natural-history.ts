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

const number: Design = {
    style: 'ind', tablet: 'indMuseumNumber', text: '81', palette: 0, wear: .2, gloss: .4,
    colors: { field: '#191517', letter: '#f4ead4' },
};

export const naturalHistory = [
    study('A21', '81 St · Street exit', ['d7', '81st_Street-Museum_of_Natural_History_station_mosaic,_New_York_City,_November_2024.jpg'], tablet,
        'A raised ST and short underline sit beside the narrow 1. On the upper level a glass kiwi stands below the arrow to 81 Street.', art),
    study('A21', '81 St · Museum exit', ['5b', '81st_Street_Museum_of_Natural_History_Mosaic_Tile_005.jpg'], museum,
        'Look closely at the left arrow. Six small mosaic letters fill the gap between the black tiles at either end.'),
    study('A21', '81 St · Lizard', ['8c', 'For_Want_of_a_Nail_155.jpg'], { ...number, background: 'museumLizard', light: .36 },
        'Two fired number tiles sit in the loop of a glass tail. Follow the yellow stripe from the eye around the 81.', art),
    study('A21', '81 St · Quail', ['42', 'For_Want_of_a_Nail_190.jpg'], { ...number, background: 'museumQuail', light: .43 },
        'A tiny black plume curls over the beak. Compare the small glass feathers with the large grey tiles of the silhouette behind them.', art),
    study('A21', '81 St · Salamanders', ['b6', 'Detall_de_Obra_d\'art_Parada_de_metro_del_Museu_Americà_d\'Història_Natural-4.jpg'], { ...number, background: 'museumSalamanders' },
        'Spot the two interlocking patterns below the blue band. Pale stripes cross the left back and amber spots follow the curve on the right.', art),
    study('A21', '81 St · Coelophysis', {
        source: 'https://www.amnh.org/explore/news-blogs/coelophysis-subway-display',
        photoUrl: 'https://www.amnh.org/var/ezflow_site/storage/images/media/amnh/images/coelophysis-cast/1995370-1-eng-US/coelophysis-cast_full_495.jpg',
    }, { ...number, background: 'museumCast' },
        'On the downtown platform, look just below 81. The long curl of the tail belongs to a bronze cast of Coelophysis bauri.', art),
];
