import type { View } from '../mosaic/layout.ts';
import { escapeText } from '../signs/bay/bay-art.ts';
import { enamelLetters } from './letters.ts';
import { newYorkPlate } from './new-york/plate.ts';
import type { StreetSign } from './street.ts';

export interface Plate extends View {
    radius: number;
    nonReflectiveHeader?: number;
    bracketTop?: number;
    face: string;
}

const ink = '#141514';

function highwayLetters(name: string, cx: number, cy: number, cap: number, max: number, mixed = false) {
    const source = name === name.toUpperCase() ? name.toLowerCase() : name;
    const text = mixed ? source.replace(/(^|[ ’'-])([a-z])/g, letter => letter.toUpperCase()) : name.toUpperCase();
    const width = Math.min(max, cap * text.length * (mixed ? .93 : 1.21));
    // Keep the local type large before setting the per-series width. At
    // plate scale WebKit can round the nominal cap height to whole pixels.
    return `<g transform="translate(${cx} ${cy}) scale(${cap / 100})">` +
        `<text y="${mixed ? 43 : 50}" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="142" ` +
        `font-weight="bold" letter-spacing="${mixed ? 19 : 23}" textLength="${100 * width / cap}" ` +
        `lengthAdjust="spacingAndGlyphs" fill="${ink}">${escapeText(text)}</text></g>`;
}

function blank(width: number, height: number, radius: number, artwork: string, modern: boolean) {
    const inset = height < 5 ? .24 : .29;
    const stroke = modern ? .15 : height < 5 ? .2 : .24;
    const corner = modern ? .21 : radius - inset;
    return `<rect width="${width}" height="${height}" rx="${radius}" fill="#fff"/>` +
        `<rect x="${inset}" y="${inset}" width="${width - 2 * inset}" height="${height - 2 * inset}" ` +
        `rx="${corner}" stroke="${ink}" stroke-width="${stroke}" fill="none"/>` + artwork;
}

// The 1946 name and block were stamped on separate blanks. Keep their
// positions in inches for the vector, both renderers and every crop.
export function platesFor(sign: StreetSign, left = false): Plate[] {
    if (sign.city === 'nyc') return [newYorkPlate(sign, left)];
    const { era, name, block } = sign;
    if (era === 'blue') {
        return [{
            x: 0, y: 0, width: 22, height: 5, radius: .17,
            face: '<rect width="22" height="5" rx=".17" fill="#111942"/>' +
                enamelLetters(name, 11, 2.5, 3, 19.4, '#fff', true, true),
        }];
    }
    const raised = era === 'embossed';
    const aluminum = era === 'aluminum' || era === 'modern';
    const width = aluminum ? 36 : 33, height = aluminum ? 8 : 7;
    const radius = aluminum ? .13 : .76;
    const lettering = raised ? enamelLetters(name, width / 2, height / 2, 4, 27, ink)
        : highwayLetters(name.trim(), width / 2, height / 2, aluminum ? 4.25 : 4, width - 5, era === 'modern');
    const plates = [{
        x: 0, y: block ? 4.7 : 0, width, height, radius,
        face: blank(width, height, radius, lettering, aluminum),
    }];
    if (block) {
        const left = sign.arrow === 'left';
        const cx = left ? 7.17 : 4.83;
        const digits = raised ? enamelLetters(block, cx, 2.25, 2.55, 7.1, ink, true)
            : highwayLetters(block, cx, 2.25, 2.5, 7.1);
        const arrow = '<path transform="' + (left ? 'translate(12 0) scale(-1 1)' : 'translate(0 0)') +
            '" d="M8.66 1.97H9.8V1.23L10.95 2.25L9.8 3.27V2.53H8.66Z" fill="#141514"/>';
        const radius = aluminum ? .12 : .55;
        plates.push({
            x: (width - 12) / 2, y: 0, width: 12, height: 4.5, radius,
            face: blank(12, 4.5, radius, digits + arrow, aluminum),
        });
    }
    return plates;
}
