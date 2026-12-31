import { streetStyle } from '../streets/street.ts';
import { describeStreets, renameStreet, validateStreets } from '../streets/corner.ts';
import { backgroundFor, hasFullPlatform, plaqueText } from '../mosaic/walls/catalog.ts';
import { isMuseumWall } from '../mosaic/walls/museum-catalog.ts';
import { nameMatch, searchTerms } from '../archive/search.ts';
import { exampleStops } from '../archive/mappings.ts';
import { routes } from '../mosaic/stations.ts';
import { histories, lostCollections } from '../mosaic/history.ts';
import { openingStops } from '../mosaic/opening.ts';
import { independentExits, indFrame, pairedCaptions } from '../mosaic/ind/frames.ts';
import { canarsieArrow, isHistoricTablet, trackPanelFrame, lettering, maxLength, styles, type Design } from '../mosaic/design.ts';
import { balanceLines } from '../mosaic/lines.ts';
import { systems, systemFor, allFamilies, bayStyle, examplesFor, familyKeys } from '../signs/agencies.ts';
import { validateBay } from '../signs/bay/bay-links.ts';
import { validateSign } from '../signs/sign-links.ts';
import { families, placements, rowTypes, type Artwork } from '../signs/signs.ts';

function platformSign(tablet: string | undefined) {
    return tablet === 'pillar' || tablet === 'viaduct' || tablet === 'serifEnamel' || tablet === 'enamel'
        || tablet === 'stencil' || tablet === 'painted';
}

function description(design: Artwork) {
    if (!('kind' in design)) {
        if (design.tablet === 'pillar') return 'Stacked enamel plate';
        if (design.tablet === 'columbiaVine') return 'Book and lamp';
        if (design.tablet === 'caravel') return 'Cast fans';
        if (design.tablet === 'columbusVine') return '59 St rosettes';
        if (design.tablet === 'springVine') return 'Copper rosettes';
        if (design.tablet === 'springTile') return 'Blue tile frame';
        if (design.tablet === 'wallVine') return 'Gold diamonds';
        if (design.tablet === 'indChelsea') return 'Gold glass';
        if (design.tablet === 'princeStop') return 'Small wedge';
        if (design.tablet === 'sheridan') return 'Two-tone glass';
        if (design.tablet === 'canal') return 'Stepped panels';
        if (design.tablet === 'canalBraid') return 'Braided panels';
        const frame = indFrame(design.tablet);
        switch (frame?.form) {
            case 'guide': return 'Concourse arrow';
            case 'passage': return 'Platform arrow';
            case 'newtown': return 'Newtown tablet';
            case 'penn': return 'Penn Station tablet';
            case 'crosstown': return 'Crosstown tablet';
            case 'museum': return 'Museum tablet';
            case 'downtown': return 'Lower Manhattan tablet';
            case 'transfer':
                if (independentExits(frame)) return design.line2 ? 'Paired street exits' : 'Street exit';
                if (frame.setting === 'underpass') return 'Underpass arrow';
                if (frame.setting === 'inline') return 'Inline arrow';
                return frame.setting === 'street' ? 'Street exit' : 'Mezzanine arrow';
            case 'stair': return 'Stairway arrow';
            case 'ribbon': return 'Mixed-case ribbon';
            case 'lower': return 'Lower level tablet';
            case 'band': return 'Inlaid band';
            case 'marker': return 'Trackside plaque';
            case 'squares': return 'IND tile caption';
        }
        if (trackPanelFrame(design.tablet)) return 'Trackside frieze';
        if (design.tablet === 'enamel' || design.tablet === 'serifEnamel') return 'Enamel plate';
        if (design.tablet === 'stencil') return 'Stencil';
        if (design.tablet === 'painted') return 'Painted pier';
        if (design.tablet === 'inlaidArrow' || design.tablet === 'inlaidSerif') return 'Inlaid arrow';
        return styles[design.style].title;
    }
    if (design.kind === 'street') return 'second' in design ? 'Intersection' : streetStyle(design);
    if (design.kind === 'bay') return bayStyle(design.style).title;
    if (design.kind === 'station') return placements[design.placement];
    if (design.kind === 'wayfinding') return [...new Set(design.rows.map(row => rowTypes[row.type]))].join(' · ');
    return families[design.kind];
}

