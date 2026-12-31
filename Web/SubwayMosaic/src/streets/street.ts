import type { Lighting } from '../rendering/lighting.ts';
import { boroughs, newYorkEras, type NewYorkPlate } from './new-york/styles.ts';

export const streetEras = {
    blue: '1921 · Blue enamel',
    embossed: '1946 · Raised enamel',
    highway: '1950s · Highway Gothic',
    aluminum: '1970s · Aluminum',
    modern: '2012 · Mixed case',
};
export type Era = keyof typeof streetEras;
export const cities = { sf: 'San Francisco', nyc: 'New York' };

export interface Surface {
    kind: 'street';
    wear: number;
    lighting?: Lighting;
    flat?: true;
    view?: 'model';
}

export function surfaceOf({ kind, wear, lighting, flat, view }: Surface): Surface {
    return { kind, wear, ...(lighting && { lighting }), ...(flat && { flat }), ...(view && { view }) };
}

export interface SanFranciscoFace {
    name: string;
    era: Era;
    block: string;
    arrow: 'left' | 'right';
}

export type SanFranciscoSign = Surface & { city: 'sf' } & SanFranciscoFace;
export type NewYorkSign = Surface & { city: 'nyc' } & NewYorkPlate;
export type StreetSign = SanFranciscoSign | NewYorkSign;

export const scott: SanFranciscoSign = {
    kind: 'street', city: 'sf', era: 'embossed', name: 'Scott', block: '1400', arrow: 'right', wear: .28,
};
export const cornelia = {
    kind: 'street', city: 'nyc', era: 'modern', name: 'Cornelia St', district: 'Greenwich Village Historic District', wear: .23,
} satisfies NewYorkSign;

const invalid = /[^a-zA-Z0-9 .’'&-]/;

export function validateStreet(sign: StreetSign) {
    if (!sign.name.trim()) return 'Enter a street name.';
    if (sign.name.length > 24 || invalid.test(sign.name)) return 'Use up to 24 letters, numbers, spaces or . ’ & -';
    if (sign.city === 'sf') {
        if (sign.era !== 'blue' && (sign.block.length > 5 || /[^0-9]/.test(sign.block))) {
            return 'Use up to five digits for the block or leave it blank.';
        }
    } else if (sign.era === 'humpback') {
        if (!sign.cross.trim()) return 'Enter the cross street for the crest.';
        if (sign.cross.length > 24 || invalid.test(sign.cross)) return 'Use up to 24 letters, numbers, spaces or . ’ & - for the cross street.';
    } else if (sign.era === 'modern' && sign.district !== undefined) {
        if (!sign.district.trim()) return 'Enter a district heading or choose standard green.';
        if (sign.district.length > 56 || invalid.test(sign.district)) return 'Use up to 56 letters, numbers, spaces or . ’ & - for the district.';
    }
    if (sign.wear < 0 || sign.wear > 1 || !Number.isFinite(sign.wear)) return 'Use a wear value between 0 and 100%.';
}

export function streetStyle(sign: StreetSign) {
    if (sign.city === 'sf') return streetEras[sign.era];
    if (sign.era === 'borough') return '1960s · ' + boroughs[sign.borough];
    if (sign.era === 'modern') return sign.district !== undefined ? 'Historic district' : 'Standard green';
    return newYorkEras[sign.era];
}

export function streetWords(sign: StreetSign) {
    if (sign.city === 'sf') return [sign.name, sign.block && sign.block + ' ' + sign.arrow];
    switch (sign.era) {
        case 'humpback': return [sign.name, sign.cross];
        case 'borough': return [sign.name];
        case 'modern': return [sign.name, sign.district];
    }
}
