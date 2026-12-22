import { enamel, foldedEdge, gradient, screw } from './board-material.ts';
import { random } from '../rendering/geometry.ts';
import type { View } from '../mosaic/layout.ts';
import { rect, type Panel } from './sign-layout.ts';
import { isFlat, type TransitSign } from './signs.ts';

export { gradient };

function tiles() {
    const die = random(88);
    let pattern = '';
    for (let row = 0; row < 4; row++) {
        for (let col = -1; col < 4; col++) {
            const x = col * 80 + (row % 2) * 40;
            const y = row * 40;
            const glint = 4 + Math.floor(die() * 14);
            pattern += `<g transform="translate(${x} ${y})">
                <rect x="0.4" y="0.4" width="79.2" height="39.2" rx="1" fill="url(#glaze)"/>
                <path d="M1 38V1H79" fill="none" stroke="#fff" stroke-width="0.7"/>
                <path d="M1 39H79V1" fill="none" stroke="#aca99f" stroke-width="0.8"/>
                <path d="M2 ${glint}l76 -2v2l-76 2Z" fill="#fff" opacity="${(die() * .6).toFixed(2)}"/>
                <rect width="80" height="40" opacity="${(die() * .09).toFixed(2)}"/>
            </g>`;
        }
    }
    return `<pattern id="wall" width="320" height="160" patternUnits="userSpaceOnUse">
        <rect width="320" height="160" fill="#928f88"/>${pattern}</pattern>`;
}

// Repeat the distant block only along the horizon. Blurring a neighboring
// copy at either edge keeps the join invisible in wider wallpaper crops.
function exterior(sign: TransitSign, view: View) {
    const night = sign.lighting === 'night';
    const urban = sign.kind === 'station';
    const sky = night ? '#182234' : sign.lighting === 'sunset' ? '#f5cc98' : '#d4e0e7';
    const pavement = night ? '#20212a' : '#615e57';
    const die = random(164);
    const windowLight = random(622);
    const blocks = ['#867f71', '#6a6353', '#b39e86', '#a68d78', '#8e867a'];
    let background = '';
    if (urban) for (const [i, color] of blocks.entries()) {
        const x = 120 * i;
        const y = -90 + Math.floor(die() * 120);
        background += rect(x, y, 120, 320, night ? '#282528' : color);
        for (let row = 0; row < 6; row++) {
            background += rect(x, y + row * 49, 120, 4, '#261d1b75');
            for (let col = 0; col < 4; col++) {
                const windowFill = night && windowLight() > .6 ? '#ffdaa2' : '#22282a';
                background += rect(x + 9 + 28 * col, y + row * 49 + 10, 17, 33, windowFill);
            }
        }
    }
    if (!urban) {
        background += rect(0, 60, 600, 154, '#635842') + rect(0, 78, 600, 119, '#45432f');
        for (let i = 0; i < 6; i++) {
            background += rect(i * 100, die() * 64 + 16, 100, 52, '#a19377');
        }
    }
    const foliage = ['#30422c', '#2f3a2d', '#4b4e24', '#705735', '#2b3319'];
    for (const x of [102, 274, 472]) {
        const top = (urban ? 22 : -68) + Math.floor(die() * 116);
        background += `<path d="M${x} 204V${top + 47}l-48 -25m48 56 39 -32" fill="none" stroke="#302b22" stroke-width="13"/>`;
        for (let i = 0; i < 64; i++) {
            const cx = x + Math.floor((die() - .5) * 158);
            const cy = top + Math.floor((die() - .5) * 88);
            background += `<circle cx="${cx}" cy="${cy}" r="${5 + Math.floor(die() * 18)}" fill="${foliage[i % foliage.length]}"/>`;
        }
    }
    if (!urban) {
        background += rect(0, 116, 600, 9, '#393127') + rect(0, 115, 600, 2, '#e0dcc3')
            + rect(0, 142, 600, 48, '#786957') + rect(0, 157, 600, 8, '#3b352e')
            + rect(386, -120, 8, 245, '#514531') + rect(0, -58, 600, 5, '#23211e');
    }
    const { x, y, width, height } = view;
    return `<defs>
        <filter id="distance" color-interpolation-filters="sRGB" filterUnits="userSpaceOnUse" x="-24" y="-162" width="648" height="448">
            <feGaussianBlur stdDeviation="5"/>
        </filter>
        <g id="block">${background}</g>
        <pattern id="wall" width="600" height="480" y="-180" patternUnits="userSpaceOnUse">
            <g transform="translate(0 180)">
                <g filter="url(#distance)" opacity="${night ? .7 : .92}">
                    <use href="#block" x="-600"/><use href="#block"/><use href="#block" x="600"/>
                    ${rect(-24, 190, 648, 101, pavement)}${rect(-24, 212, 648, 7, '#c4b69e')}
                </g>
            </g>
        </pattern>
    </defs>` + rect(x, y, width, height, sky) + rect(x, 190, width, Math.max(0, y + height - 190), pavement)
        + rect(x, -160, width, 440, 'url(#wall)');
}

