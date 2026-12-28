import { laterTilework, study, subwayPhoto } from '../study.ts';
import { ind } from './ind.ts';

export const canalStreet = [
    study('A34', 'Canal St · Blue frame', ['ad', 'Canal_Street_Mosaic_Tile_001.jpg'], ind('canalBlue', 'CANAL ST.', {
        tablet: 'indCanal', wear: .11, gloss: .53, light: .29, grout: '#817566',
        colors: { field: '#2b2a31', outer: '#303644', letter: '#ded3aa' },
    }), 'A white row separates the stripe from the frame. The opening of the C is just three squares high.', laterTilework),
    study('A34', 'Canal St · Between the tracks', ['1e', 'IND_Eighth_Canal_Street_Mosaic_Name_Tablet.jpg'], ind('canalExpress', 'CANAL ST.', {
        tablet: 'indCanalTrack', wear: .24, gloss: .68, light: .27, grout: '#888489',
        colors: { field: '#0c1029', outer: '#070506', letter: '#f0e6d8' },
    }), 'Between the express tracks, the black edge of the blue stripe continues across the top of the name. The opening of the C is one piece taller.', laterTilework),
    study('A34', 'Canal St · Uptown', subwayPhoto(122210), ind('canalUptown', 'UPTOWN', {
        tablet: 'indCanal', wear: .13, gloss: .51, light: .3, grout: '#b9b5ad',
        colors: { field: '#171221', outer: '#161326', letter: '#e3d7c5' },
    }), 'The six capitals fit on 90 columns of glass. The W alone takes sixteen columns, with two narrow points halfway up the letter.', laterTilework),
    study('A34', 'Canal St · Step in 1999', subwayPhoto(742), ind('canalStep', 'CANAL', {
        tablet: 'indCanalCaption', wear: .05, gloss: .77, light: .26, grout: '#cec3c6',
        colors: { field: '#201423', letter: '#fffbf3' },
    }), 'Five small capitals sit below the step. The bottom of the blue band drops four squares before the top. On the full platform, every third name sits over a dark opening.', laterTilework),
];
