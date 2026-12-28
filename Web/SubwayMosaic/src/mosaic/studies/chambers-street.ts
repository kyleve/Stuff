import { laterTilework, study, subwayPhoto } from '../study.ts';
import { ind } from './ind.ts';

export const chambersStreet = [
    study('A36', 'Chambers St · Platform lights', ['90', 'Chambers_Street_Station_003.jpg'], ind('chambersLights', 'CHAMBERS', {
        tablet: 'indChambers', wear: .1, light: .3, gloss: .61, grout: '#786e69',
        colors: { field: '#413539', letter: '#e2d5c7' },
    }), 'Eight black squares start halfway across the white tile above. Choose Full platform and compare the H here with the lower crossbar over the opening to the left.', laterTilework),
    study('A36', 'Chambers St · Red reflection', ['f5', 'R179_C_Train_011.jpg'], ind('chambersStep', 'CHAMBERS', {
        tablet: 'indChambers', wear: .13, light: .31, gloss: .66, grout: '#776367',
        colors: { field: '#3c3532', letter: '#c4c2bc' },
    }), 'The bottom edge of the purple band steps down over the A. Its top follows four squares later. A streak of red picks out the metal post beside the S.', laterTilework),
    study('A36', 'Chambers St · Ten cars in 1998', subwayPhoto(747), ind('chambersTen', 'CHAMBERS', {
        tablet: 'indChambers', wear: .03, light: .28, gloss: .75, grout: '#cbc0c8',
        colors: { field: '#220f18', letter: '#fff8f3' },
    }), 'A tilted 10 hangs above the new tile in December 1998. The pale joints between purple squares are still conspicuous.', laterTilework),
];
