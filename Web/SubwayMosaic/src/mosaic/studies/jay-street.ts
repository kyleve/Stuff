import { laterTilework, study, subwayPhoto } from '../study.ts';
import { ind } from './ind.ts';

export const jayStreet = [
    study('A41', 'Jay St · Route selector', subwayPhoto(41032), ind('jaySelector', 'JAY', {
        tablet: 'indJay', wear: .22, gloss: .4, light: .27, grout: '#6c604f',
        colors: { field: '#15161a', letter: '#ece4d4' },
    }), 'A gray wrap covers each box. The orange F hangs below the longer cover, just to the right of the Y.'),
    study('A41', 'Jay St · Money train door', ['ab', 'Jay_money_train_door_jeh.JPG'], ind('jayDoor', 'JAY', {
        tablet: 'indJay', wear: .19, gloss: .55, light: .36, grout: '#928a7a',
        colors: { field: '#101116', letter: '#efefdd' },
    }), 'Look for JAY below the patch of bare mortar. A metal shutter fills the next stretch of wall on the Brooklyn-bound side.'),
    study('A41', 'Jay St · Warning stripes', ['c6', 'NYC,_Jay_St.jpg'], ind('jayStripes', 'JAY', {
        tablet: 'indJayRebuilt', wear: .09, gloss: .6, light: .34, grout: '#97837d',
        colors: { field: '#17131c', letter: '#fbf2e1' },
    }), 'A diagonal crosses three courses of tile. The black paint rises at the recess directly below the name.', laterTilework),
    study('A41', 'Jay St · Exposed pipes', ['ca', 'Jay_Street_MetroTech_td_12_-_IND.jpg'], ind('jayPipes', 'JAY', {
        tablet: 'indJayRebuilt', wear: .11, gloss: .65, light: .38, grout: '#a0988d',
        colors: { field: '#211b20', letter: '#fffbee' },
    }), 'On the Manhattan-bound F side the blue band stops at a pair of red pipes. Small patches of red and white continue along the steelwork.', laterTilework),
    study('A41', 'Jay St · Rebuilt caption', ['81', 'Jay_Street_Metrotech_Station_002.jpg'], ind('jayBlack', 'JAY', {
        tablet: 'indJayRebuilt', wear: .08, gloss: .59, light: .33, grout: '#a08d86',
        colors: { field: '#191417', letter: '#fffcf3' },
    }), 'Two white courses separate JAY from the recess. In the full view look for a signal diagram over the next name, two blue columns and a black base.', laterTilework),
];