function wording(design: Artwork) {
    if (!('kind' in design)) return [design.text, design.line2, plaqueText(backgroundFor(design)), ...(design.directions?.map(item => item.text) ?? [])];
    switch (design.kind) {
        case 'street': return [...describeStreets(design), 'Streets', design.city];
        case 'bay': return [design.name, design.line, design.detail, design.option];
        case 'wayfinding': return design.rows.flatMap(row => [row.text, row.routes, ...row.routes]);
        case 'station': return [design.name, design.detail, design.routes, ...design.routes];
        default: return [design.name, design.left, design.right];
    }
}

const entries = familyKeys.flatMap(family => examplesFor(family).map(example => {
    const { name, design } = example;
    const system = systemFor(family);
    const detail = description(design);
    const terms = searchTerms([name, systems[system], allFamilies[family], detail, ...wording(design)].join(' '));
    // Adding an example or rearranging the collection must not shift a saved favorite.
    const note = example.note ?? (family === 'mosaic' ? histories[name] : undefined);
    const stop = example.stop ?? exampleStops[family]?.[name];
    return { ...example, stop, note, family, system, detail, terms, id: family + '/' + name };
}));

type Example = (typeof entries)[number];
export type Entry = Example & { topics: string[] };

export type Collection = {
    name: string;
    note: string;
    includes: (entry: Example) => boolean;
    sequence?: string[];
    history?: boolean;
};

export const collections: Collection[] = [
    {
        name: 'Powell Street',
        note: 'San Francisco · Compare Muni’s red boarding wall with BART’s platform stripe, lightbox and 1973 sign.',
        includes: item => ['metro', 'stripe', 'lightbox'].includes(item.family) && item.name.startsWith('Powell'),
    },
    {
        name: 'Montgomery Street',
        note: 'San Francisco · The same station name appears on a blue Muni wall and a burgundy BART stripe.',
        includes: item => ['metro', 'stripe', 'lightbox'].includes(item.family) && item.name.startsWith('Montgomery'),
    },
    {
        name: '72 St · Broadway',
        note: 'Upper West Side · 1 2 3 · The historic wall had no name tablet. The lettering is an adaptation.',
        includes: item => item.stop === '123',
    },
    {
        name: 'Bleecker Street',
        note: 'NoHo · Compare the double line of the early tablet with the modern entrance sign.',
        includes: item => item.stop === '637',
    },
    {
        name: 'Grand Central',
        note: 'Midtown · From the street entrance to the transfer to the 7 train.',
        includes: item => item.name.startsWith('Grand Central'),
    },
    {
        name: 'Times Square',
        note: 'Midtown · The station name in tile, on a column and on a modern platform board.',
        includes: item => item.name.startsWith('Times Sq'),
    },
    {
        name: 'West 4 St · Washington Square',
        note: 'Compare the green bands on the two levels and the enamel number between the tracks.',
        history: true,
        includes: item => item.stop === 'A32' || item.stop === 'D20',
    },
    {
        name: 'Spring St · Sixth Avenue',
        note: 'C E · Compare the name tablets at both ends and the arrows above the underpass.',
        history: true,
        includes: item => item.stop === 'A33',
    },
    {
        name: 'Canal St · Sixth Avenue',
        note: 'A C E · Look for the blue frame on white tile and the black frame between the express tracks.',
        history: true,
        includes: item => item.stop === 'A34',
    },
    {
        name: 'Chambers St · World Trade Center',
        note: 'A C E · Compare the CHAMBERS lettering with the old H and M signs on the E platform.',
        history: true,
        includes: item => item.stop === 'A36' || item.stop === 'E01',
    },
    {
        name: 'Fulton St · Broadway–Nassau',
        note: 'A C · Compare the original pair of names with FULTON ST and FULTON on the Manhattan platform.',
        history: true,
        includes: item => item.stop === 'A38',
    },
    {
        name: 'Fulton St · Crosstown',
        note: 'G · Compare the green name tablets, exit arrows and short captions at Fulton St in Brooklyn.',
        history: true,
        includes: item => item.stop === 'G36',
    },
    {
        name: 'High St · Brooklyn Bridge',
        note: 'A C · Compare HIGH on the track wall with the blue arrows to Fulton and Adams Streets in the mezzanine.',
        history: true,
        includes: item => item.stop === 'A40',
    },
    {
        name: 'Jay St · MetroTech',
        note: 'A C F · Compare the old blue band and shutter with the rebuilt track walls.',
        history: true,
        includes: item => item.stop === 'A41' && !('kind' in item.design),
    },
    {
        name: '34 St · Penn Station',
        note: 'Eighth Avenue · Compare the two name tablets, the little 34s and the arrows to Madison Square Garden.',
        history: true,
        includes: item => item.stop === 'A28',
    },
    {
        name: '81 St · Natural History',
        note: 'Follow the name from street level to the upper and lower platforms.',
        history: true,
        includes: item => item.stop === 'A21',
    },
    {
        name: '137 St · Broadway',
        note: 'Manhattanville · Compare the early shield and the City College relief.',
        includes: item => item.name.startsWith('137 St'),
    },
    {
        name: 'Columbus Circle',
        note: 'Manhattan · Follow the glass lettering from the green 59 plaque to the ship reliefs. Compare the cast tablet and modern entrance sign.',
        includes: item => item.name.includes('Columbus Circle'),
    },
    {
        name: 'Prince Street',
        note: 'SoHo · Find the single ivory period over the bench. Compare both mosaics with the street entrance.',
        includes: item => item.name.startsWith('Prince St'),
    },
];

