import type { Network, Platform } from '../network.ts';

type Track = Network['tracks'][number];

export interface Opacity {
    progress: number;
    tracks: Map<Track, number>;
    platforms: Map<Platform, number>;
}

// Use each item's on-screen opacity as its new starting point when a
// drag reverses. A removed line can still be fading from a previous year.
function changes<T>(from: Iterable<T>, to: Iterable<T>, previous?: Map<T, number>) {
    const keys = new Set(to);
    const start = new Map<T, number>(previous);
    for (const item of from) if (!start.has(item)) start.set(item, 1);
    for (const item of keys) {
        if (start.get(item) === 1) start.delete(item);
        else if (!start.has(item)) start.set(item, 0);
    }
    return (progress: number) => {
        const values = new Map<T, number>();
        for (const [key, value] of start) {
            const end = keys.has(key) ? 1 : 0;
            values.set(key, value + (end - value) * progress);
        }
        return values;
    };
}

export function transition(from: Network, to: Network, start: number, previous?: Opacity) {
    const tracks = changes(from.tracks, to.tracks, previous?.tracks);
    const platforms = changes(from.platforms.values(), to.platforms.values(), previous?.platforms);
    return (time: number): Opacity | undefined => {
        const t = Math.max(0, (time - start) / 235);
        if (t >= 1) return;
        const progress = t * (2 - t);
        return { progress, tracks: tracks(progress), platforms: platforms(progress) };
    };
}
