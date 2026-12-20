import { readLighting } from './lighting.ts';
import { bearings, isFlat, placements, rowTypes, type TransitSign, type WayRow } from './signs.ts';

export function label(text: string, limit: number, lines = 1) {
    // Preserve explicit line breaks and reject characters that cannot be
    // serialized as XML or would silently change in a URL.
    return text.length <= limit && text.split('\n').length <= lines &&
        !/[\p{Cc}\p{Cs}\uFFFE\uFFFF]/u.test(text.replaceAll('\n', ''));
}

const routeMessage = 'Use up to 8 route letters or numbers (A–Z, 0–9).';
const routes = /^[A-Z0-9]{0,8}$/;

export function validateSign(sign: TransitSign): string | undefined {
    if (!(sign.wear >= 0 && sign.wear <= 1)) return 'Choose weathering between 0 and 100%.';
    if (sign.kind === 'wayfinding') {
        if (!sign.rows.length || sign.rows.length > 3) return 'Use one to three directions.';
        for (const [i, row] of sign.rows.entries()) {
            const prefix = 'Row ' + (i + 1) + '. ';
            if (!routes.test(row.routes)) return prefix + routeMessage;
            if (!label(row.text, 60, 2)) return prefix + 'Use up to 60 characters on two lines.';
            if (!row.text.trim() && !row.accessible && row.type !== 'exit' && (row.type === 'text' || !row.routes)) {
                return prefix + 'Add a destination.';
            }
        }
        return;
    }
    if (!sign.name.trim()) return 'Enter a station name.';
    if (sign.kind === 'station') {
        if (!label(sign.name, 72, 3)) return 'Use up to 72 characters on three lines for the station name.';
        if (!label(sign.detail, 60, 2)) return 'Use up to 60 characters on two lines for the detail.';
        if (!label(sign.elevator, 80, 2)) return 'Use up to 80 characters on two lines for the elevator.';
        if (!routes.test(sign.routes)) return routeMessage;
        return;
    }
    if (!label(sign.name, 42)) return 'Use up to 42 characters on one line for the station name.';
    if (!label(sign.left, 32) || !label(sign.right, 32)) return 'Use up to 32 characters per direction on one line.';
    if (!/^#[0-9a-f]{6}$/i.test(sign.band)) return 'Choose a line color.';
}

function fieldsFor(sign: TransitSign) {
    const fields = new URLSearchParams({ v: '2', kind: sign.kind, wear: String(sign.wear) });
    if (sign.lighting) fields.set('env', sign.lighting);
    if (sign.view) fields.set('view', sign.view);
    else if (isFlat(sign)) fields.set('view', 'flat');
    if (sign.kind === 'wayfinding') {
        for (const row of sign.rows) {
            fields.append('type', row.type);
            fields.append('arrow', row.arrow);
            fields.append('routes', row.routes);
            fields.append('text', row.text);
            fields.append('accessible', row.accessible ? '1' : '0');
        }
    } else if (sign.kind === 'station') {
        fields.set('placement', sign.placement);
        fields.set('name', sign.name);
        fields.set('detail', sign.detail);
        fields.set('routes', sign.routes);
        fields.set('accessible', sign.accessible ? '1' : '0');
        fields.set('elevator', sign.elevator);
    } else {
        fields.set('name', sign.name);
        fields.set('band', sign.band);
        fields.set('italic', sign.italic ? '1' : '0');
        fields.set('left', sign.left);
        fields.set('right', sign.right);
    }
    return fields;
}

export function signLink(sign: TransitSign, address: string): string {
    const url = new URL(address);
    url.hash = fieldsFor(sign).toString();
    return url.href;
}

function member<T extends object>(values: T, key: string | null): key is keyof T & string {
    return key !== null && Object.hasOwn(values, key);
}

export function readSign(hash: string): TransitSign | undefined {
    if (hash.length > 4096) return;
    const fields = new URLSearchParams(hash.replace(/^#/, ''));
    if (fields.get('v') !== '2') return;
    const kind = fields.get('kind');
    const wear = Number(fields.get('wear'));
    const name = fields.get('name') ?? '';
    let sign: TransitSign;
    if (kind === 'wayfinding') {
        const types = fields.getAll('type');
        if (types.length > 3) return;
        const rows: WayRow[] = [];
        for (const [i, type] of types.entries()) {
            const arrow = fields.getAll('arrow')[i];
            if (!member(bearings, arrow) || !member(rowTypes, type)) return;
            rows.push({
                arrow, type, routes: fields.getAll('routes')[i] ?? '', text: fields.getAll('text')[i] ?? '',
                accessible: fields.getAll('accessible')[i] === '1',
            });
        }
        sign = { kind, wear, rows };
    } else if (kind === 'station') {
        const placement = fields.get('placement');
        if (!member(placements, placement)) return;
        sign = {
            kind, wear, name, placement, routes: fields.get('routes') ?? '', detail: fields.get('detail') ?? '',
            accessible: fields.get('accessible') === '1', elevator: fields.get('elevator') ?? '',
        };
    } else if (kind === 'north' || kind === 'lirr') {
        sign = {
            kind, wear, name, band: fields.get('band') ?? '', italic: fields.get('italic') === '1',
            left: fields.get('left') ?? '', right: fields.get('right') ?? '',
        };
    } else return;
    if (fields.get('view') === 'model') sign.view = 'model';
    else if ((sign.kind === 'station' || sign.kind === 'wayfinding') && fields.get('view') === 'flat') sign.flat = true;
    const lighting = readLighting(fields);
    if (lighting === null || validateSign(sign)) return;
    if (lighting) sign.lighting = lighting;
    // Sorting is stable for repeated row fields. Comparing with the writer
    // rejects extra or missing values and invalid booleans in one place.
    const expected = fieldsFor(sign);
    expected.sort();
    fields.sort();
    if (fields.toString() === expected.toString()) return sign;
}