// The same pass through the mezzanines appears in the library
// and on the map, including both walls of a single passage.
function mezzanine({ design }: Example) {
    const frame = !('kind' in design) && indFrame(design.tablet);
    return !!frame && frame.form === 'transfer' && frame.setting !== 'underpass';
}

export const series: Collection[] = [
    {
        name: 'Original 28',
        note: '1904 IRT · City Hall to 145 St in route order. The designs interpret photos from different decades.',
        sequence: openingStops,
        includes: item => item.family === 'mosaic' && openingStops.includes(item.name),
    },
    ...routes.map(({ name, note, entries }) => ({
        name, note, sequence: entries.map(entry => entry.name), history: true,
        includes: (item: Example) => item.family === 'mosaic' && entries.some(entry => entry.name === item.name),
    })),
    {
        name: 'IND mezzanines',
        note: 'Follow the arrows to the platforms and street exits in Queens and Brooklyn. Compare the two walls on the Court Square ramp.',
        history: true, sequence: entries.filter(mezzanine).map(entry => entry.name),
        includes: mezzanine,
    },
    ...lostCollections.map(({ name, note, names }) => ({
        name, note, sequence: names, history: true,
        includes: (entry: Example) => entry.family === 'mosaic' && names.includes(entry.name),
    })),
    {
        name: 'Historic tilework',
        note: 'New York · Explore the original 72 St panel, an editable adaptation and the raised ceramics of the early IRT.',
        includes: ({ design }) => !('kind' in design) && (isHistoricTablet(design.tablet) || design.background === 'stockade')
            && !platformSign(design.tablet),
    },
    {
        name: 'Early IRT',
        note: 'New York · Look closely at the borders framing the letters on these early subway tablets.',
        includes: ({ design }) => !('kind' in design) && design.style === 'irt'
            && !platformSign(design.tablet)
            && design.tablet !== 'inlaidArrow' && design.tablet !== 'inlaidSerif',
    },
    {
        name: 'Dual Contracts',
        note: 'New York · Flared serifs and contrasting bands of small, individually cut tiles.',
        includes: ({ design }) => !('kind' in design) && design.style === 'dual',
    },
    {
        name: 'IND color bands',
        note: 'New York · Compare the changing border colors around a grid of square tiles.',
        includes: ({ design }) => !('kind' in design) && design.style === 'ind',
    },
    {
        name: 'Four Muni displays',
        note: 'San Francisco · From the Boeing rollsign to Breda LCD and color displays and the Siemens LED matrix.',
        includes: item => item.family === 'lrv',
    },
    {
        name: 'BART in the 1970s',
        note: 'Bay Area · The original suspended signs used widely spaced capitals on a dark face.',
        includes: ({ design }) => 'kind' in design && design.kind === 'bay' && design.style === 'bart-classic',
    },
    {
        name: 'Commuter rail',
        note: 'New York · Compare LIRR and Metro-North station names, line colors and direction boards.',
        includes: item => item.family === 'lirr' || item.family === 'north',
    },
];