function supports(sign: TransitSign, view: View, box: View) {
    const { x, y, width, height } = view;
    const left = box.x;
    const right = box.x + box.width;
    let metal = '';
    if (sign.kind === 'station' && sign.placement === 'entrance') {
        const railing = gradient('iron', ['#0d211c', '#385851', '#618078', '#2f4744', '#123132', '#162b2e', '#121e21']);
        metal = `<defs>${railing}${gradient('rail', ['#074041', '#426865', '#214544', '#152b2c', '#081c1f'], true)}<pattern id="bars" width="41" height="${box.height}" patternUnits="userSpaceOnUse">
            ${rect(0, 0, 10, box.height, 'url(#iron)')}</pattern></defs>`;
        metal += rect(x, 0, width, box.height, 'url(#bars)');
        for (const top of [-16, box.height]) {
            metal += rect(x, top, width, 16, 'url(#rail)') + rect(x, top + 1, width, .9, '#b5bfb88c')
                + rect(x, top + 14, width, 2, '#091316') + rect(x, top + 16, width, 5, '#0808084a');
        }
        for (const edge of [-10, right - 1]) metal += rect(edge, -1, 11, box.height + 2, 'url(#iron)');
    } else if (sign.kind === 'station' && sign.placement === 'column') {
        metal = rect(-17, y, right + 34, height, '#253f52')
            + rect(right / 2 - 2, y, 2, height, '#101722') + rect(right / 2, y, 2, height, '#4b6375');
        for (const edge of [-20, right + 5]) {
            metal += rect(edge, y, 15, height, 'url(#steel)');
            for (let top = Math.floor(y / 35) * 35; top < y + height; top += 35) {
                metal += `<circle cx="${edge + 8}" cy="${top + 1.5}" r="4" fill="#02040ac2"/>
                        <circle cx="${edge + 7}" cy="${top}" r="3.6" fill="url(#bolt)"/>`;
            }
        }
    } else if (sign.kind === 'north' || sign.kind === 'lirr') {
        for (const top of [10, 75, 182, 247]) {
            if (top >= box.height) break;
            metal += rect(left - 24, top, box.width + 48, 16, 'url(#brace)')
                + rect(left - 24, top + 15, box.width + 48, 2, '#272722');
        }
        for (const side of [left - 41, right + 20]) {
            metal += rect(side, -4, 21, y + height + 4, 'url(#post)') + rect(side - 1, -5, 23, 5, 'url(#brace)')
                + rect(side + 1, 1, 19, 1.5, '#13191f89');
            for (const top of [18, 83, 190, 255]) {
                if (top <= box.height) metal += screw(side + 10.5, top, 2.9);
            }
        }
    } else {
        for (const offset of [0.19, 0.81]) {
            const center = box.width * offset;
            metal += rect(center - 4, y, 10, -y, '#211f1c5e') + rect(center - 5, y, 10, -y, 'url(#bracket)')
                + rect(center - 19, -13, 38, 13, 'url(#mount)') + rect(center - 21, -4, 42, 4, '#14161a');
            for (const side of [-13, 13]) metal += screw(center + side, -8, 2.5);
        }
    }
    return metal;
}

