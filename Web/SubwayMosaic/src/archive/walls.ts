import { backgroundFor } from '../mosaic/walls/catalog.ts';
import { stopByCode, works, type Stop } from './index.ts';
import { stationAlias, stationWords } from './search.ts';

type Platform = Pick<Stop, 'gtfs' | 'name' | 'routes'>;

// Build just the names and trains the editor needs. The full station
// inventory and its search index stay in the on-demand library.
export function wallIndex() {
    const walls: Record<string, { words: string[]; platforms: Platform[] }> = {};
    for (const { entry, code } of works) {
        if ('kind' in entry.design) continue;
        const id = backgroundFor(entry.design);
        if (id === 'plain') continue;
        const { gtfs, name, routes } = stopByCode.get(code)!;
        const wall = walls[id] ??= { words: [], platforms: [] };
        if (!wall.platforms.some(p => p.gtfs === gtfs)) wall.platforms.push({ gtfs, name, routes });
        wall.words.push(...stationWords(stationAlias(entry)));
    }
    return Object.fromEntries(Object.entries(walls).map(([id, { words, platforms }]) =>
        [id, { aliases: [...new Set(words)].join(' '), platforms }]));
}

export type WallIndex = ReturnType<typeof wallIndex>;
