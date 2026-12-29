import { namesFirst, stationWords } from './search.ts';
import { stopByCode } from './index.ts';
import { catalog, hasFeature, matches, previewLettering, type Collection, type Entry } from '../editor/catalog.ts';
import type { Artwork } from '../signs/signs.ts';

interface Selection {
    family: string;
    group?: Collection;
    query: string;
    route: string;
    feature: string;
    mode: string;
    lettering: string;
    stars?: ReadonlySet<string>;
}

export function selectDesigns({ family, group, query, route, feature, mode, lettering, stars }: Selection) {
    const terms = stationWords(query);
    const choices: { entry: Entry; design: Artwork }[] = [];
    let skipped = 0;
    let flatUnavailable = false;
    const candidates = catalog.filter(entry =>
        (family === 'all' || family === entry.system || family === entry.family)
        && (!stars || stars.has(entry.id))
        && (!group || group.includes(entry)));
    // A collection can cross networks or cover only closed stations.
    // Offer the services that actually stop at these platforms.
    const available = new Set(candidates.flatMap(entry => entry.stop ? stopByCode.get(entry.stop)?.routes ?? [] : []));
    const matchesQuery = candidates.filter(entry => {
        const platform = entry.stop ? stopByCode.get(entry.stop) : undefined;
        return (!available.has(route) || platform?.routes.includes(route))
            && hasFeature(entry, feature) && matches(entry, terms, platform);
    });
    const sequence = group?.sequence;
    const filtered = sequence
        ? matchesQuery.sort((a, b) => sequence.indexOf(a.name) - sequence.indexOf(b.name))
        : namesFirst(matchesQuery, terms);
    const preview = previewLettering(lettering);
    const hasAdaptation = lettering && filtered.some(({ design }) =>
        !('kind' in design) && design.tablet === 'broadway');
    for (const entry of filtered) {
        // A favorite or search can return just the original panel. Let it
        // take lettering too, but avoid two identical previews together.
        if (hasAdaptation && !('kind' in entry.design) && entry.design.tablet === 'panel') continue;
        if (mode === 'flat' && (entry.system !== 'mta' && entry.system !== 'sf' || entry.family === 'mosaic')) {
            flatUnavailable = true;
            continue;
        }
        const design = preview(entry.design);
        if (design) choices.push({ entry, design });
        else skipped++;
    }
    return { choices, skipped, flatUnavailable, available };
}
