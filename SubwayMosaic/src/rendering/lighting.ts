export const environments = {
    station: 'Station',
    daylight: 'Daylight',
    sunset: 'Golden hour',
    night: 'Night',
    studio: 'Studio',
};
export type Lighting = keyof typeof environments;

export function isLighting(value: string): value is Lighting {
    return Object.hasOwn(environments, value);
}

// An absent field is the original station lighting. Keep old links byte
// compatible, and don't accept ambiguous or unknown environments.
export function readLighting(fields: URLSearchParams): Lighting | undefined | null {
    if (!fields.has('env')) return;
    const values = fields.getAll('env');
    return values.length === 1 && isLighting(values[0]) ? values[0] : null;
}
