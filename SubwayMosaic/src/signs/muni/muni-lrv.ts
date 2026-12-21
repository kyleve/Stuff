import { rect, text, wormPath, type BayPanel, type BaySign, type BayStyle, type Measure } from '../bay/bay-art.ts';
import { gradient, screw } from '../board-material.ts';
import { frontSkin, surroundings } from './lrv-front.ts';
import type { Lighting } from '../../rendering/lighting.ts';
import { bredaFront, lcdFace, lcdGlass, lcdRow } from './muni-displays.ts';

const ivory = '#fff6dd';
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
function cab(width: number, height: number, kind: 'boeing' | 'breda' | 'siemens' | 'pcc', light?: Lighting): BayPanel['background'] {
    if (kind === 'boeing' || kind === 'breda') {
        return view => surroundings(width, view, kind === 'boeing', light) + frontSkin(width, height, kind === 'boeing');
    }
    const pcc = kind === 'pcc';
    const siemens = kind === 'siemens';
    const paint = pcc ? '#155635' : '#dddfe2';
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

export const cabinLight = ['#65583d00', '#9a875b', '#ffeebb', '#8a7856', '#51453400'];

// Both cars carry the sign inside a passenger window. The Breda has a
// rolled rubber gasket and ribbed metal above it, the Siemens a flush seam.
function sidePanel(width: number, height: number, siemens: boolean): BayPanel['background'] {
    return ({ x, y, width: span, height: depth }) => {
        const radius = siemens ? 9 : 28;
        const window = glass(-22, -17, width + 44, width, radius, '#152029');
        const roof = (top: number, h: number, fill: string) => rect(x, top, span, h, fill);
        const ribs = siemens ? '' : Array.from({ length: 6 }, (_, i) => roof(-60 - i * 13, 10, 'url(#rib)')).join('');
        return `<defs>
            ${gradient('silver', ['#838b92', '#dce1e4', '#a0a9ae', '#c7cdd2', '#818689'])}
            ${gradient('rib', ['#2e3336', '#eaeded', '#9ca4ac', '#737e88'], true)}
            ${gradient('gutter', ['#535a61', '#181a1e', '#d3d2cc', '#676c71', '#16181a'], true)}
            ${gradient('rubber', ['#13181d', '#2c3239', '#101419', '#20252b', '#0c0e12'])}
            ${gradient('light', cabinLight, true)}
            ${gradient('distant', ['#cbc7b8', '#616970', '#243443', '#111a22'], true)}
            ${gradient('post', ['#181a1b', '#44423e', '#afa488', '#282724', '#514939', '#101214'])}
            <clipPath id="pane">${window}</clipPath>
        </defs>` + rect(x, y, span, depth, 'url(#silver)') + ribs
            + roof(-46, 11, 'url(#gutter)') + roof(-35, width + 37, siemens ? '#101318' : '#3a4048')
            + roof(width + 108, 74, '#d43225') + '<g id="passenger-window">'
            + glass(-39, -34, width + 78, width + 34, radius + 17, '#080b10')
            + glass(-37, -32, width + 74, width + 30, radius + 15, siemens ? '#1c1f24' : '#4b535c')
            + glass(-30, -25, width + 60, width + 16, radius + 8, 'url(#rubber)')
            + glass(-25, -20, width + 50, width + 6, radius + 3, '#020408') + window
            + `<g clip-path="url(#pane)" opacity="${siemens ? .55 : .85}">`
            + roof(height, 72, '#292828') + roof(height + 3, 40, 'url(#light)')
            + [-.42, .19, .8].map(at => glass(width * at, height + 70, width * .54, width * .63, 25, 'url(#distant)')).join('')
            + [.06, .57, .89].map(at => rect(width * at, -17, 12, width, 'url(#post)')
                + rect(width * at - 3, height + 17, 18, 7, 'url(#post)')).join('') + '</g></g>'
            + [-1, 1].map(end => `<use href="#passenger-window" x="${end * (width + (siemens ? 89 : 133))}"/>`).join('')
            + [24, width - 24].map(at => rect(at - 7, -17, 14, 17, 'url(#rubber)') + screw(at, -11, 2.5)).join('')
            + glass(-6, -6, width + 12, height + 16, 6, '#080a0e') + rect(0, height + 6, width, 1, '#47494b');
    };
}

export const holdOn = 'PLEASE HOLD ON   SUDDEN STOPS NECESSARY';

// The gloss above the decal mirrors the warning. The rolled lower lip
// catches the yellow strokes of the actual destination at a grazing angle.
function liner(width: number, measure: Measure): BayPanel['background'] {
    const warning = text(measure, holdOn, width / 2, -74, 19, 536, '#221e1b', 800, 'middle');
    return ({ x, y, width: span, height }) => {
        const band = (top: number, h: number, fill: string) => rect(x, top, span, h, fill);
        return `<defs>
            ${gradient('headliner', ['#725d50', '#998272', '#ad9480', '#896e5c', '#705b50'])}
            ${gradient('decoration', ['#59463c', '#ae9885', '#6d584a', '#b39d89'], true)}
            ${gradient('casing', ['#0b0908', '#211f1c', '#2b2925', '#161413'], true)}
            ${gradient('rail', ['#111314', '#69665d', '#ffffe4', '#504f49', '#181715', '#080909'], true)}
            ${gradient('chrome', ['#29251f', '#fffbdf', '#92836d', '#514d47', '#837865', '#e1d8c4', '#fffadf', '#514f46'])}
            ${gradient('door', ['#171d21', '#728589', '#354449', '#1a252a', '#162023'], true)}
        </defs>` + rect(x, y, span, height, 'url(#headliner)')
            + band(-183, 87, 'url(#decoration)') + band(-96, 40, '#d9c9ac68')
            + glass(width / 2 - 305, -93, 610, 27, 7, '#efe1c559') + warning
            + `<g transform="translate(0 -193) scale(1 -1)" opacity=".09">${warning}</g>`
            + band(-59, 2, '#fff1cf80') + band(-56, Math.max(0, y + height + 56), '#0e0e10')
            + band(-53, 57, 'url(#casing)') + band(-51, 7, '#050506')
            + band(108, 44, 'url(#casing)') + band(126, 25, '#060605')
            + '<use href="#inside-row" transform="translate(0 147) scale(1 -.18)" opacity=".27"/>'
            + band(152, 1, '#47413a') + band(186, 16, 'url(#rail)') + band(225, 3, '#323334')
            + [-.3, .26, .82].map(at => glass(at * width, 240, .52 * width, 430, 28, 'url(#door)')).join('')
            + [width * .17, width * .72].map(at => rect(at - 6, 194, 12, width, 'url(#chrome)')
                + glass(at - 20, 183, 40, 22, 6, 'url(#rail)') + glass(at - 9, 193, 18, 19, 4, 'url(#chrome)')
                + screw(at - 13, 191, 2.5) + screw(at + 13, 191, 2.5) + screw(at, 205, 3)).join('')
            + [-44, width + 44].map(at => rect(at - 16, y, 32, height, 'url(#chrome)')).join('');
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
                + rect(6, 14, width - 12, 80, '#382622')
                + '<g id="inside-row">' + lcdFace(measure, lcdRow(value, 10, 19, 56, columns), true) + '</g>'
                + rect(6, 14, width - 12, 5, '#0e090689') + rect(6, 94, width - 12, 1, '#c9bda450'),
            background: liner(width, measure),
        };
    }
    const { width, cells } = bredaFront(sign);
    const face = lcdGlass + rect(0, 0, width, 150, '#171414') + indicators(width) + lcdFace(measure, cells);
    return { width, height: 150, face, background: cab(width, 150, 'breda', sign.lighting) };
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
    return { width, height: 130, face, blindSplit: left + 21, background: cab(width, 130, pcc ? 'pcc' : 'boeing', sign.lighting) };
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
    return { width, height: 150, face, background: side ? sidePanel(width, 150, false) : cab(width, 150, 'breda', sign.lighting) };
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
    const name = sign.name.toUpperCase();
    // Allow a full cell for each letter and a dark margin at both ends.
    // Longer messages extend the cabinet instead of crowding the lamps.
    const nameWidth = [...name].length * 33;
    const rows = 36;
    const pitch = 96 / rows;
    const columns = Math.ceil((start - amber + Math.max(test ? 275 : 452, nameWidth + 42)) / pitch);
    const width = amber + columns * pitch + inset;
    return {
        side, test, route, inset, amber, start, header, width, columns, rows, pitch,
        name, nameWidth, center: (start + width - inset) / 2, size: 78, baseline: 85, spacing: 10,
    };
}

