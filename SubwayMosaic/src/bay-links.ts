import { bayStyles } from './agencies.ts';
import type { BaySign, BayStyle } from './bay-art.ts';
import { readLighting } from './lighting.ts';
import { label } from './sign-links.ts';

export function fieldsFor(style: BayStyle, option: string) {
    const line = style.id === 'siemens' && option === 'Test car' ? undefined : style.lineLabel;
    const detail = (style.id === 'siemens' && option === 'Side') || (style.id === 'breda' && option === 'Inside')
        ? undefined : style.detailLabel;
    return {
        name: { title: style.nameLabel ?? 'Station lettering', limit: style.nameLimit ?? 42 },
        line: { title: line, limit: line ? style.lineLimit ?? 8 : 0 },
        detail: { title: detail, limit: detail ? style.detailLimit ?? 42 : 0 },
    };
}

export function validateBay(sign: BaySign) {
    const style = bayStyles.find(style => style.id === sign.style);
    if (!style || !(style.options ?? ['']).includes(sign.option)) return 'Choose a sign style.';
    if (sign.view && style.id !== (sign.view === 'led' ? 'bart-arrival' : 'bart-lightbox')) {
        return 'Choose a camera available for this sign.';
    }
    if (!(sign.wear >= 0 && sign.wear <= 1)) return 'Choose weathering between 0 and 100%.';
    const fields = fieldsFor(style, sign.option);
    if (!sign.name.trim()) return 'Enter the ' + fields.name.title.toLowerCase() + '.';
    for (const key of ['name', 'line', 'detail'] as const) {
        const { limit, title } = fields[key];
        if (!label(sign[key], limit)) return title + ' must fit on one line of up to ' + limit + ' characters.';
    }
}

function encode(sign: BaySign) {
    const { style, name, line, detail, option, wear } = sign;
    const fields = new URLSearchParams({ v: '3', style, name, line, detail, option, wear: String(wear) });
    if (sign.lighting) fields.set('env', sign.lighting);
    if (sign.view) fields.set('view', sign.view);
    return fields;
}

export function bayLink(sign: BaySign, address: string) {
    const url = new URL(address);
    url.hash = encode(sign).toString();
    return url.href;
}

export function readBay(hash: string): BaySign | undefined {
    if (hash.length > 4096) return;
    const fields = new URLSearchParams(hash.replace(/^#/, ''));
    if (fields.get('v') !== '3') return;
    const sign: BaySign = {
        kind: 'bay', style: fields.get('style') ?? '', name: fields.get('name') ?? '',
        line: fields.get('line') ?? '', detail: fields.get('detail') ?? '',
        option: fields.get('option') ?? '', wear: Number(fields.get('wear')),
    };
    const view = fields.get('view');
    if (view === '3d' || view === 'led') sign.view = view;
    // Old station cameras all shared the backlit artwork. Preserve the
    // sign and lighting in the original close-up when opening those links.
    if (sign.style === 'bart-lightbox' && view && ['platform', 'across', 'passenger', 'close'].includes(view)) {
        if (fields.getAll('view').length !== 1) return;
        sign.view = '3d';
        fields.set('view', sign.view);
    }
    const lighting = readLighting(fields);
    if (lighting === null || validateBay(sign)) return;
    if (lighting) sign.lighting = lighting;
    const expected = encode(sign);
    expected.sort();
    fields.sort();
    if (expected.toString() === fields.toString()) return sign;
}
