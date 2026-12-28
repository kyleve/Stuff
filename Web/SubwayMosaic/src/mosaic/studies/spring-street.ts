import { laterTilework, study, subwayPhoto } from '../study.ts';
import { exit, ind } from './ind.ts';

const original = ind('springSouth', 'SPRING ST.', {
    tablet: 'indSpring', grout: '#73695e', gloss: .61, wear: .17, light: .25,
    colors: { field: '#0a0b23', letter: '#b6ab9e', outer: '#233b76' },
});

const uptown = ind('springUptown', 'UPTOWN TRAINS', {
    tablet: 'indUnderpassRight', wear: .16, gloss: .5, light: .24, grout: '#7b7572',
    colors: { field: '#03092f', letter: '#d4d0bf' },
});

export const springStreet = [
    study('A33', 'Spring St · South end · Original', ['df', 'Spring_Street_Station_Mosaic_Tile_002.jpg'], original,
        'Three rows of white glass follow the curves of the S. Count fourteen pieces down the I. The blue frame is lighter than the field.'),
    study('A33', 'Spring St · North end · Replacement', ['37', 'Spring_Street_Station_Mosaic_Tile_006.jpg'], ind('springNorth', 'SPRING ST.', {
        tablet: 'indSpringNorth', wear: .1, gloss: .51, light: .39, grout: '#414856',
        colors: { field: '#3f506f', letter: '#cec9c5', outer: '#171b35' },
    }), 'At the former Prince Street exit the frame is darker than the field. Eleven pieces make up the height of the I. Only the diagonal of the N turns away from the grid.', laterTilework),
    study('A33', 'Spring St · Downtown in 2018', ['08', 'Spring_St_IND_td_(2018-11-07)_09.jpg'], ind('springCharlton', 'SPRING ST.', {
        tablet: 'indSpringAngled', wear: .14, gloss: .52, light: .24, grout: '#433c38',
        colors: { field: '#263b72', letter: '#e1d7bd', outer: '#060a2d' },
    }), 'Two rows of glass turn with the leg of the R. The dark rim has thirty pieces across the top. A black conduit bends into the blue band on the right.', laterTilework),
    study('A33', 'Spring St · Vandam in 2007', subwayPhoto(73011), {
        ...original, background: 'springVandam', ...exit('VANDAM', 'right'), exitTiles: 'vandam',
        wear: .22, grout: '#766862', gloss: .63, light: .33,
        colors: { field: '#181b34', outer: '#2e307e', letter: '#aaa6a3' },
    }, 'White squares interrupt the blue band twice. They also replace three letters on the left and the point of the Vandam Street arrow. Edit the plaque or choose a complete arrow to restore them.'),
    study('A33', 'Spring St · Right arrow in 1999', subwayPhoto(755), {
        ...original, background: 'springRight', ...exit('SPRING', 'right'),
        wear: .21, grout: '#c2b9b2', gloss: .42, light: .41,
        colors: { field: '#221c34', outer: '#283274', letter: '#d6cecb' },
    }, 'Five white squares separate the small SPRING on the left from the name tablet. The arrow below points right. The brightest reflections sit on the upper rim.'),
    study('A33', 'Spring St · Gate in 2009', subwayPhoto(99850), {
        ...original, background: 'springGate', ...exit('SPRING', 'left'),
        wear: .21, grout: '#625e54', gloss: .53, light: .27,
        colors: { field: '#0b182e', outer: '#122c6d', letter: '#a7a59f' },
    }, 'Three white tiles separate the tablet and the plaque beside the gate. The arrow points left. A taller crop reveals the threshold and the round holes in the stone base.'),
    study('A33', 'Spring St · Uptown trains', ['c0', 'Spring_St_IND_td_(2018-11-15)_19_-_Uptown_Trains.jpg'], uptown,
        'On the downtown platform, this arrow points right toward the stairs under the tracks. Twelve wall tiles span the opening. The SPRING plaque sits directly above it.'),
    study('A33', 'Spring St · Downtown trains', ['6a', 'Spring_St_IND_td_(2018-11-15)_28_-_Downtown_Trains.jpg'], ind('springDowntown', 'DOWNTOWN TRAINS', {
        tablet: 'indUnderpassLeft', wear: .17, gloss: .49, light: .28, grout: '#84745f',
        colors: { field: '#01062b', letter: '#d8d3bf' },
    }), 'Across the tracks, the name of the destination needs two more squares. The arrow points left and the blue band stops above the last letter of SPRING.'),
    study('A33', 'Spring St · Twin lights', ['03', 'Spring_St_IND_td_(2018-11-05)_03.jpg'], {
        ...original, background: 'springPairs', ...exit('SPRING', 'left'),
        wear: .19, grout: '#655a4b', gloss: .6, light: .3,
        colors: { field: '#070c2c', outer: '#0e2578', letter: '#d9d1bb' },
    }, 'A pair of lamps on either side of the arch casts diagonal reflections across the blue band. A third streak of light crosses the middle of the tablet and continues onto the white wall.'),
    study('A33', 'Spring St · Platform underpass', ['6a', 'Spring_St_IND_td_(2018-11-15)_17_-_Underpass.jpg'], { ...uptown, fullPlatform: true },
        'The divided bench stands in front of the iron railing. Edit Plaque lettering to change the street name across the platform or turn off Full platform view to frame the destination.'),
];
