import { laterTilework, study } from '../study.ts';
import { ind } from './ind.ts';

const original = ind('springSouth', 'SPRING ST.', {
    tablet: 'indSpring', grout: '#73695e', gloss: .61, wear: .17, light: .25,
    colors: { field: '#0a0b23', letter: '#b6ab9e', outer: '#233b76' },
});

export const springStreet = [
    study('A33', 'Spring St · South end · Original', ['df', 'Spring_Street_Station_Mosaic_Tile_002.jpg'], original,
        'Three rows of white glass follow the curves of the S. Count fourteen pieces down the I. The blue frame is lighter than the field.'),
    study('A33', 'Spring St · North end · Replacement', ['37', 'Spring_Street_Station_Mosaic_Tile_006.jpg'], ind('springNorth', 'SPRING ST.', {
        tablet: 'indSpringNorth', wear: .096, gloss: .51, light: .39, grout: '#414856',
        colors: { field: '#3f506f', letter: '#cec9c5', outer: '#171b35' },
    }), 'At the former Prince Street exit the frame is darker than the field. Eleven pieces make up the height of the I. Only the diagonal of the N turns away from the grid.', laterTilework),
    study('A33', 'Spring St · Downtown in 2018', ['08', 'Spring_St_IND_td_(2018-11-07)_09.jpg'], ind('springCharlton', 'SPRING ST.', {
        tablet: 'indSpringAngled', wear: .14, gloss: .52, light: .24, grout: '#433c38',
        colors: { field: '#263b72', letter: '#e1d7bd', outer: '#060a2d' },
    }), 'Two rows of glass turn with the leg of the R. The dark rim has thirty pieces across the top. A black conduit bends into the blue band on the right.', laterTilework),
];