function siemens(sign: BaySign, measure: Measure): BayPanel {
    const {
        side, test, route, inset, start, header, width, name, nameWidth, size, center, baseline, spacing, pitch, amber,
    } = siemensLayout(sign);
    const routeSize = route.length === 1 ? 53 : route.length <= 3 ? 40 : 29;
    const color = routes[route] ?? '#1750c8';
    const height = header + 114;
    const display = `<defs>
        <pattern id="diodes" patternUnits="userSpaceOnUse" x="${amber}" y="9" width="${pitch}" height="${pitch}">
            <circle cx="${pitch / 2}" cy="${pitch / 2}" r="${pitch * .43}" fill="#ffbf4d"/>
        </pattern>
    </defs>` + rect(0, 0, width, 114, '#101014')
        + (side ? '' : [22, width - 46].map(x => rect(x - 5, 14, 34, 86, '#5d281c')
            + rect(x, 19, 24, 76, test ? '#ff4a42' : '#ffb12a')).join(''))
        + (route ? rect(inset + 8, 21, 72, 72, color)
            + `<circle cx="${inset + 44}" cy="57" r="32" fill="#f5f7f9"/>`
            + text(measure, route, inset + 44, 57 + routeSize * .36, routeSize, 50, color, 800, 'middle') : '')
        // Clip a full-size panel so scaling the test car emblem doesn't
        // shrink its lamps relative to the destination on the same matrix.
        + (test ? `<clipPath id="emblem"><path d="${wormPath}" transform="translate(${amber + 9} 18) scale(.36)"/></clipPath>
            <g clip-path="url(#emblem)">${rect(amber, 9, start - amber, 96, '#a44310')}${rect(amber, 9, start - amber, 96, 'url(#diodes)')}</g>` : '')
        + ['#a44310', 'url(#diodes)'].map(fill =>
            `<g letter-spacing="${spacing}">` + text(measure, name, center, baseline, size, nameWidth, fill, 700, 'middle') + '</g>').join('');
    const face = !header ? display : rect(0, 0, width, header, '#0b0c10')
        + text(measure, sign.detail.toUpperCase(), width / 2, 57, 58, width * .6, '#eceeed', 700, 'middle')
        + `<g transform="translate(0 ${header})">${display}</g>`;
    return { width, height, face, background: side ? sidePanel(width, height, true) : cab(width, height, 'siemens') };
}

