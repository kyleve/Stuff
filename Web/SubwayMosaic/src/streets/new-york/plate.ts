import type { Plate } from '../plates.ts';
import { districtHeading, enamelLine, roadLine } from './lettering.ts';
import type { Borough, NewYorkPlate } from './styles.ts';

const white = '#f8f7ef', black = '#15191d', blue = '#164889';
const gold = ['#f6b619', black] as const;
const colors: Record<Borough, readonly [ground: string, ink: string]> = {
    manhattan: gold, staten: gold, bronx: [blue, white], brooklyn: [black, white], queens: [white, blue],
};

// The bracket side is square. The two free corners and the shoulders of
// the raised crest are part of the steel outline as well as the artwork.
const crest: ([number, number] | [number, number, number, number, number, number])[] = [
    [0, 5.7], [2.8, 5.7], [4.5, 5.7, 5.33, 4.9, 5.9, 3.05],
    [6.53, .99, 7.77, 0, 12, 0], [16.23, 0, 17.47, .99, 18.1, 3.05],
    [18.67, 4.9, 19.5, 5.7, 21.2, 5.7], [22.22, 5.7], [23.51, 5.7, 24, 6.32, 24, 7.43],
    [24, 11], [24, 12.08, 23.5, 12.75, 22.22, 12.75], [0, 12.75],
];

// The square end slots into the bracket. Reflect only the silhouette
// when the post is on the right, leaving the names readable.
export function crestProfile(left: boolean): typeof crest {
    if (!left) return crest;
    return crest.map(p => p.length === 2 ? [24 - p[0], p[1]] : [24 - p[0], p[1], 24 - p[2], p[3], 24 - p[4], p[5]]);
}

function humpback(name: string, cross: string, left: boolean): Plate {
    const path = crestProfile(left).map((p, i) => (!i ? 'M' : p.length === 2 ? 'L' : 'C') + p.join(' ')).join('') + 'Z';
    return {
        x: 0, y: 0, width: 24, height: 12.75, radius: 0, bracketTop: 5.7,
        face: `<path d="${path}" fill="#101333"/><g fill="#fff9e9" fill-rule="evenodd">` +
            enamelLine(cross, 12, 1.92, 10.88, 2.09) + enamelLine(name, left ? 11.76 : 12.24, 7.36, 21.22, 3.72) + '</g>',
    };
}

// Keep the typed name intact. Only the painted suffix changes, as in
// Metropolitan Av on one line and Metropolitan over Avenue on two.
const suffixes = [
    ['St', 'Street'], ['Av', 'Avenue', 'Ave'], ['Blvd', 'Boulevard'], ['Pl', 'Place'],
    ['Rd', 'Road'], ['Ln', 'Lane'], ['Ct', 'Court'], ['Dr', 'Drive'], ['Sq', 'Square'],
    ['Pkwy', 'Parkway'], ['Ter', 'Terrace', 'Terr'], ['Cir', 'Circle'], ['Hwy', 'Highway'],
    ['Way', 'Way'], ['Walk', 'Walk'], ['Slip', 'Slip'], ['Loop', 'Loop'], ['Plaza', 'Plaza'],
];

function splitType(text: string) {
    const i = text.lastIndexOf(' ');
    const type = text.slice(i + 1).replace(/\.$/, '').toLowerCase();
    const match = i > 0 && suffixes.find(words => words.some(word => word.toLowerCase() === type));
    if (!match) return { name: text, suffix: '', full: '' };
    return { name: text.slice(0, i), suffix: match[0], full: match[1] };
}

function blade(width: number, ground: string, ink: string, lettering: string): Plate {
    return {
        x: 0, y: 0, width, height: 9, radius: .06,
        face: `<rect width="${width}" height="9" fill="${ground}"/><g color="${ink}" fill="${ink}">${lettering}</g>`,
    };
}

function coded(text: string, borough: Borough) {
    const [ground, ink] = colors[borough];
    const { name, suffix, full } = splitType(text);
    const two = suffix && name.length >= 9;
    const width = name.length <= 4 ? 24 : name.length <= 6 ? 30 : name.length > 12 ? 42 : 36;
    const words = two
        ? roadLine(name.toUpperCase(), width, 1.05, 4.1, 'borough') +
            roadLine(full.toUpperCase(), width, 5.63, 2.24, 'borough')
        : roadLine(name.toUpperCase(), width, 1.52, 5.96, 'borough', { suffix: suffix.toUpperCase() });
    return blade(width, ground, ink, `<path d="M0 0h${width}v.36H0ZM0 9h${width}v-.36H0Z"/>` + words);
}

// The city drawings use standard 9 inch blanks in 6 inch length steps.
// District lettering leaves room for the 1½ inch nonreflective strip.
// See NYC DOT SG-124 and SG-200 in the app guide.
function modern(text: string, district?: string) {
    const { name, suffix, full } = splitType(text);
    const n = name.length;
    const numeric = /^(?:[EWNS]\.? )?\d+(?:st|nd|rd|th)?$/i.test(name);
    const two = suffix && !numeric && (n >= 9 || n === 8 && suffix.length > (district ? 2 : 3));
    const short = n < 5 || n === 5 && suffix.length <= 2;
    const medium = n <= 6 || n === 7 && suffix.length <= 2 || !suffix && n <= 8;
    const length = two ? (n <= 11 ? 30 : n <= 14 ? 36 : 42)
        : numeric || short ? 24 : medium ? 30 : n <= 15 ? 36 : 42;
    const width = Math.max(length, !district || district.length <= 30 ? 24 : district.length <= 40 ? 30 : district.length <= 47 ? 36 : 42);
    const left = Boolean(district) && !numeric && text.length > 4;
    const descender = /[gjpqy]/.test(name);
    let words;
    if (two) {
        const lower = district ? 1.75 : 2;
        const upper = district ? 3.63 : 4;
        const top = district ? 1.98 : 1;
        words = roadLine(name, width, top, upper, 'road', { wide: true, left }) +
            roadLine(full, width, 8.43 - lower, lower, 'road', { wide: true, left: left && !descender });
    } else if (district) {
        words = roadLine([name, suffix].filter(Boolean).join(' '), width, descender ? 2.38 : 2.75, 5, 'road', { left });
    } else {
        words = roadLine(name, width, descender ? 1.55 : 1.5, descender ? 5.5 : 6, 'road', { suffix });
    }
    const header = district ? 1.5 : 0;
    if (district) {
        words += `<rect width="${width}" height="${header}" fill="#141722"/>` +
            `<g fill-rule="evenodd">${districtHeading(district, width)}</g>`;
    }
    return { ...blade(width, district ? '#8b402f' : '#006745', white, words), nonReflectiveHeader: header };
}

export function newYorkPlate(sign: NewYorkPlate, left = false): Plate {
    const text = sign.name.trim().replace(/ +/g, ' ');
    switch (sign.era) {
        case 'humpback': return humpback(text, sign.cross.trim(), left);
        case 'borough': return coded(text, sign.borough);
        case 'modern': return modern(text, sign.district?.trim());
    }
}
