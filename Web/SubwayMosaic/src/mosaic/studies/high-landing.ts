import type { Design } from '../design.ts';
import { study } from '../study.ts';

const fulton: Design = {
    style: 'ind', tablet: 'indHighExitLeft', text: 'FULTON ST.', background: 'highFultonLeft',
    palette: 1, wear: .16, gloss: .51, light: .29, grout: '#2f2825',
    colors: { field: '#1e1f3d', letter: '#c0b6ad' },
};

const exits: Design = {
    ...fulton, line2: 'ADAMS ST.', layout: 'equal', background: 'highExits', grout: '#302629',
    colors: { field: '#1e2040', letter: '#bbafa7' },
};

export const highLanding = [
    study('A40', 'High St · Street exits in 2009', {
        source: 'https://forgotten-ny.com/2012/03/high-street-station/',
        photoUrl: 'https://forgotten-ny.com/wp-content/uploads/2012/03/03.signs_.jpg',
    }, {
        ...exits, background: 'highExitsEarly', gloss: .36, light: .33, grout: '#807771',
        colors: { field: '#283c62', letter: '#e9e4dc' },
    }, 'The arrow under FULTON ST. points left. Under ADAMS ST. it points right. Look for the patch of black paint four rows below the gap.'),
    study('A40', 'High St · Street exits in 2019', ['8d', 'High_St_IND_td_(2019-07-04)_03.jpg'], exits,
        'One column of white tile separates the blue panels. A strip of light crosses both arrows. Choose Full platform view to follow fourteen rows of white tile down to the curb.'),
    study('A40', 'High St · Fulton St close-up', ['ce', 'High_St_IND_td_(2019-07-04)_05.jpg'], fulton,
        'The panel fills ten wall squares. Follow the joint through the center of each T and the two rows of thin glass in the arrow.'),
    study('A40', 'High St · Adams St close-up', ['8d', 'High_St_IND_td_(2019-07-04)_04.jpg'], {
        ...fulton, tablet: 'indHighExitRight', background: 'highAdamsRight', text: 'ADAMS ST.',
        colors: { field: '#1f1f3d', letter: '#c8c4c1' },
    }, 'This panel fills nine wall squares. The M occupies five pieces across and its middle strokes meet on the baseline.'),
    study('A40', 'High St · Fulton by Cranberry St', ['83', 'High_St_IND_td_(2019-08-23)_12.jpg'], {
        ...fulton, tablet: 'indCranberryExit', background: 'highCranberry', wear: .19, gloss: .43, light: .34, grout: '#302729',
        colors: { field: '#2d2e4b', letter: '#e5e3d8' },
    }, 'Above a peeling poster the left arrow fits into eight squares. Follow the first T down its stem. Here each white piece fills a whole column.'),
    study('A40', 'High St · Hotel St. George', ['28', 'High_St_IND_td_(2023-04-17)_05_-_Lower_Mezzanine.jpg'], {
        ...fulton, tablet: 'indHotelExit', background: 'highGeorge', wear: .24, gloss: .32, light: .34, grout: '#433c3e',
        colors: { field: '#352f44', letter: '#d8cbb5' },
    }, 'This FULTON ST. arrow points right under a bent red pipe. Look for the remains of the painted directions to the hotel on the white tile.'),
    study('A40', 'High St · Adams St bench', ['84', 'High_St_IND_td_(2019-07-04)_17.jpg'], {
        ...fulton, text: 'ADAMS ST.', tablet: 'indAdamsExit', background: 'highAdamsBench',
        light: .33, gloss: .45, wear: .19, grout: '#a09397', colors: { field: '#696f93', letter: '#ede7df' },
    }, 'Upstairs, the first A spans five columns of glass. Choose Full platform view to see the six-seat bench and the curved ironwork beside it.'),
];
