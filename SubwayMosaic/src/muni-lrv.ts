import { rect, text, wormPath, type BayPanel, type BaySign, type BayStyle, type Measure } from './bay-art.ts';
import { gradient, screw } from './board-material.ts';
import { bredaFront, lcdFace, lcdGlass, lcdRow } from './muni-displays.ts';

const ivory = '#fff6dd';
const silver = '#a9b1b5';
const routes: Record<string, string> = {
    J: '#f4811f', K: '#5598b8', L: '#912e90', M: '#008a63', N: '#1750c8', T: '#dc2938', S: '#eda524',
};
// Compare car 1441B (K) in 2006 and 1452B (L) in 2014 with the current map.
const bredaRoutes: Record<string, string> = { ...routes, K: '#44864f', L: '#ac2851' };

function glass(x: number, y: number, width: number, height: number, radius: number, color: string) {
    return `<rect x="${x}" y="${y}" width="${width}" height="${height}" rx="${radius}" fill="${color}"/>`;
}

// The window and bodywork extend beyond the crop. Keep them separate from
// the actual sign so a transparent export includes just the display.
function cab(width: number, height: number, kind: 'boeing' | 'breda' | 'siemens' | 'side' | 'pcc'): BayPanel['background'] {
    const pcc = kind === 'pcc';
    const siemens = kind === 'siemens';
    const paint = pcc ? '#155635' : kind === 'boeing' ? '#efe9d7' : siemens ? '#dddfe2' : silver;
    const roof = -22;
    const base = height + 18;
    return view => {
        const depth = Math.max(1000, view.height);
        return rect(view.x, view.y, view.width, view.height, paint)
            + `<defs>
                <linearGradient id="bodywork">
                    <stop stop-color="#0a1119" stop-opacity=".38"/>
                    <stop offset=".11" stop-color="#fff" stop-opacity=".24"/>
                    <stop offset=".36" stop-color="#070c13" stop-opacity=".12"/>
                    <stop offset=".9" stop-color="#fff" stop-opacity=".36"/>
                    <stop offset="1" stop-color="#05090d" stop-opacity=".45"/>
                </linearGradient>
                <linearGradient id="window" x2=".87" y2=".4">
                    <stop stop-color="#151d21"/><stop offset=".36" stop-color="#445358"/>
                    <stop offset=".37" stop-color="#37494f"/><stop offset=".64" stop-color="#263539"/>
                    <stop offset="1" stop-color="#1b2326"/>
                </linearGradient>
            </defs>`
            + rect(view.x, view.y, view.width, view.height, 'url(#bodywork)')
            + (siemens ? glass(-80, roof - 46, width + 160, depth, 100, '#dc2b1a') : '')
            + (kind === 'side' ? rect(view.x, -55, view.width, 8, '#42474a') : '')
            + (pcc ? '' : glass(-27, roof, width + 54, depth, 52, '#0b0c10'))
            + glass(-20, base, width + 40, depth, 34, '#100e0f')
            + glass(-13, base + 7, width + 26, depth, 28, 'url(#window)')
            + (pcc ? rect(width / 2 - 9, base, 18, depth, '#090e0d') : '');
    };
}

function indicators(width: number) {
    return `<defs><radialGradient id="signal"><stop stop-color="#ffbc80"/>
        <stop offset="1" stop-color="#ff1122" stop-opacity="0"/></radialGradient></defs>`
        + [26, width - 26].map(x => `
        <circle cx="${x}" cy="36" r="18" fill="#08090b" stroke="#3a3540"/>
        <circle cx="${x}" cy="36" r="15" fill="#ae1022"/>
        <circle cx="${x}" cy="36" r="11" fill="#ff2337"/>
        <circle cx="${x}" cy="36" r="26" fill="url(#signal)"/>
        <circle cx="${x - 3}" cy="32" r="6" fill="#ffe3cb"/>
        <circle cx="${x}" cy="114" r="18" fill="#08090b" stroke="#3a3540"/>
        <circle cx="${x}" cy="114" r="14" fill="#7e461b"/>
        <circle cx="${x}" cy="114" r="11" fill="#df9221"/>
        <circle cx="${x - 4}" cy="110" r="4" fill="#ffe36a"/>`).join('');
}