export const catalog = entries.map(entry => {
    const names = collections.filter(group => group.includes(entry)).map(group => group.name);
    const topics = series.filter(group => group.includes(entry)).map(group => searchTerms(group.name));
    const terms = entry.terms + ' ' + searchTerms(names.join(' '));
    return { ...entry, terms, topics };
});

export function matches(entry: Entry, terms: string[], platform?: { name: string; borough: string }) {
    if (!terms[0]) return true;
    // A theme can contain a number without naming that street. Allow
    // "Original 28" to find the route and "28" to find the single stop.
    const query = terms.join(' ');
    const text = [entry.terms, platform && searchTerms(platform.name),
        ...entry.topics.filter(topic => query.includes(topic))].join(' ');
    // Keep High St visible while typing High Str. Expand street
    // abbreviations only within the name, so Avenue M cannot match
    // the Av in Cypress Av together with the M in MTA.
    return terms.every(term => /^\d+$/.test(term)
        ? text.split(' ').includes(term) : text.includes(term) || entry.topics.some(topic => topic.includes(term))
            || term.length >= 3 && platform?.borough.toLowerCase().startsWith(term))
        || !!nameMatch(entry.name, terms) || !!platform && !!nameMatch(platform.name, terms);
}

export function hasFeature({ design }: Entry, feature: string) {
    if (!feature) return true;
    if ('kind' in design) return false;
    switch (feature) {
        case 'wide': return hasFullPlatform(backgroundFor(design));
        case 'plaque': return !!plaqueText(backgroundFor(design));
        case 'paired': return !!design.line2 && !pairedCaptions(indFrame(design.tablet));
        case 'art': {
            // For Want of a Nail, Carrying On and Oculus are part of the
            // wall itself, independent of the editable Artwork layer.
            const wall = backgroundFor(design);
            return !!design.motif || isMuseumWall(wall) || wall === 'princeBench' || wall === 'churchEyes';
        }
        case 'arrows': {
            const frame = indFrame(design.tablet);
            return !!design.directions?.length || canarsieArrow(design.tablet) || !!frame && 'arrow' in frame
                || design.tablet === 'inlaidArrow' || design.tablet === 'inlaidSerif';
        }
        default: return false;
    }
}

// Only the primary label changes. Keep station-specific hardware, arrows,
// route discs and finishes, and never truncate a name to force a fit.
export function previewLettering(text: string) {
    const name = text.trim();
    const input = lettering(name, maxLength * 2);
    // One keystroke can update hundreds of cards. Measure a given frame
    // once for this name, without sharing the stations' colors or exits.
    const splits = new Map<string, [string, string]>();
    function split(design: Design) {
        const key = [design.style, design.tablet, design.ordinals, design.layout].join('/');
        let lines = splits.get(key);
        if (!lines) {
            lines = balanceLines(input.text, design, design.layout);
            splits.set(key, lines);
        }
        return lines;
    }
    return function preview(design: Artwork): Artwork | undefined {
        if (!name) return design;
        if (!('kind' in design)) {
            if (input.error) return;
            if (independentExits(indFrame(design.tablet))) {
                return input.text.length <= maxLength ? { ...design, text: input.text } : undefined;
            }
            const wrap = input.text.length > maxLength || (design.line2 && input.text.includes(' '));
            const [first, second] = wrap ? split(design) : [input.text, ''];
            return {
                ...design, tablet: design.tablet === 'panel' ? 'broadway' : design.tablet,
                text: first, line2: second || undefined, layout: second ? design.layout ?? 'equal' : undefined,
            };
        }
        if (design.kind === 'street') {
            const sample = renameStreet(design, name);
            return validateStreets(sample) ? undefined : sample;
        }
        if (design.kind === 'bay') {
            const sample = { ...design, name };
            return validateBay(sample) ? undefined : sample;
        }
        const sample = design.kind === 'wayfinding'
            ? { ...design, rows: design.rows.map((row, i) => i === 0 ? { ...row, text: name } : row) }
            : { ...design, name };
        return validateSign(sample) ? undefined : sample;
    };
}
