import { searchTerms, type Entry } from '../editor/catalog.ts';

// The feed mixes abbreviations and full names, even across platforms
// at one interchange. Normalize both sides before testing word prefixes.
const abbreviations: Record<string, string> = {
    square: 'sq', avenue: 'av', ave: 'av', boulevard: 'blvd', heights: 'hts',
    road: 'rd', parkway: 'pkwy', park: 'pk', place: 'pl', center: 'ctr',
    junction: 'jct', beach: 'bch',
};
export function stationWords(text: string) {
    return searchTerms(text).split(' ').map(word => Object.hasOwn(abbreviations, word) ? abbreviations[word] : word);
}

// Study titles can mention an exit on a different street. Keep words
// like Fort Washington and lower platform. Take street numbers from
// the stop and its inscription, including the old 200 at Dyckman.
export function stationAlias({ name, design }: Entry) {
    if ('kind' in design) return name;
    const description = searchTerms(name).replace(/\b\d+\b/g, '');
    return [description, design.text, design.line2].join(' ');
}

export function matchesStation(terms: string[], words: string[]) {
    return words.every(word => terms.some(term => /^\d+$/.test(word) ? word === term : term.startsWith(word)));
}