export function setting(sign: TransitSign, view: View, box: View) {
    const { x, y, width, height } = view;
    const outside = sign.kind === 'lirr' || sign.kind === 'north' || (sign.kind === 'station' && sign.placement === 'entrance');
    return `<defs>
        ${gradient('glaze', ['#bebbb5', '#f3f2ee', '#e7e5de', '#dbd7d0', '#c9c8bd'], true)}
        ${gradient('post', ['#6b695d', '#ceccc1', '#fffdf4', '#e7e6df', '#939488', '#504d43'])}
        ${gradient('brace', ['#585753', '#f8f7f0', '#cccac7', '#c3bfae', '#858379'], true)}
        ${gradient('mount', ['#707172', '#282828', '#1c1c1e', '#131416'], true)}
        ${gradient('steel', ['#152936', '#597a90', '#2b516d', '#2c536a', '#132332'])}
        ${gradient('bracket', ['#101112', '#424140', '#141516'])}
        <radialGradient id="bolt" cx=".32" cy=".24" r=".8"><stop stop-color="#7e9099"/><stop offset=".5" stop-color="#354a58"/><stop offset="1" stop-color="#10171d"/></radialGradient>
        <radialGradient id="light" cx=".42" cy=".2" r=".85"><stop stop-color="#fffff8" stop-opacity=".24"/><stop offset="1" stop-color="#201b13" stop-opacity=".26"/></radialGradient>
        ${outside ? '' : tiles()}
    </defs>` + (outside ? exterior(sign, view) : rect(x, y, width, height, 'url(#wall)')) + supports(sign, view, box)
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
        // Leave room for the angled stroke and its width on transparent exports.
        const y = 1 + Math.floor(i % 3 ? dice() * (height - 2) : dice() * 2 + (i % 2 ? height - 4 : 0));
        const length = (dice() ** 4 * 4.5 + 0.5).toFixed(1);
        marks += `M${x} ${y}l${length} ${(dice() - 0.5).toFixed(1)}`;
    }
    return `<path stroke="${pale ? '#443117' : '#e8e1d0'}" opacity="${0.3 + wear * 0.4}" stroke-width="0.65" d="${marks}"/>`;
}

export function plate(panel: Panel, sign: TransitSign, wall: boolean) {
    const { x, y, width, height, face } = panel;
    const pale = sign.kind === 'north' || sign.kind === 'lirr';
    const position = `transform="translate(${x} ${y})"`;
    if (isFlat(sign)) {
        const paper = rect(0, 0, width, height, pale ? '#fff' : '#000');
        return `<g color="#fff" ${position}>${paper}${face}</g>`;
    }
    const shadow = wall ? [8, 5, 2].map(depth => rect(1 - depth / 2, 1 + depth / 2, width + depth,
        height + depth / 2, depth === 2 ? '#0e0e0d6e' : '#1c191626')).join('') : '';
    const pins = pale || (sign.kind === 'station' && sign.placement !== 'platform')
        ? [4, width - 4].flatMap(cx => [5, height - 5].map(cy => screw(cx, cy, 1.55))).join('') : '';
    return `<g color="#f9f9f7" ${position}>${shadow}
        ${rect(0, 0, width, height, pale ? '#f8f8f5' : '#0b0c0e')}${face}
        ${rect(0, 0, width, height, 'url(#sheen)')}${enamel(width, height, sign.lighting, 'lacquer-' + y)}
        ${scuffs(panel, sign.wear, pale)}${foldedEdge(width, height)}${pins}
    </g>`;
}
