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
        colors: { field: '#171221', outer: '#161326', letter: '#efe3d0' },
    }), 'The six capitals fit on 90 columns of glass. The W alone takes sixteen. Choose Full platform to see the indicator and the beams above the name.', laterTilework),
    study('A34', 'Canal St · Step in 1999', subwayPhoto(742), ind('canalStep', 'CANAL', {
        tablet: 'indCanalCaption', wear: .05, gloss: .77, light: .26, grout: '#cec3c6',
        colors: { field: '#201423', letter: '#fffbf3' },
    }), 'Five small capitals sit below the step. The bottom of the blue band drops four squares before the top. On the full platform, every third name sits over a dark opening.', laterTilework),
    study('A34', 'Canal St · Two layers in 2013', subwayPhoto(140376), ind('canalLayers', 'CANAL', {
        tablet: 'indCanalCaption', wear: .18, gloss: .7, light: .31, grout: '#797471',
        colors: { field: '#292627', letter: '#d2cfc8' },
    }), 'Between two small CANAL signs, three heavier letters from the older wall show through one course lower. Edit the name to see its last three squares in the opening.', laterTilework),
    study('A34', 'Canal St · Open joint in 2011', subwayPhoto(119031), ind('canalSeam', 'CANAL', {
        tablet: 'indCanalCaption', wear: .25, gloss: .71, light: .33, grout: '#8e847d',
        colors: { field: '#2d2929', letter: '#e1e0dd' },
    }), 'Here the exposed blue runs two full courses deep. The old N sits at the left edge of the gap, with a dark stain to the right of the L.', laterTilework),
    study('A34', 'Canal St · Striped board in 2007', subwayPhoto(78009), ind('canalStriped', 'CANAL ST.', {
        tablet: 'indCanalTrack', wear: .23, gloss: .64, light: .28, grout: '#7c7266',
        colors: { field: '#342b41', outer: '#140f17', letter: '#e9dcc1' },
    }), 'Four white courses fit above this tablet. Below it, red and white stripes run past the tile onto the concrete piers.', laterTilework),
];
