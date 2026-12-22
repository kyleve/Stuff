import { readLighting, type Lighting } from '../rendering/lighting.ts';

export const streetEras = {
    blue: '1921 · Blue enamel',
    embossed: '1946 · Raised enamel',
    highway: '1950s · Highway Gothic',
    aluminum: '1970s · Aluminum',
    modern: '2012 · Mixed case',
};
export type Era = keyof typeof streetEras;

export interface StreetSign {
    kind: 'street';
    era: Era;
    name: string;
    block: string;
    arrow: 'left' | 'right';
    wear: number;
    lighting?: Lighting;
    flat?: true;
    view?: 'model';
}

const corner = 'https://opensfhistory.org/Display/wnp28.2826.jpg';
const guide = 'https://www.fogcitytype.com/stories/sf-street-sign-field-guide';

export const scott: StreetSign = {
    kind: 'street', era: 'embossed', name: 'Scott', block: '1400', arrow: 'right', wear: .28,
};

function example(name: string, era: Era, block: string, arrow: StreetSign['arrow'], source = guide) {
    return { name, source, design: { ...scott, name, era, block, arrow } };
}

export const streets = [
    { name: 'Scott', source: corner, design: scott },
    example('O’Farrell', 'embossed', '2000', 'right', corner),
    example('Parker', 'embossed', '100', 'right'),
    example('Euclid', 'embossed', '500', 'right'),
    example('Coso Ave', 'blue', '', 'right', 'https://opensfhistory.org/Display/wnp27.1201.jpg'),
    example('Octavia', 'highway', '3200', 'left'),
    example('Castro', 'aluminum', '500', 'right'),
    example('Hickory', 'modern', '500', 'left'),
];

export function validateStreet(sign: StreetSign) {
    if (!sign.name.trim()) return 'Enter a street name.';
    if (sign.name.length > 24 || /[^a-zA-Z0-9 .’'&-]/.test(sign.name)) return 'Use up to 24 letters, numbers, spaces or . ’ & -';
    if (sign.era !== 'blue' && (sign.block.length > 5 || /[^0-9]/.test(sign.block))) {
        return 'Use up to five digits for the block or leave it blank.';
    }
    if (sign.wear < 0 || sign.wear > 1 || !Number.isFinite(sign.wear)) return 'Use a wear value between 0 and 100%.';
}

// Keep later block details in the draft when visiting the blue era, but
// never include an invisible house number in a shared design.
export function visibleStreet(sign: StreetSign): StreetSign {
    return sign.era === 'blue' ? { ...sign, block: '', arrow: 'right' } : sign;
}

export function streetLink(sign: StreetSign, base: string) {
    const url = new URL(base);
    const { era, name, block, arrow, wear, lighting } = visibleStreet(sign);
    const fields = new URLSearchParams({ v: '4', city: 'sf', era, name, block, arrow, wear: String(wear) });
    if (sign.flat || sign.view) fields.set('view', sign.flat ? 'flat' : 'model');
    if (lighting) fields.set('env', lighting);
    url.hash = fields.toString();
    return url.href;
}

export function readStreet(hash: string): StreetSign | undefined {
    const fields = new URLSearchParams(hash.replace(/^#/, ''));
    const keys = ['v', 'city', 'era', 'name', 'block', 'arrow', 'view', 'wear', 'env'];
    for (const key of fields.keys()) {
        if (!keys.includes(key) || fields.getAll(key).length !== 1) return;
    }
    const era = fields.get('era') as Era | null;
    if (fields.get('v') !== '4' || fields.get('city') !== 'sf' || !era || !Object.hasOwn(streetEras, era)) return;
    const name = fields.get('name'), block = fields.get('block'), arrow = fields.get('arrow');
    if (!name || block === null || (arrow !== 'left' && arrow !== 'right')) return;
    if (era === 'blue' && (block || arrow !== 'right')) return;
    const view = fields.get('view'), lighting = readLighting(fields);
    if ((view !== null && view !== 'flat' && view !== 'model') || lighting === null) return;
    // The first flat Scott links predate weathering.
    const wear = fields.get('wear') ?? String(scott.wear);
    if (!/^(?:0(?:\.\d{1,2})?|1)$/.test(wear)) return;
    const sign: StreetSign = { kind: 'street', era, name, block, arrow, wear: Number(wear) };
    if (lighting) sign.lighting = lighting;
    if (view === 'flat') sign.flat = true;
    if (view === 'model') sign.view = view;
    return validateStreet(sign) ? undefined : sign;
}
