import type { NewYorkStyle } from './new-york/styles.ts';
import { streetStyle, streetWords, surfaceOf, validateStreet, type NewYorkSign, type SanFranciscoFace, type StreetSign, type Surface } from './street.ts';

export const angles = { balanced: 'Balanced', first: 'Favor first', second: 'Favor second' };
export const mounts = {
    sf: { cap: 'Capped post', bands: 'Banded pole' },
    nyc: { bands: 'Galvanized pole', lamp: 'Black lamppost' },
};
export type CameraAngle = keyof typeof angles;
export type NewYorkFace = { name: string } & NewYorkStyle;
export type SecondNewYork = NewYorkFace | { name: string; era: 'same' };
export type SecondSanFrancisco = SanFranciscoFace | (Omit<SanFranciscoFace, 'era'> & { era: 'same' });

// Two directions on one support. A number plate belongs to its street.
// The other street supplies the crest even when only one face has one.
export type Intersection = Surface & { angle: CameraAngle } & (
    | { city: 'nyc'; mount: keyof typeof mounts.nyc; first: NewYorkFace; second: SecondNewYork }
    | { city: 'sf'; mount: keyof typeof mounts.sf; first: SanFranciscoFace; second: SecondSanFrancisco }
);
export type StreetArtwork = StreetSign | Intersection;

export function intersectionFaces(design: Intersection): [StreetSign, StreetSign] {
    if (design.city === 'sf') {
        const surface = { ...surfaceOf(design), city: design.city };
        const { first, second } = design;
        const era = second.era === 'same' ? first.era : second.era;
        return [{ ...surface, ...first }, { ...surface, ...second, era }];
    }
    const surface = { ...surfaceOf(design), city: design.city };
    const { first, second } = design;
    function face(style: NewYorkStyle, name: string, cross: string): NewYorkSign {
        return style.era === 'humpback' ? { ...surface, era: 'humpback', name, cross }
            : { ...surface, ...style, name };
    }
    return [
        face(first, first.name, second.name),
        face(second.era === 'same' ? first : second, second.name, first.name),
    ];
}

export function validateStreets(design: StreetArtwork) {
    if (!('second' in design)) return validateStreet(design);
    const [first, second] = intersectionFaces(design);
    if (!second.name.trim()) return 'Enter the cross street.';
    const problem = validateStreet(first);
    if (problem) return problem;
    const other = validateStreet(second);
    if (other) return 'Cross street — ' + other;
}

export function describeStreets(design: StreetArtwork) {
    if (!('second' in design)) return [streetStyle(design), ...streetWords(design)];
    return ['Intersection', ...intersectionFaces(design).flatMap(face => [streetStyle(face), ...streetWords(face)])];
}

export function streetName(design: StreetArtwork) {
    return 'first' in design ? design.first.name : design.name;
}

export function renameStreet(design: StreetArtwork, name: string): StreetArtwork {
    if (!('first' in design)) return { ...design, name };
    const copy = { ...design };
    copy.first = { ...copy.first, name };
    return copy;
}
