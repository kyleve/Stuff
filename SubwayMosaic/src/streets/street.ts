export interface StreetSign {
    kind: 'street';
    era: 'embossed';
    name: string;
    block: string;
    arrow: 'left' | 'right';
    flat: true;
    view?: never;
}

export const streetEras = { embossed: '1946 · Raised enamel' };
const corner = 'https://opensfhistory.org/Display/wnp28.2826.jpg';

export const scott: StreetSign = {
    kind: 'street', era: 'embossed', name: 'Scott', block: '1400', arrow: 'right', flat: true,
};

export const streets = [
    { name: 'Scott', source: corner, design: scott },
    { name: 'O’Farrell', source: corner, design: { ...scott, name: 'O’Farrell', block: '2000' } },
];

export function validateStreet(sign: StreetSign) {
    if (!sign.name.trim()) return 'Enter a street name.';
    if (sign.name.length > 24 || /[^a-zA-Z0-9 .’'&-]/.test(sign.name)) return 'Use up to 24 letters, numbers, spaces or . ’ & -';
    if (sign.block.length > 5 || /[^0-9]/.test(sign.block)) return 'Use up to five digits for the block or leave it blank.';
}

// A separate link version keeps the three existing transit formats intact.
export function streetLink(sign: StreetSign, base: string) {
    const url = new URL(base);
    const { era, name, block, arrow } = sign;
    const fields = new URLSearchParams({ v: '4', city: 'sf', era, name, block, arrow });
    if (sign.flat) fields.set('view', 'flat');
    url.hash = fields.toString();
    return url.href;
}

export function readStreet(hash: string): StreetSign | undefined {
    const fields = new URLSearchParams(hash.replace(/^#/, ''));
    const keys = ['v', 'city', 'era', 'name', 'block', 'arrow', 'view'];
    for (const key of fields.keys()) {
        if (!keys.includes(key) || fields.getAll(key).length !== 1) return;
    }
    if (fields.get('v') !== '4' || fields.get('city') !== 'sf' || fields.get('era') !== 'embossed') return;
    const name = fields.get('name'), block = fields.get('block'), arrow = fields.get('arrow');
    if (!name || block === null || (arrow !== 'left' && arrow !== 'right') || fields.get('view') !== 'flat') return;
    const sign: StreetSign = { kind: 'street', era: 'embossed', name, block, arrow, flat: true };
    return validateStreet(sign) ? undefined : sign;
}
