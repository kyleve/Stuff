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
    study('E01', 'World Trade Center · H and M in 1971', subwayPhoto(5673), ind('hudsonTerminal', 'H AND M', {
        tablet: 'indHudson', wear: .14, light: .3, gloss: .47, grout: '#aa969a',
        colors: { field: '#664f4c', letter: '#e2ddd1' },
    }), 'Three black tiles name the Hudson and Manhattan Railroad. AND fits on one square. Choose Full platform to see the yellow recess and the CHMBRS plates on the columns.'),
    study('E01', 'World Trade Center · H and M in 1997', subwayPhoto(759), ind('hudsonPrune', 'H AND M', {
        tablet: 'indHudson', wear: .24, light: .32, gloss: .56, grout: '#a48d83',
        colors: { field: '#282a32', letter: '#fff6e8' },
    }), 'One name is still legible beside the black pipe. Paint covers the neighbors twenty squares away in each direction.'),
    study('E01', 'World Trade Center · Retiling in 1998', subwayPhoto(761), ind('hudsonRetile', 'H AND M', {
        tablet: 'indHudson', wear: .28, light: .31, gloss: .58, grout: '#493c43',
        colors: { field: '#120d18', letter: '#e7e1e4' },
    }), 'New blue-purple tile meets the original prune band. The utility box sits just left of the name here so you can edit the H it hides in the photograph.'),
    study('E01', 'World Trade Center · St Pauls Church in 1998', subwayPhoto(760), ind('churchWire', 'ST PAULS CHURCH', {
        tablet: 'indChurchLeft', wear: .08, light: .31, gloss: .62, grout: '#bbafb1',
        colors: { field: '#28182a', letter: '#e8e1da', outer: '#201827' },
    }), 'The arrow points left in the corridor next to the E platform. A silver conduit crosses the wall above it. Look for a red patch beside the sign.'),
    study('E01', 'World Trade Center · St Pauls Church in 1999', subwayPhoto(813), ind('churchEyes', 'ST PAULS CHURCH', {
        tablet: 'indChurchLeft', wear: .08, light: .34, gloss: .55, grout: '#786576',
        colors: { field: '#1d1426', letter: '#dfd7ce', outer: '#21162a' },
    }), 'Two eyes flank the same arrow seven months later. The eyes here are original studies of Oculus by Kristin Jones and Andrew Ginzel.'),
];
