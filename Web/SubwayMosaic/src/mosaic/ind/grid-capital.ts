import type { Point, Polygon } from '../../rendering/geometry.ts';
import { gridLetter } from '../ind.ts';
import { compactLetter } from './compact-letters.ts';
import { cutSquares } from './grid.ts';

export interface Letter {
    width: number;
    face: Polygon[];
}

export function fit({ width, face }: Letter, from: number, height: number): Letter {
    const span = Math.round(width * height / from);
    if (height === from && width === span) return { width, face };
    return { width: span, face: face.map(p => p.map(([x, y]): Point => [x * span / width, y * height / from])) };
}

function otherOutline(key: string, height: number) {
    const compact = compactLetter(key, 'grid');
    return compact ? fit(compact, 5, height) : gridLetter(key, height);
}

export function gridCapital(key: string, outline: Letter | undefined, from: number, height: number) {
    const { width, face } = outline ? fit(outline, from, height) : otherOutline(key, height);
    const pieces: Polygon[] = [];
    // Fit the outline before cutting. A smaller subtitle still shares
    // its joints with the field. Snap narrow strips in the resized
    // lettering back to the nearest course.
    const measured = outline && height === from;
    for (const shape of face) cutSquares(shape, (tile, area) => {
        if (area > (measured ? .052 : .112)) pieces.push(tile);
    }, measured ? .03 : .21);
    return { width, face: pieces };
}
