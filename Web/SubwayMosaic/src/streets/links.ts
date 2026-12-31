import { readLighting } from '../rendering/lighting.ts';
import { boroughs, type Borough } from './new-york/styles.ts';
import { scott, streetEras, validateStreet, visibleStreet, type Era, type StreetSign } from './street.ts';

function streetFields(sign: StreetSign) {
    const { city, era, name, wear, lighting } = sign;
    const fields = new URLSearchParams({ v: '4', city, era, name });
    if (sign.city === 'sf') {
        fields.set('block', sign.block);
        fields.set('arrow', sign.arrow);
    } else if (sign.era === 'humpback') fields.set('cross', sign.cross);
    else if (sign.era === 'borough') fields.set('borough', sign.borough);
    else if (sign.district !== undefined) fields.set('district', sign.district);
    fields.set('wear', String(wear));
    if (sign.flat || sign.view) fields.set('view', sign.flat ? 'flat' : 'model');
    if (lighting) fields.set('env', lighting);
    return fields;
}

export function streetLink(sign: StreetSign, base: string) {
    const url = new URL(base);
    url.hash = streetFields(visibleStreet(sign)).toString();
    return url.href;
}

function readPlate(fields: URLSearchParams, name: string, wear: number): StreetSign | undefined {
    const era = fields.get('era'), city = fields.get('city');
    if (city === 'sf') {
        const block = fields.get('block'), arrow = fields.get('arrow');
        if (!era || !Object.hasOwn(streetEras, era) || block === null || (arrow !== 'left' && arrow !== 'right')) return;
        if (era === 'blue' && (block || arrow !== 'right')) return;
        return { kind: 'street', city, era: era as Era, name, block, arrow, wear };
    }
    if (city !== 'nyc') return;
    switch (era) {
        case 'humpback': return { kind: 'street', city, name, wear, era, cross: fields.get('cross') ?? '' };
        case 'borough': {
            const borough = fields.get('borough');
            if (!borough || !Object.hasOwn(boroughs, borough)) return;
            return { kind: 'street', city, name, wear, era, borough: borough as Borough };
        }
        case 'modern': {
            const district = fields.get('district');
            const plate = { kind: 'street', city, name, wear, era } as const;
            return district === null ? plate : { ...plate, district };
        }
    }
}

export function readStreet(hash: string): StreetSign | undefined {
    const fields = new URLSearchParams(hash.replace(/^#/, ''));
    const name = fields.get('name'), view = fields.get('view'), lighting = readLighting(fields);
    if (fields.get('v') !== '4' || !name || (view !== null && view !== 'flat' && view !== 'model') || lighting === null) return;
    // The first flat Scott links predate weathering.
    const wear = fields.get('wear') ?? (fields.get('city') === 'sf' ? String(scott.wear) : '');
    if (!/^(?:0(?:\.\d{1,2})?|1)$/.test(wear)) return;
    const sign = readPlate(fields, name, Number(wear));
    if (!sign || validateStreet(sign)) return;
    if (lighting) sign.lighting = lighting;
    if (view === 'flat') sign.flat = true;
    if (view === 'model') sign.view = view;
    // The writer also defines which keys a given plate can use. Reject
    // hidden options such as a borough attached to a modern district.
    const allowed = streetFields(sign);
    for (const key of fields.keys()) {
        if (!allowed.has(key) || fields.getAll(key).length !== 1) return;
    }
    return sign;
}