// The inside display sits between glossy black rails, below a warning
// decal. Keep the reflected characters in the trim out of sign-only exports.
function liner(width: number, measure: Measure): BayPanel['background'] {
    const warning = text(measure, 'PLEASE HOLD ON  SUDDEN STOPS NECESSARY', width / 2, -54, 18, 510, '#211d1a', 800, 'middle');
    return view => {
        const { x, y, width: span, height } = view;
        return `<defs>
            ${gradient('headliner', ['#8b7565', '#ad9987', '#c7b4a1', '#a79280', '#847161'])}
            ${gradient('casing', ['#0b0908', '#25221e', '#38332c', '#191714', '#0d0c0b'], true)}
            ${gradient('rail', ['#171514', '#5c5b54', '#e2d9c2', '#6e685e', '#292824', '#080909'], true)}
        </defs>` + rect(x, y, span, height, 'url(#headliner)')
            + glass(width / 2 - 296, -74, 592, 27, 8, '#eee1c054') + warning
            + `<g transform="translate(0 -163) scale(1 -1)" opacity=".09">${warning}</g>`
            + rect(x, -42, span, 2, '#fff1cf80') + rect(x, -40, span, 40, 'url(#casing)')
            + rect(x, -38, span, 7, '#070605be') + rect(x, -33, span, 1, '#fff8ce24')
            + rect(x, 108, span, Math.max(0, y + height - 108), '#100f0f')
            + rect(x, 108, span, 44, 'url(#casing)')
            + rect(x, 149, span, 12, 'url(#rail)')
            + [32, width - 32].map(at => screw(at, -18, 3) + screw(at, 134, 3)).join('');
    };
}

function breda(sign: BaySign, measure: Measure): BayPanel {
    const line = sign.line.toUpperCase();
    if (sign.option === 'Inside') {
        const value = (line ? `-${line}- ` : '') + sign.name.toUpperCase();
        const columns = Math.max(16, Array.from(value).length);
        const width = columns * 56 + 20;
        return {
            width, height: 108,
            face: lcdGlass + rect(0, 0, width, 108, '#181411')
                + rect(6, 14, width - 12, 80, '#382622') + lcdFace(measure, lcdRow(value, 10, 19, 56, columns), true)
                + rect(6, 14, width - 12, 5, '#0e090689') + rect(6, 94, width - 12, 1, '#c9bda450'),
            background: liner(width, measure),
        };
    }
    const { width, cells } = bredaFront(sign);
    const face = lcdGlass + rect(0, 0, width, 150, '#171414') + indicators(width) + lcdFace(measure, cells);
    return { width, height: 150, face, background: cab(width, 150, 'breda') };
}

// Some blinds put "Station" on a second row. Break a long destination
// near its center while keeping short ones such as Ocean Beach intact.
function destination(name: string) {
    const value = name.trim();
    if (value.length < 14 || !value.includes(' ')) return [value];
    const spaces = Array.from(value.matchAll(/ /g), match => match.index);
    const cut = spaces.reduce((a, b) => Math.abs(value.length / 2 - a) <= Math.abs(value.length / 2 - b) ? a : b);
    return [value.slice(0, cut), value.slice(cut + 1)];
}

function blinds(sign: BaySign, measure: Measure): BayPanel {
    const pcc = sign.style === 'pcc';
    const line = sign.line.toUpperCase();
    const route = sign.detail.toUpperCase();
    const lineWidth = measure(line, 108, 800) * .7;
    const rows = destination(sign.name.toUpperCase());
    const split = rows.length > 1;
    const left = Math.max(pcc ? 316 : 216, measure(route, 45, 800) * .68 + lineWidth + 28);
    const right = Math.max(pcc ? 316 : 266, ...rows.map(row => measure(row, 46, 800) * .56 + 24));
    const width = left + right + (pcc ? 42 : 28);
    const ink = pcc ? ivory : '#edf2e6';
    let face = rect(0, 0, width, 130, '#131512');
    if (pcc) {
        face += `<defs>${gradient('blind', ['#181915', '#33322e', '#221f1d'], true)}</defs>`
            + glass(5, 5, width - 10, 120, 36, '#888577')
            + glass(9, 9, width - 18, 112, 32, '#161611')
            + glass(16, 16, left, 98, 24, 'url(#blind)') + glass(left + 26, 16, right, 98, 24, 'url(#blind)')
            + text(measure, [line, route].filter(Boolean).join(' '), 16 + left / 2, 95, 85, left - 36, ink, 700, 'middle');
    } else {
        face += rect(9, 9, width - 18, 112, '#222827')
            + text(measure, line, 16, 112, 130, lineWidth, ink, 800)
            + text(measure, route, 24 + lineWidth, 85, 57, left - lineWidth - 14, ink, 800);
    }
    const center = width - right / 2 - (pcc ? 16 : 12);
    const size = pcc ? (split ? 51 : 85) : 56;
    const compression = Math.min(pcc ? .8 : .62, (right - 33) / Math.max(...rows.map(row => measure(row, size, 700))));
    rows.forEach((row, index) => {
        const y = 65 + size * .36 + (split ? (index - .5) * size * .84 : 0);
        const lettering = text(measure, row, center, y, size, measure(row, size, 700) * compression, ink, 700, 'middle');
        face += pcc ? `<g transform="translate(8 0) skewX(-7)">${lettering}</g>` : lettering;
    });
    return { width, height: 130, face, blindSplit: left + 21, background: cab(width, 130, pcc ? 'pcc' : 'boeing') };
}

