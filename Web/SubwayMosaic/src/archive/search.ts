import { indFrame } from '../mosaic/ind/frames.ts';
import type { Entry } from '../editor/catalog.ts';

export function searchTerms(text: string) {
    return text.toLowerCase().normalize('NFD').replace(/\p{M}/gu, '')
        .replace(/(\d+)(?:st|nd|rd|th)\b/g, '$1').replace(/\bstreet\b/g, 'st')
        .replace(/['’]/g, '').replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
}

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

function spellings(term: string) {
    return variants.find(forms => forms.includes(term)) ?? [term];
}

export function stationTerms(text: string) {
    return [...new Set(stationWords(text).flatMap(spellings))];
}

// The 53 in 7 Av · 53 St locates the station. The 137 in the title
// of a 135 St exit is a destination. Index numbers on the station
// tablet itself even when the current name omits one, as at Dyckman.
export function stationAlias({ name, design }: Entry) {
    if ('kind' in design) return name;
    // A complete arrow panel names a destination, sometimes another
    // borough. The library can find that text. The station and wall
    // indexes already include the name of the stop.
    const frame = indFrame(design.tablet);
    if (frame && 'arrow' in frame) return '';
    const description = design.directions?.length ? searchTerms(name).replace(/\b\d+\b/g, '') : name;
    return [description, design.text, design.line2].join(' ');
}

// A title like Broadway · Name tablet belongs with the station
// Broadway, ahead of the longer name Broadway–Nassau.
export function nameMatch(name: string, words: string[]) {
    const title = stationWords(name.split(' · ', 1)[0]).map(spellings);
    if (title.length === words.length && words.every((word, i) => title[i].includes(word))) return 'exact';
    if (words.every((word, i) => title[i]?.some(term => matchesWord(term, word)))) return 'prefix';
}

// Search also indexes the descriptions and former names. Keep those
// results, but put High St ahead of 42 St · High inlay. For stops like
// Wall St, open the platform with artwork before the unmodeled one.
export function namesFirst<T extends { name: string }>(items: T[], words: string[], modeled?: (item: T) => boolean) {
    if (!words[0]) return items;
    const names: T[] = [], missing: T[] = [], prefixes: T[] = [], others: T[] = [];
    for (const item of items) {
        const match = nameMatch(item.name, words);
        if (match === 'prefix') prefixes.push(item);
        else if (!match) others.push(item);
        else if (modeled && !modeled(item)) missing.push(item);
        else names.push(item);
    }
    return [...names, ...missing, ...prefixes, ...others];
}

function matchesWord(term: string, word: string) {
    return /^\d+$/.test(word) ? word === term : term.startsWith(word);
}

export function matchesStation(terms: string[], words: string[]) {
    return words.every(word => terms.some(term => matchesWord(term, word)));
}