const history = 'https://www.sfmta.com/blog/muni-light-rail-through-years';
const commons = 'https://commons.wikimedia.org/wiki/File:';
const streetcarMike = 'https://www.streetcarmike.com/';
const lineFields = { nameLabel: 'Destination', lineLabel: 'Line', detailLabel: 'Line name' };

export const lrvStyles: BayStyle[] = [
    {
        id: 'breda', family: 'lrv', title: 'Breda LCD', ...lineFields, optionLabel: 'Display', options: ['Front', 'Inside'],
        examples: [
            { title: 'K Ingleside', source: history, line: 'K', detail: 'Ingleside', name: 'Balboa Park' },
            { title: 'N Judah', source: 'https://www.sfmta.com/sites/default/files/agendaitems/2017/7-11-17%20OCSC%20Inner%20Sunset%20Streetscape%20Project.pdf#page=3',
                line: 'N', detail: 'Judah', name: 'Ocean Beach' },
            { title: 'Inside the N', source: 'https://emilysneddon.com/fran-sans-essay', line: 'N', name: 'Ocean Beach', option: 'Inside' },
            { title: 'S Shuttle to West Portal', line: 'S', detail: 'Shuttle', name: 'West Portal',
                source: commons + 'S_Shuttle_train_at_Church_station,_December_2017.jpg' },
            { title: 'T Third Street to Sunnydale', line: 'T', detail: 'Third Street', name: 'Sunnydale',
                source: commons + 'Inbound_T_Third_train_at_Church_station,_September_2017.JPG' },
        ], render: breda,
    },
    {
        id: 'boeing', family: 'lrv', title: 'Boeing', ...lineFields,
        examples: [
            { title: 'N inbound', source: history, line: 'N', detail: 'Judah', name: 'Embarcadero Station' },
            { title: 'N outbound', source: history, line: 'N', detail: 'Judah', name: 'Ocean Beach' },
            { title: 'M Ocean View to St Francis Circle', line: 'M', detail: 'Ocean View', name: 'St Francis Circle',
                source: 'https://www.wrm.org/visit/car-roster/passenger-cars/interurban/item/111-san-francisco-municipal-railway-1258' },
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
            { title: 'J Church to Balboa Park', line: 'J', detail: 'Church', name: 'Balboa Park Station',
                source: streetcarMike + 'sf_nov042012/full/sf_1035_nov042012.jpg' },
            { title: 'K Ingleside to Balboa Pk', line: 'K', detail: 'Ingleside', name: 'Balboa Pk',
                source: 'https://kevinsbusrail.com/sfmuni/breda/sfmuni_1441.jpg' },
            { title: 'L Taraval to SF Zoo', line: 'L', detail: 'Taraval', name: 'SF Zoo',
                source: 'https://www.urbanrail.net/am/snfr/pix/mm-van-ness3.jpg' },
            { title: 'N Judah to Ocean Beach', line: 'N', detail: 'Judah', name: 'Ocean Beach',
                source: 'https://www.urbanrail.net/am/snfr/pix/mm-caltrain1.jpg' },
            { title: 'T Chinatown · 2010 charter', line: 'T', detail: 'Third Street', name: 'Chinatown Station',
                source: streetcarMike + 'muni_breda_1400-1449.html' },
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
            { title: 'N Caltrain · 2006B', line: 'N', name: 'Caltrain', detail: '2006B',
                source: streetcarMike + '2017nov/full/2017_nov17_sjsf_178.jpg' },
            { title: 'S Embarcadero · 2005B', line: 'S', name: 'Embarcadero', detail: '2005B',
                source: commons + 'Muni_2005_as_S_Shuttle_at_Church_station,_April_2018.JPG' },
        ], render: siemens,
    },
    {
        id: 'pcc', family: 'streetcar', title: 'PCC rollsign', ...lineFields,
        examples: [
            { title: 'F Market to Castro', source: 'https://www.streetcarmike.com/muni_pcc1051.html',
                line: 'F', detail: 'Market', name: 'Castro' },
            { title: 'F Market to 17th St', source: 'https://www.streetcar.org/the_past_is_the_present_in_san_francisco/',
                line: 'F', detail: 'Market', name: 'To 17th St' },
            { title: "F Market to Fisherman's Wharf", line: 'F', detail: 'Market', name: "Fisherman's Wharf",
                source: streetcarMike + 'muni_pccstreetcar/muni_pcc1010and1051_turn_3_may132007.jpg' },
        ], render: blinds,
    },
];
