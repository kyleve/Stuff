import { laterTilework, study, subwayPhoto } from '../study.ts';
import { ind } from './ind.ts';

export const broadwayNassau = [
    study('A38', 'Broadway–Nassau · Train shadow in 1990', subwayPhoto(108105), ind('nassauAmber', 'BWAY', {
        tablet: 'indBroadwayNassau', line2: 'NASSAU', layout: 'equal', wear: .18, light: .33, gloss: .49, grout: '#977961',
        colors: { field: '#151316', letter: '#fbecd8' },
    }), 'The end of the C train leaves the B in shadow. Two pipes run under the lettering. The upper one is thicker and sits on a different set of brackets.'),
    study('A38', 'Broadway–Nassau · At the corner in 1999', subwayPhoto(733), ind('nassauReturn', 'BWAY', {
        tablet: 'indBroadwayEnd', line2: 'NASSAU', layout: 'equal', wear: .16, light: .34, gloss: .61, grout: '#917e86',
        colors: { field: '#15121a', letter: '#fff8f5' },
    }), 'The wall projects toward the track beside BWAY. Fifteen white tiles separate the Y and the N. Edit the two captions separately.'),
    study('A38', 'Broadway–Nassau · Long wall in 2009', subwayPhoto(98431), ind('nassauLong', 'BWAY', {
        tablet: 'indBroadwayNassau', line2: 'NASSAU', layout: 'equal', wear: .25, light: .29, gloss: .54, grout: '#857f77',
        colors: { field: '#14131a', letter: '#eae3ce' },
    }), 'On this straight stretch there are sixteen white squares on each side of NASSAU. Water marks reach above the bronze pipe.'),
    study('A38', 'Fulton St · Tail light in August 2010', subwayPhoto(114078), ind('fultonTail', 'FULTON', {
        tablet: 'indFulton', line2: 'ST', layout: 'equal', wear: .16, light: .32, gloss: .7, grout: '#9a8c82',
        colors: { field: '#150f18', letter: '#f7eeee' },
    }), 'The new name ends in ST on two separate black tiles. A C train’s tail light reflects between the names and catches the purple trim.', laterTilework),
    study('A38', 'Fulton St · New tiles in December 2010', subwayPhoto(116078), ind('fultonReturn', 'FULTON', {
        tablet: 'indFulton', wear: .14, light: .31, gloss: .58, grout: '#8d857f',
        colors: { field: '#17151e', letter: '#ede5d9' },
    }), 'Six tiles spell FULTON. Compare the name above the stripes with the one on the curve. Only half a white tile separates the upper name from the purple band.', laterTilework),
    study('A38', 'Fulton St · Yellow pipe in 2015', ['70', 'Fulton_St_wall_vc.jpg'], ind('fultonHook', 'FULTON', {
        tablet: 'indFulton', wear: .11, light: .32, gloss: .55, grout: '#6d605a',
        colors: { field: '#171417', letter: '#f3eada' },
    }), 'A narrow metal plate with a 6 projects from the wall. Count the bright yellow pipe brackets below the two names.', laterTilework),
    study('A38', 'Fulton St · Striped wall in 2019', ['cc', 'Fulton_Street_(49038688513).jpg'], ind('fultonRecess', 'FULTON', {
        tablet: 'indFulton', wear: .08, light: .34, gloss: .64, grout: '#9c8c7a',
        colors: { field: '#141218', letter: '#fff5ee' },
    }), 'The recess ends one white square before the middle F. Edit the middle name to change all five on the striped wall.', laterTilework),
    study('A38', 'Fulton St · Lilac band in 2024', ['1e', 'Fulton_Street_NYC_Subway_IND_8th_Avenue_Line_Tiles.jpg'], ind('fultonLilac', 'FULTON', {
        tablet: 'indFulton', wear: .06, light: .34, gloss: .48, grout: '#362c2a',
        colors: { field: '#0d0d0e', letter: '#fffefd' },
    }), 'Look for the raised O, the flared ends of the T and light bouncing off two rows of lilac tile.', laterTilework),
    study('A38', 'Fulton St · Wall bracket in 2025', ['3e', 'Fulton_Street_Station_January_2025_001.jpg'], ind('fultonBrace', 'FULTON', {
        tablet: 'indFulton', wear: .14, light: .31, gloss: .52, grout: '#7c746f',
        colors: { field: '#191619', letter: '#f6f1e9' },
    }), 'The short bracket sits below the space between two names. Full platform view reveals the yellow pipe beneath the iron one.', laterTilework),
];