function colorBreda(sign: BaySign, measure: Measure): BayPanel {
    const side = sign.option === 'Side';
    const rows = destination(sign.name);
    const inset = side ? 16 : 52;
    const left = side ? Math.max(254, 125 + measure(sign.detail, 39, 700)) : Math.max(160, measure(sign.detail, 20, 700) + 16);
    const right = Math.max(350, ...rows.map(row => measure(row, 46, 700) * .79 + 24));
    const width = inset * 2 + left + right;
    const center = inset + (side ? 48 : left / 2);
    const y = side ? 75 : 60;
    const line = sign.line.toUpperCase();
    const split = rows.length > 1;
    const size = split ? 63 : 82;
    const compression = Math.min(.86, (right - 21) / Math.max(...rows.map(row => measure(row, size, 700))));
    let face = rect(0, 0, width, 150, '#181615') + (side ? '' : indicators(width))
        + rect(inset, 7, left - 5, 136, '#29251f') + rect(inset + left, 7, right, 136, '#2a2621')
        + (line ? `<circle cx="${center}" cy="${y}" r="47" fill="${bredaRoutes[line] ?? '#3575a6'}"/>` : '')
        + text(measure, line, center, y + 27, 74, 68, ivory, 800, 'middle')
        + (side ? text(measure, sign.detail, center + 56, 92, 47, left - 120, ivory)
            : text(measure, sign.detail, center, 136, 26, left - 13, ivory, 700, 'middle'));
    rows.forEach((row, i) => {
        face += text(measure, row, inset + left + right / 2, split ? 67 + 56 * i : 104,
            size, measure(row, size, 700) * compression, ivory, 700, 'middle');
    });
    return { width, height: 150, face, background: cab(width, 150, side ? 'side' : 'breda') };
}

// Both the editable SVG and the raster diode grid need the same boundaries.
// On the test car, the Muni emblem shares the destination's amber field.
export function siemensLayout(sign: BaySign) {
    const side = sign.option === 'Side';
    const test = sign.option === 'Test car';
    const route = sign.line.toUpperCase();
    const inset = side ? 12 : 72;
    const amber = inset + (route ? 105 : 0);
    const start = amber + (test ? 177 : 0);
    const header = side || !sign.detail ? 0 : 71;
    return { side, test, route, inset, amber, start, header };
}

