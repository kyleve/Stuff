import { random } from './geometry.ts';
import type { View } from './layout.ts';
import { rect, type Panel } from './sign-layout.ts';
import type { TransitSign } from './signs.ts';

export function gradient(id: string, stops: string[], vertical = false) {
    const direction = vertical ? 'x2="0" y2="1"' : '';
    return `<linearGradient id="${id}" ${direction}>` +
        stops.map((color, i) => `<stop offset="${i / (stops.length - 1)}" stop-color="${color}"/>`).join('') + '</linearGradient>';
}

function tiles() {
    const die = random(88);
    let pattern = '';
    for (let row = 0; row < 4; row++) {
        for (let col = -1; col < 4; col++) {
            const x = col * 80 + (row % 2) * 40;
            const y = row * 40;
            pattern += `<g transform="translate(${x} ${y})">
                <rect x="0.4" y="0.4" width="79.2" height="39.2" rx="1" fill="url(#glaze)"/>
                <path d="M1 38V1H79" fill="none" stroke="#fff" stroke-width="0.7"/>
                <path d="M1 39H79V1" fill="none" stroke="#aca99f" stroke-width="0.8"/>
                <rect width="80" height="40" opacity="${die() * 0.055}"/>
            </g>`;
        }
    }
    return `<pattern id="wall" width="320" height="160" patternUnits="userSpaceOnUse">
        <rect width="320" height="160" fill="#928f88"/>${pattern}</pattern>`;
}

function supports(sign: TransitSign, view: View, box: View) {
    const { x, y, width, height } = view;
    const left = box.x;
    const right = box.x + box.width;
    let metal = '';
    if (sign.kind === 'station' && sign.placement === 'entrance') {
        const railing = gradient('iron', ['#172b29', '#52766c', '#214a44', '#14332d', '#10221f']);
        metal = `<defs>${railing}<pattern id="bars" width="41" height="${box.height}" patternUnits="userSpaceOnUse">
            ${rect(0, 0, 10, box.height, 'url(#iron)')}</pattern></defs>`;
        metal += rect(x, 0, width, box.height, 'url(#bars)');
        for (const top of [-16, box.height]) {
            metal += rect(x, top, width, 16, '#16362f') + rect(x, top + 1, width, 2, '#587368')
                + rect(x, top + 12, width, 4, '#0b221e');
        }
        for (const edge of [-10, right - 1]) metal += rect(edge, -1, 11, box.height + 2, 'url(#iron)');
    } else if (sign.kind === 'station' && sign.placement === 'column') {
        metal = rect(-17, y, right + 34, height, '#1e3c54');
        for (const edge of [-20, right + 5]) {
            metal += rect(edge, y, 15, height, 'url(#steel)');
            for (let top = -35; top < y + height; top += 35) {
                metal += `<circle cx="${edge + 7}" cy="${top}" r="3.6" fill="url(#bolt)"/>`;
            }
        }
    } else if (sign.kind === 'north' || sign.kind === 'lirr') {
        for (const top of [10, 75, 182, 247]) {
            if (top >= box.height) break;
            metal += rect(left - 24, top, box.width + 48, 16, 'url(#glaze)');
        }
        for (const side of [left - 41, right + 20]) metal += rect(side, -4, 21, height - y + 4, 'url(#post)');
    } else {
        for (const offset of [0.19, 0.81]) {
            const center = box.width * offset;
            metal += rect(center - 5, y, 10, -y, 'url(#bracket)') + rect(center - 19, -13, 38, 10, '#1d2021');
            for (const side of [-13, 13]) metal += `<circle cx="${center + side}" cy="-8" r="2.6" fill="url(#bolt)"/>`;
        }
    }
    return metal;
}

export function setting(sign: TransitSign, view: View, box: View) {
    const { x, y, width, height } = view;
    return `<defs>
        ${gradient('glaze', ['#dddcd5', '#f4f4ef', '#e7e6df', '#d7d6cd'], true)}
        ${gradient('post', ['#9e9d93', '#fffff8', '#e7e6df', '#b0b0ab'])}
        ${gradient('steel', ['#152936', '#597a90', '#2b516d', '#2c536a', '#132332'])}
        ${gradient('bracket', ['#101112', '#424140', '#141516'])}
        <radialGradient id="bolt" cx=".32" cy=".24" r=".8"><stop stop-color="#7e9099"/><stop offset=".5" stop-color="#354a58"/><stop offset="1" stop-color="#10171d"/></radialGradient>
        <radialGradient id="light" cx=".42" cy=".2" r=".85"><stop stop-color="#fffff8" stop-opacity=".24"/><stop offset="1" stop-color="#201b13" stop-opacity=".26"/></radialGradient>
        ${tiles()}
    </defs>` + rect(x, y, width, height, 'url(#wall)') + supports(sign, view, box)
        + rect(x, y, width, height, 'url(#light)');
}

// Layer fine scratches and edge chips over both the enamel and the ink.
// Seeding in panel coordinates keeps marks in place through crop changes.
export function scuffs(panel: Pick<Panel, 'width' | 'height'>, wear: number, pale: boolean) {
    if (!wear) return '';
    const dice = random(1291);
    const { width, height } = panel;
    let marks = '';
    for (let i = 0; i < Math.min(950, width * height * wear / 165); i++) {
        const x = Math.floor(dice() * (width - 6)) + 1;
        const y = Math.floor(i % 3 ? dice() * height : dice() * 2 + (i % 2 ? height - 2 : 0));
        const length = (dice() ** 4 * 4.5 + 0.5).toFixed(1);
        marks += `M${x} ${y}l${length} ${(dice() - 0.5).toFixed(1)}`;
    }
    return `<path stroke="${pale ? '#443117' : '#e8e1d0'}" opacity="${0.3 + wear * 0.4}" stroke-width="0.65" d="${marks}"/>`;
}

export function plate(panel: Panel, sign: TransitSign, wall: boolean) {
    const { x, y, width, height, face } = panel;
    const pale = sign.kind === 'north' || sign.kind === 'lirr';
    const shadow = wall ? `<g opacity=".26">${rect(1, 5, width, height, '#171610')}${rect(-1, 1, width + 3, height + 2, '#171610')}</g>` : '';
    const pins = sign.kind === 'station' && sign.placement !== 'platform'
        ? [4, width - 4].flatMap(cx => [5, height - 5].map(cy =>
            `<circle cx="${cx}" cy="${cy}" r="1.35" fill="#64666a" stroke="#252628"/>`)).join('') : '';
    return `<g transform="translate(${x} ${y})">${shadow}
        ${rect(0, 0, width, height, pale ? '#f8f8f5' : '#0b0c0e')}${face}
        ${rect(0, 0, width, height, 'url(#sheen)')}${scuffs(panel, sign.wear, pale)}${pins}
        ${rect(0, 0, width, 0.85, pale ? '#bab9b4' : '#44454a')}
        ${rect(0, height - 1, width, 1, pale ? '#999a9a' : '#060608')}
    </g>`;
}
