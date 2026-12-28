import type { Design } from '../design.ts';
import { laterTilework, study, subwayPhoto } from '../study.ts';

const penn: Design = {
    style: 'ind', tablet: 'indPenn', background: 'penn', palette: 3,
    text: '34TH STREET', line2: 'PENN. STATION', layout: 'subtitle',
    colors: { field: '#481615', rim: '#612528', outer: '#0e1010', letter: '#dad6c9' },
    wear: .23, grout: '#b29b88', gloss: .68,
};

const garden: Design = {
    style: 'ind', tablet: 'indGardenLeft', background: 'pennPassage', palette: 3,
    text: 'MADISON SQUARE', line2: 'GARDEN', layout: 'equal',
    colors: { field: '#5a1f15', rim: '#68251b', outer: '#130e0c', letter: '#e5dac6' },
    wear: .20, grout: '#d5bea7', gloss: .36,
};

export const pennStation = [
    study('A28', '34 St – Penn Station', ['d1', '34th_Street_Penn_Station_Mosaic_Tile.jpg'], penn,
        'The glass 34 and STREET stand twelve rows high. A second, black border surrounds the older red tiles.',
        laterTilework),
    study('A28', '34 St · Across the tracks', ['e6', '34_Street_IND_wall_vc.jpg'], {
        ...penn, background: 'pennLights', gloss: .55, wear: .19, grout: '#d6b7a1',
        colors: { ...penn.colors, field: '#782927', rim: '#802627', letter: '#f3ead7' },
    }, 'The tubes meet over the name tablet. The little numbers to either side follow the black edge of the stripe.',
    laterTilework),
    study('A28', '34 St · Penn in 1999', subwayPhoto(692), {
        ...penn, tablet: 'indPennEarly', background: 'pennEarly', wear: .37, gloss: .47,
        colors: { field: '#501c22', outer: '#641a24', letter: '#dedde1' },
    }, 'Above the Madison Square Garden sign, the burgundy border meets three rows of red tile. The black edging is absent.'),
    study('A28', '34 St · 34 in 1999', subwayPhoto(693), {
        style: 'ind', tablet: 'indNumber', background: 'pennRed', text: '34', palette: 3,
        colors: { field: '#12131b', letter: '#e8e4ed' }, grout: '#8a868b', wear: .43, gloss: .22,
    }, 'A metal conduit runs across the top row of red tile. The foot of the 4 flares at the bottom.'),
    study('A28', '34 St · 34 in 2007', subwayPhoto(67548), {
        style: 'ind', tablet: 'indPennNumber', background: 'pennClaret', text: '34', palette: 3,
        colors: { field: '#121014', letter: '#e7e4d5' }, grout: '#b6ada4', wear: .19, gloss: .56,
    }, 'Black edges enclose two rows of dark red tile. The 3 now has flatter ends and the 4 has a straight foot.',
    laterTilework),
    study('A28', '34 St · Madison Square Garden left', ['f1', '34_Street_IND_MSG_vc.jpg'], garden,
        'The two halves of the arrow meet the word GARDEN. The point turns left on this panel.',
        laterTilework),
    study('A28', '34 St · Madison Square Garden right', ['c0', 'Madison_Square_Garden_Directional_Mosaic_Tile.jpg'], {
        ...garden, tablet: 'indGardenRight', colors: { ...garden.colors, field: '#4c201e', letter: '#efe4ce' },
    }, 'Look for the square tail on the left. Two borders surround the white lettering, five pieces high.',
    laterTilework),
    study('A28', '34 St · 33 Street exit', ['bd', '33rd_Street_Directional_Mosaic.jpg'], {
        style: 'ind', tablet: 'indPennRight', text: '33RD ST.', background: 'pennPassage', palette: 3,
        wear: .24, grout: '#b59d86',
        colors: { field: '#59221d', outer: '#0a0b0b', letter: '#e7d9be' }, gloss: .39,
    }, 'A smaller RD sits above a line of seven white pieces. The arrow fills a separate row beneath the street.',
    laterTilework),
];
