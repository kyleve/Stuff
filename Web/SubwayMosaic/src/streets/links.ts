import { observation } from './archive/places.ts';
import { readLighting } from '../rendering/lighting.ts';
import { angles, mounts, validateStreets, type CameraAngle, type NewYorkFace, type SecondSanFrancisco, type StreetArtwork } from './corner.ts';
import { visibleStreet } from './draft.ts';
import { boroughs, type Borough } from './new-york/styles.ts';
import { scott, streetEras, type Era, type Surface } from './street.ts';

function streetFields(sign: StreetArtwork) {
    const { city, wear, lighting } = sign;
    const first = 'first' in sign ? sign.first : sign;
    const fields = new URLSearchParams({ v: '4', city, era: first.era, name: first.name });
    if ('block' in first) {
        fields.set('block', first.block);
        fields.set('arrow', first.arrow);
    } else if (first.era === 'borough') fields.set('borough', first.borough);
    else if ('district' in first && first.district !== undefined) fields.set('district', first.district);
    if ('second' in sign) {
        const { second } = sign;
        fields.set('corner', sign.mount);
        fields.set('angle', sign.angle);
        fields.set('cross', second.name);
        fields.set('crossEra', second.era);
        if ('block' in second) {
            fields.set('crossBlock', second.block);
            fields.set('crossArrow', second.arrow);
        } else if (second.era === 'borough') fields.set('crossBorough', second.borough);
        else if (second.era === 'modern' && second.district !== undefined) fields.set('crossDistrict', second.district);
    } else if (sign.era === 'humpback') fields.set('cross', sign.cross);
    fields.set('wear', String(wear));
    if (sign.flat || sign.view) fields.set('view', sign.flat ? 'flat' : 'model');
    if (lighting) fields.set('env', lighting);
    return fields;
}

export function streetLink(sign: StreetArtwork, base: string, photo?: string) {
    const url = new URL(base);
    const fields = streetFields(visibleStreet(sign));
    if (photo) fields.set('photo', photo);
    url.hash = fields.toString();
    return url.href;
}

function newYork(name: string, era: string | null, borough: string | null, district: string | null): NewYorkFace | undefined {
    switch (era) {
        case 'humpback': return { name, era };
        case 'borough':
            if (!borough || !Object.hasOwn(boroughs, borough)) return;
            return { name, era, borough: borough as Borough };
        case 'modern': return district === null ? { name, era } : { name, era, district };
    }
}

function sanFrancisco(name: string, era: string | null, block: string | null, arrow: string | null, follow?: Era): SecondSanFrancisco | undefined {
    if (!era || block === null || (arrow !== 'left' && arrow !== 'right')) return;
    if ((era === 'blue' || (era === 'same' && follow === 'blue')) && (block || arrow !== 'right')) return;
    if (era === 'same' && follow) return { name, era, block, arrow };
    if (Object.hasOwn(streetEras, era)) return { name, era: era as Era, block, arrow };
}

function readDesign(fields: URLSearchParams, name: string, surface: Surface): StreetArtwork | undefined {
    const city = fields.get('city'), era = fields.get('era');
    const mount = fields.get('corner'), angle = fields.get('angle') as CameraAngle | null;
    const cross = fields.get('cross') ?? '', crossEra = fields.get('crossEra');
    if (city === 'sf') {
        const first = sanFrancisco(name, era, fields.get('block'), fields.get('arrow'));
        if (!first || first.era === 'same') return;
        if (mount === null) return { ...surface, city, ...first };
        if (!Object.hasOwn(mounts.sf, mount) || !angle || !Object.hasOwn(angles, angle)) return;
        const second = sanFrancisco(cross, crossEra, fields.get('crossBlock'), fields.get('crossArrow'), first.era);
        if (second) return { ...surface, city, first, second, angle, mount: mount as keyof typeof mounts.sf };
    } else if (city === 'nyc') {
        const first = newYork(name, era, fields.get('borough'), fields.get('district'));
        if (!first) return;
        if (mount === null) return first.era === 'humpback' ? { ...surface, city, ...first, cross } : { ...surface, city, ...first };
        if (!Object.hasOwn(mounts.nyc, mount) || !angle || !Object.hasOwn(angles, angle)) return;
        const second = crossEra === 'same' ? { name: cross, era: crossEra } as const
            : newYork(cross, crossEra, fields.get('crossBorough'), fields.get('crossDistrict'));
        if (second) return { ...surface, city, first, second, angle, mount: mount as keyof typeof mounts.nyc };
    }
}

export function readStreet(hash: string) {
    return readStreetLink(hash)?.design;
}

export function readStreetLink(hash: string) {
    const fields = new URLSearchParams(hash.replace(/^#/, ''));
    const name = fields.get('name'), view = fields.get('view'), lighting = readLighting(fields);
    if (fields.get('v') !== '4' || !name || (view !== null && view !== 'flat' && view !== 'model') || lighting === null) return;
    // The first flat Scott links predate weathering.
    const wear = fields.get('wear') ?? (fields.get('city') === 'sf' && !fields.has('corner') ? String(scott.wear) : '');
    if (!/^(?:0(?:\.\d{1,2})?|1)$/.test(wear)) return;
    const surface: Surface = { kind: 'street', wear: Number(wear) };
    if (lighting) surface.lighting = lighting;
    if (view === 'flat') surface.flat = true;
    if (view === 'model') surface.view = view;
    const sign = readDesign(fields, name, surface);
    if (!sign || validateStreets(sign)) return;
    // The writer also defines which keys a given plate can use. Reject
    // hidden options such as a borough attached to a modern district.
    const allowed = streetFields(sign);
    for (const key of fields.keys()) {
        if ((key !== 'photo' && !allowed.has(key)) || fields.getAll(key).length !== 1) return;
    }
    // Source keys can disappear as the collection is corrected. The
    // shared artwork remains self-contained, even without that photograph.
    const id = fields.get('photo');
    return { design: sign, photo: id ? observation(sign.city, id)?.photo : undefined };
}
