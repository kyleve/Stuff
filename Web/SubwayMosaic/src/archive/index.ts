import { catalog, searchTerms, series, type Entry } from '../editor/catalog.ts';
import { inventory, type SubwayStation } from './inventory.ts';
import { exampleStops } from './mappings.ts';

// Separated from MTA stop IDs so a vanished platform cannot inflate today's coverage.
// The dates mark passenger service, including the loop’s temporary return after Sandy.
export interface Stop extends SubwayStation {
    closed?: number;
}

function former(id: number, name: string, line: string, lat: number, lon: number, closed: number, year = 1904): Stop {
    return {
        id, complex: id, gtfs: name, name, division: 'IRT', line, routes: [],
        borough: 'Manhattan', lat, lon, structure: 'Subway', year, closed,
    };
}

export const stops: Stop[] = [
    ...inventory,
    former(-1, 'Old City Hall', 'Lexington Av', 40.7126, -74.0067, 1945),
    former(-2, 'Worth St', 'Lexington Av', 40.7155, -74.003, 1962),
    former(-3, '18 St', 'Lexington Av', 40.737, -73.989, 1948),
    former(-4, '91 St', 'Broadway - 7Av', 40.7914, -73.9741, 1959),
    former(-5, 'South Ferry (loop)', 'Broadway - 7Av', 40.7025, -74.0128, 2017, 1905),
];

// A design tradition describes the reference, not an attribution of a
// particular later replacement tablet to the architect of the original line.
function tradition({ design }: Entry) {
    if ('kind' in design) return { era: 'Modern signs', designer: 'Unimark / NYCTA' };
    if (design.tablet === 'stencil' || design.tablet === 'painted') return { era: 'Painted signs', designer: 'Unattributed' };
    if (design.tablet === 'inlaidArrow' || design.tablet === 'inlaidSerif') {
        return { era: 'Inlaid arrows', designer: 'Unattributed' };
    }
    if (design.tablet === 'viaduct' || design.tablet === 'enamel' || design.tablet === 'serifEnamel' || design.tablet === 'pillar') {
        return { era: 'Platform enamel', designer: 'Unattributed' };
    }
    if (design.tablet === 'indRibbon' || design.background === 'jamaicaPlatform' || design.background === 'jamaicaPassage') {
        return { era: 'Later tilework', designer: 'Unattributed' };
    }
    if (design.style === 'dual') return { era: 'Dual Contracts', designer: 'Squire Vickers' };
    if (design.style === 'ind') return { era: 'Independent Subway', designer: 'Squire Vickers' };
    return { era: 'Early IRT', designer: 'Heins & LaFarge' };
}

export const works = catalog.flatMap(entry => {
    const code = entry.stop ?? exampleStops[entry.family]?.[entry.name];
    if (!code) return [];
    return [{ entry, code, ...tradition(entry) }];
});

export type Work = (typeof works)[number];
const byStop = new Map<string, Work[]>();
for (const work of works) {
    const group = byStop.get(work.code) ?? [];
    group.push(work);
    byStop.set(work.code, group);
}
export const covered = new Set(byStop.keys());
const stationIds = (rows: Stop[]) => new Set(rows.map(s => s.id));
const modeled = stationIds(inventory.filter(s => covered.has(s.gtfs)));
export const coverage = { modeled: modeled.size, total: stationIds(inventory).size };
// The feed mixes abbreviations and full names, even across platforms
// at one interchange. Normalize both sides before testing word prefixes.
const abbreviations: Record<string, string> = {
    square: 'sq', avenue: 'av', ave: 'av', boulevard: 'blvd', heights: 'hts',
    road: 'rd', parkway: 'pkwy', park: 'pk', place: 'pl', center: 'ctr',
    junction: 'jct', beach: 'bch',
};
function wordsOf(text: string) {
    return searchTerms(text).split(' ').map(word => Object.hasOwn(abbreviations, word) ? abbreviations[word] : word);
}

const index = stops.map(stop => {
    const examples = byStop.get(stop.gtfs) ?? [];
    const terms = wordsOf([stop.name, stop.borough, stop.division, stop.line, ...examples.map(w => w.entry.name)].join(' '));
    return { stop, examples, terms };
}).sort((a, b) => a.stop.name.localeCompare(b.stop.name, 'en', { numeric: true }));

export interface Filters {
    query?: string;
    borough?: string;
    line?: string;
    route?: string;
    year?: string;
    era?: string;
    designer?: string;
    status?: string;
}

export const featured = series.filter(group => group.sequence).map(group => group.name);

export function fits(work: Work, f: Filters) {
    if (f.status && featured.includes(f.status) && !work.entry.topics.includes(searchTerms(f.status))) return false;
    return (!f.era || f.era === work.era) && (!f.designer || f.designer === work.designer);
}

export function findStops(f: Filters) {
    const words = wordsOf(f.query ?? '');
    return index.filter(({ stop, terms, examples }) => {
        if (f.status === 'Closed' && !stop.closed) return false;
        if (f.status === 'With designs' && !examples.length) return false;
        if (f.status === 'Still to model' && (stop.closed || modeled.has(stop.id))) return false;
        if (f.borough && stop.borough !== f.borough) return false;
        if (f.line && stop.line !== f.line) return false;
        if (f.route && !stop.routes.includes(f.route)) return false;
        if (f.year && stop.year !== Number(f.year)) return false;
        if ((f.era || f.designer || featured.includes(f.status ?? '')) && !examples.some(w => fits(w, f))) return false;
        return words.every(word => terms.some(term => /^\d+$/.test(word) ? word === term : term.startsWith(word)));
    }).map(({ stop }) => stop);
}

export function atStop(stop: Stop, filters: Filters) {
    return byStop.get(stop.gtfs)?.filter(work => fits(work, filters)) ?? [];
}
