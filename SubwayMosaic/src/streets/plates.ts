import { enamelLetters } from './letters.ts';
import type { StreetSign } from './street.ts';

export interface Plate {
    x: number;
    y: number;
    width: number;
    height: number;
    radius: number;
    face: string;
}

// All dimensions are inches. The 1946 street name and block number were
// stamped on separate blanks. Keep their relative sizes in a tight export.
export function platesFor(sign: StreetSign): Plate[] {
    const ink = '#141514';
    const name = enamelLetters(sign.name.trim(), 16.5, 3.5, 4, 27, ink);
    const plates = [{
        x: 0, y: sign.block ? 4.7 : 0, width: 33, height: 7, radius: .76,
        face: '<rect width="33" height="7" rx=".76" fill="#fff"/>' +
            '<rect x=".29" y=".29" width="32.42" height="6.42" rx=".5" stroke="#141514" stroke-width=".24" fill="none"/>' + name,
    }];
    if (sign.block) {
        const left = sign.arrow === 'left';
        const digits = enamelLetters(sign.block, left ? 7.17 : 4.83, 2.25, 2.55, 7.1, ink, true);
        const arrow = '<path transform="' + (left ? 'translate(12 0) scale(-1 1)' : 'translate(0 0)') +
            '" d="M8.66 1.97H9.8V1.23L10.95 2.25L9.8 3.27V2.53H8.66Z" fill="#141514"/>';
        plates.push({
            x: 10.5, y: 0, width: 12, height: 4.5, radius: .55,
            face: '<rect width="12" height="4.5" rx=".55" fill="#fff"/>' +
                '<rect x=".24" y=".24" width="11.52" height="4.02" rx=".36" stroke="#141514" stroke-width=".2" fill="none"/>' + digits + arrow,
        });
    }
    return plates;
}
