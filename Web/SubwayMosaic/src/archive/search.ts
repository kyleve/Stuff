import { indFrame } from '../mosaic/ind/frames.ts';
import { searchTerms, type Entry } from '../editor/catalog.ts';

export function stationWords(text: string) {
    return searchTerms(text).split(' ');
}

// Expand the index, keeping both forms so partial queries such as
// Jackson Heigh and Jackson Ht both find Jackson Heights.
const variants = [
    ['st', 'street'], ['sq', 'square'], ['av', 'ave', 'avenue'], ['blvd', 'boulevard'],
    ['hts', 'heights'], ['rd', 'road'], ['pkwy', 'parkway'], ['pk', 'park'],
    ['pl', 'place'], ['ctr', 'center'], ['jct', 'junction'], ['bch', 'beach'],
];

export function stationTerms(text: string) {
    const terms = new Set(stationWords(text));
    for (const forms of variants) {
        if (forms.some(word => terms.has(word))) {
            for (const form of forms) terms.add(form);
        }
    }
    return [...terms];
}

// The 53 in 7 Av · 53 St locates the station. The 137 in the title
// of a 135 St exit is a destination. Index numbers on the station
// tablet itself even when the current name omits one, as at Dyckman.
export function stationAlias({ name, design }: Entry) {
    if ('kind' in design) return name;
    // A complete arrow panel names a destination, sometimes another
    // borough. The library can find that text. The station and wall
    // indexes only need the location before the separator in the title.
    const frame = indFrame(design.tablet);
    if (frame && 'arrow' in frame) return name.split(' · ')[0];
    const description = design.directions?.length ? searchTerms(name).replace(/\b\d+\b/g, '') : name;
    return [description, design.text, design.line2].join(' ');
}

export function matchesStation(terms: string[], words: string[]) {
    return words.every(word => terms.some(term => /^\d+$/.test(word) ? word === term : term.startsWith(word)));
}
