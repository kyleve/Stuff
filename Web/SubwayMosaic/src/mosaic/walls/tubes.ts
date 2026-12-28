import type { WallContext } from './geometry.ts';

// Include a whole socket on either edge. The crop picks which bays
// to draw and never moves a joint or changes the length of a tube.
export function* tubeBays({ sign, crop, fixture }: WallContext) {
    if (fixture?.kind !== 'tubes') return;
    const { height, period, gap, radius, center, separation = 0 } = fixture;
    const top = sign.y - height;
    const first = Math.floor((crop.x - center - gap / 2) / period);
    for (let i = first; center + i * period - gap / 2 < crop.x + crop.width; i++) {
        yield { x: center + i * period, top, period, gap, radius, separation };
    }
}