function siemens(sign: BaySign, measure: Measure): BayPanel {
    const { side, test, route, inset, start, header } = siemensLayout(sign);
    const name = sign.name.toUpperCase();
    const width = start + inset + Math.max(test ? 275 : 452, measure(name, 61, 700) * .78);
    const color = routes[route] ?? '#1750c8';
    const height = header + 114;
    const display = `<defs>
        <pattern id="diodes" patternUnits="userSpaceOnUse" width="5" height="5">
            <circle cx="2.5" cy="2.5" r="2.15" fill="#ffbf4d"/>
        </pattern>
    </defs>` + rect(0, 0, width, 114, '#171718')
        + (side ? '' : [22, width - 46].map(x => rect(x - 5, 14, 34, 86, '#5d281c')
            + rect(x, 19, 24, 76, test ? '#ff4a42' : '#ffb12a')).join(''))
        + (route ? rect(inset - 2, 11, 92, 92, color)
            + `<circle cx="${inset + 44}" cy="57" r="40" fill="#f5f7f9"/>`
            + text(measure, route, inset + 44, 81, 65, 60, color, 800, 'middle') : '')
        + ['#a44310', 'url(#diodes)'].map(fill =>
            (test ? `<path d="${wormPath}" transform="translate(${start - 168} 18) scale(.36)" fill="${fill}"/>` : '')
            + text(measure, name, (start + width - inset) / 2, 90, 93, width - start - inset - 9, fill, 700, 'middle')).join('');
    const face = !header ? display : rect(0, 0, width, header, '#0b0c10')
        + text(measure, sign.detail.toUpperCase(), width / 2, 57, 58, width * .6, '#eceeed', 700, 'middle')
        + `<g transform="translate(0 ${header})">${display}</g>`;
    return { width, height, face, background: cab(width, height, side ? 'side' : 'siemens') };
}

const history = 'https://www.sfmta.com/blog/muni-light-rail-through-years';
const lineFields = { nameLabel: 'Destination', lineLabel: 'Line', detailLabel: 'Line name' };

export const lrvStyles: BayStyle[] = [
    {
        id: 'breda', family: 'lrv', title: 'Breda LCD', ...lineFields, optionLabel: 'Display', options: ['Front', 'Inside'],
        examples: [
            { title: 'K Ingleside', source: history, line: 'K', detail: 'Ingleside', name: 'Balboa Park' },
            { title: 'N Judah', source: 'https://www.sfmta.com/sites/default/files/agendaitems/2017/7-11-17%20OCSC%20Inner%20Sunset%20Streetscape%20Project.pdf#page=3',
                line: 'N', detail: 'Judah', name: 'Ocean Beach' },
            { title: 'Inside the N', source: 'https://emilysneddon.com/fran-sans-essay', line: 'N', name: 'Ocean Beach', option: 'Inside' },
        ], render: breda,
    },
    {
        id: 'boeing', family: 'lrv', title: 'Boeing', ...lineFields,
        examples: [
            { title: 'N inbound', source: history, line: 'N', detail: 'Judah', name: 'Embarcadero Station' },
            { title: 'N outbound', source: history, line: 'N', detail: 'Judah', name: 'Ocean Beach' },
        ], render: blinds,
    },
    {
        id: 'breda-color', family: 'lrv', title: 'Breda color', ...lineFields, optionLabel: 'Display', options: ['Front', 'Side'],
        examples: [
            { title: 'J Church', source: 'https://www.sfmta.com/blog/how-munis-streetcar-lines-got-their-letters',
                line: 'J', detail: 'Church', name: 'Embarcadero Station' },
            { title: 'L Taraval', source: history, line: 'L', detail: 'Taraval', name: 'Embarcadero Station', option: 'Side' },
            { title: 'T Third Street', source: 'https://www.streetcarmike.com/muni_breda_1450-1499.html',
                line: 'T', detail: 'Third Street', name: 'Sunnydale & Bayshore' },
        ], render: colorBreda,
    },
    {
        id: 'siemens', family: 'lrv', title: 'Siemens LED', ...lineFields, detailLabel: 'Car number', optionLabel: 'Display',
        options: ['Front', 'Side', 'Test car'],
        examples: [
            { title: 'N Ocean Beach', source: history, line: 'N', name: 'Ocean Beach', detail: '2006A' },
            { title: 'N Caltrain', source: 'https://www.streetcarmike.com/muni_siemens_1.html',
                line: 'N', name: 'Caltrain', option: 'Side' },
            { title: 'Muni test car', source: 'https://www.sfmta.com/blog/100-and-counting-more-new-trains-join-sfmta-fleet',
                name: 'Test Car', detail: '2071A', option: 'Test car' },
        ], render: siemens,
    },
    {
        id: 'pcc', family: 'streetcar', title: 'PCC rollsign', ...lineFields,
        examples: [
            { title: 'F Market to Castro', source: 'https://www.streetcarmike.com/muni_pcc1051.html',
                line: 'F', detail: 'Market', name: 'Castro' },
            { title: 'F Market to 17th St', source: 'https://www.streetcar.org/the_past_is_the_present_in_san_francisco/',
                line: 'F', detail: 'Market', name: 'To 17th St' },
        ], render: blinds,
    },
];
