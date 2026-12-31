import type { Photo } from './archive/places.ts';
import { sanFranciscoFace, scottCorner, villageCorner, type CameraAngle, type mounts, type NewYorkFace, type SecondSanFrancisco, type StreetArtwork } from './corner.ts';
import type { Borough, NewYorkStyle } from './new-york/styles.ts';
import { cornelia, surfaceOf, type SanFranciscoFace, type Surface } from './street.ts';

// A temporarily empty heading must survive a switch to green. The public
// artwork only carries the fields visible in the selected layout and era.
interface NewYorkFields {
    name: string;
    treatment: 'green' | 'district';
    district: string;
    borough: Borough;
}

type NewYorkDraft = NewYorkFields & { era: NewYorkStyle['era'] };
export type StreetDraft = Surface & {
    layout: 'single' | 'intersection';
    angle: CameraAngle;
    photo?: Pick<Photo, 'id' | 'date'>;
} & (
    | { city: 'nyc'; mount: keyof typeof mounts.nyc; first: NewYorkDraft; second: NewYorkFields & { era: NewYorkStyle['era'] | 'same' } }
    | { city: 'sf'; mount: keyof typeof mounts.sf; first: SanFranciscoFace; second: SecondSanFrancisco }
);

function fields(face: NewYorkFace): NewYorkDraft {
    return {
        name: face.name, era: face.era, borough: face.era === 'borough' ? face.borough : 'manhattan',
        district: face.era === 'modern' && face.district !== undefined ? face.district : cornelia.district,
        treatment: face.era === 'modern' && face.district === undefined ? 'green' : 'district',
    };
}

export function streetDraft(design: StreetArtwork | StreetDraft): StreetDraft {
    if ('layout' in design && design.layout) return design;
    if ('second' in design) {
        if (design.city === 'sf') return {
            ...design, layout: 'intersection', first: sanFranciscoFace(design.first), second: sanFranciscoFace(design.second),
        };
        const { first, second } = design;
        return {
            ...design, layout: 'intersection', first: fields(first),
            second: second.era === 'same' ? { ...fields(first), ...second } : fields(second),
        };
    }
    const single = { layout: 'single', angle: 'balanced' } as const;
    if (design.city === 'sf') {
        const first = sanFranciscoFace(design);
        const farrell = scottCorner.second;
        const second = first.name === farrell.name ? { ...scottCorner.first, era: 'same' as const } : { ...farrell };
        return { ...surfaceOf(design), ...single, city: design.city, mount: 'cap', first, second };
    }
    const first = fields(design);
    const bleecker = villageCorner.second;
    const name = design.era === 'humpback' ? design.cross : design.name === bleecker.name ? cornelia.name : bleecker.name;
    return {
        ...single, ...surfaceOf(design), city: design.city,
        first, mount: 'bands',
        second: { ...first, name, era: 'same' },
    };
}

function visibleFace({ name, era, treatment, district, borough }: NewYorkDraft): NewYorkFace {
    switch (era) {
        case 'humpback': return { name, era };
        case 'borough': return { name, era, borough };
        case 'modern': return treatment === 'green' ? { name, era } : { name, era, district };
    }
}

function omitBlock<T extends SecondSanFrancisco>(face: T): T {
    return { ...face, block: '', arrow: 'right' };
}

export function visibleStreet(design: StreetDraft | StreetArtwork): StreetArtwork {
    const draft = streetDraft(design);
    if (draft.city === 'sf') {
        const { first, second, layout, mount, angle, city } = draft;
        const surface = { ...surfaceOf(draft), city };
        const street = first.era === 'blue' ? omitBlock(first) : first;
        if (layout === 'single') return { ...surface, ...street };
        const era = second.era === 'same' ? first.era : second.era;
        return { ...surface, mount, angle, first: street, second: era === 'blue' ? omitBlock(second) : second };
    }
    const { first, second, layout, mount, angle, city } = draft;
    const surface = { ...surfaceOf(draft), city };
    const street = visibleFace(first);
    if (layout === 'single') {
        return street.era === 'humpback' ? { ...surface, ...street, cross: second.name } : { ...surface, ...street };
    }
    const other = second.era === 'same' ? { name: second.name, era: second.era } as const
        : visibleFace({ ...second, era: second.era });
    return { ...surface, mount, angle, first: street, second: other };
}
