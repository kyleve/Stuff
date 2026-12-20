import { rect, text, type BayPanel, type BaySign, type BayStyle, type Measure, type View } from './bay-art.ts';
import { bartDisplays } from './bart-displays.ts';

const lettering = 'Frutiger, Frutiger Next, Segoe UI, Lucida Grande, Arial, sans-serif';
const ivory = '#fffef7';
const black = '#101319';
const orange = '#d54f22';
const burgundy = '#803046';
const stripes = ['Powell orange', 'Montgomery burgundy'];
const conduit = ['#58443a', '#1b1613', '#090807', '#362822'];

function wash(id: string, colors: string[]) {
    return `<linearGradient id="${id}" x2="0" y2="1">` +
        colors.map((fill, i) => `<stop offset="${i / (colors.length - 1)}" stop-color="${fill}"/>`).join('') + '</linearGradient>';
}

// Each slat recedes to the wall. The fan stays centered over the sign as
// the wallpaper grows, with the same pitch at the back of the ceiling.
function ceilingSlats({ x, y, width }: View, bottom: number) {
    if (y >= bottom) return '';
    const mid = x + width / 2;
    const depth = 1 + (bottom - y) / 590;
    let slats = '';
    for (let at = -Math.ceil(width / 38) * 19; at < width / 2; at += 19) {
        slats += `M${mid + at} ${bottom}H${mid + at + 15}L${mid + (at + 15) * depth} ${y}H${mid + at * depth}Z`;
    }
    return rect(x, y, width, bottom - y, '#261f1b') + `<path d="${slats}" fill="url(#slat)"/>`;
}

function band(x: number, width: number, color: string, pipe: string) {
    return rect(x, 0, width, 132, color) + [24, 102].map(y =>
        `<g opacity=".38">${rect(x, y + 6, width, 7, '#431a12')}</g>` + rect(x, y, width, 9, pipe)).join('');
}

function station(view: View, ceiling: number, bandTop: number, color: string, hanging = 0) {
    const { x, y, width, height } = view;
    const bandBottom = bandTop + 132;
    let art = `<defs>
        ${wash('slat', ['#665544', '#a98e75', '#653525'])}
        ${wash('rim', conduit)}
        <pattern id="masonry" patternUnits="userSpaceOnUse" width="236" height="108" y="${bandBottom}">
            ${rect(0, 0, 236, 108, '#aba293')}${rect(0, 0, 235, 107, '#ded8c9')}
            <path d="M0 107V0H235" fill="none" stroke="#f6f2e4"/>
        </pattern>
        <radialGradient id="ambient" cy=".32" r=".8"><stop stop-color="#fffcdf" stop-opacity=".25"/><stop offset="1" stop-color="#251811" stop-opacity=".31"/></radialGradient>
    </defs>`;
    art += rect(x, y, width, height, 'url(#masonry)');
    art += ceilingSlats(view, ceiling) + rect(x, ceiling, width, bandTop - ceiling, '#bfb6a3');
    art += rect(x, y, width, height, 'url(#ambient)');
    art += `<g transform="translate(0 ${bandTop})">${band(x, width, color, 'url(#rim)')}</g>`;
    if (hanging && y < 0) {
        for (const at of [hanging * 0.18, hanging * 0.82]) {
            art += rect(at - 3, y, 6, -y, '#181818') + rect(at - 2, y, 1, -y, '#66635d')
                + rect(at - 10, -5, 20, 5, '#151412');
        }
    }
    return art;
}

function suspended(width: number, height: number, face: string, accent = '#514c48'): BayPanel {
    return { width, height, face, background: view => station(view, 32, height + 14, accent, width) };
}

// BART's above-train name is a reflective metal insert between dark
// conduits. The eye-level name instead sits directly on the pale wall.
function stripe(sign: BaySign, measure: Measure): BayPanel {
    const width = 652;
    const color = sign.option === stripes[1] ? burgundy : orange;
    const span = Math.min(width - 40, Math.max(184, measure(sign.name, 65, 700, lettering) + 65));
    const left = (width - span) / 2;
    const face = `<defs>${wash('pipe', conduit)}
        <linearGradient id="reflection">
            <stop stop-color="#471f15" stop-opacity=".03"/><stop offset=".34" stop-color="#fff" stop-opacity=".16"/>
            <stop offset=".74" stop-color="#fff" stop-opacity=".02"/><stop offset="1" stop-color="#471f15" stop-opacity=".03"/>
        </linearGradient></defs>` + band(0, width, color, 'url(#pipe)')
        + [24, 102].map(y => rect(27, y - 1, 9, 11, '#392622') + rect(width - 36, y - 1, 9, 11, '#392622')).join('')
        + `<g opacity=".42">${rect(left + 2, 37, span, 68, '#3a140f')}</g>` + rect(left, 34, span, 67, color)
        + `<g opacity=".09">${rect(left, 34, span, 67, ivory)}</g>`
        + rect(0, 0, width, 132, 'url(#reflection)')
        + text(measure, sign.name, width / 2, 90, 65, span - 26, ivory, 700, 'middle', lettering);
    return { width, height: 132, face, background: view => station(view, 0, 0, color) };
}

function eyeLevel(sign: BaySign, measure: Measure): BayPanel {
    const lines = [sign.name, sign.detail, 'Station'].filter(Boolean);
    const width = Math.min(530, Math.max(248, ...lines.map(line => measure(line, 44, 700, lettering) + 30)));
    const height = lines.length * 48 + 18;
    const color = sign.option === stripes[1] ? burgundy : orange;
    const face = rect(0, 0, width, height, '#dcd7cb') + lines.map((line, i) =>
        text(measure, line, width / 2, 47 + 48 * i, 44, width - 20, '#383733', 700, 'middle', lettering)).join('');
    return { width, height, face, background: view => station(view, -177, -138, color) };
}

// The 1972–76 name boards have widely spaced capitals, a thick lower lip
// and thin ceiling hangers. They predate today's white backlit panels.
function classic(sign: BaySign, measure: Measure): BayPanel {
    const name = sign.name.toUpperCase();
    const tracked: Measure = (value, size, weight, family) => measure(value, size, weight, family) + value.length * 5;
    const width = Math.min(820, Math.max(578, tracked(name, 54, 400) + 110));
    const face = rect(0, 0, width, 100, '#222326') + rect(0, 92, width, 8, '#101010')
        + rect(0, 92, width, 1, '#67635e')
        + `<g letter-spacing="5">${text(tracked, name, width / 2, 66, 54, width - 54, ivory, 400, 'middle')}</g>`;
    const panel = suspended(width, 100, face);
    return { ...panel, background: view => `<defs><filter id="archive" color-interpolation-filters="sRGB">
        <feColorMatrix type="saturate" values="0"/>
    </filter></defs><g filter="url(#archive)">${panel.background(view)}</g>` };
}

const icons = {
    elevator: `<path d="M14 92V8M86 92V8M25 20 34 10 43 20M34 10V31M57 21 66 31 75 21M66 31V10" fill="none" stroke="currentColor" stroke-width="5"/>
        <path d="M22 37H78V89H22Z"/><g stroke="#fff" stroke-width="5" stroke-linecap="round" fill="none">
        <path d="M38 84V56H47V84M38 69H47M47 56 56 65 62 60M31 70V58L37 56"/><circle cx="42" cy="46" r="3"/></g>`,
    wheelchair: `<circle cx="39" cy="19" r="9"/><path d="M39 26 43 56H66L77 81 87 77M42 41H62M33 47A22 22 0 1 0 60 69" fill="none" stroke="currentColor" stroke-width="7"/>`,
    stairs: '<path d="M10 87H25V72H40V57H55V42H70V27H85V12" stroke="currentColor" fill="none" stroke-width="8"/>',
    escalator: `<circle cx="36" cy="30" r="8"/><path d="M36 40V62M12 89Q0 78 10 68H26L65 19H88Q101 28 90 41H74L36 89Z" stroke="currentColor" fill="none" stroke-width="6"/>`,
    train: `<path d="M18 64Q11 54 23 24Q25 15 36 15H64Q75 15 77 24Q89 54 82 64V77H73V86H64V77H36V86H27V77H18Z"/>
        <path d="M30 24H48V53H23ZM40 69H60V74H40Z" fill="white"/><circle cx="29" cy="63" r="5" fill="white"/><circle cx="71" cy="63" r="5" fill="white"/>`,
};

function icon(type: keyof typeof icons, x: number, y: number, size: number) {
    const access = type === 'wheelchair';
    const inverse = access || type === 'stairs' || type === 'escalator';
    const fill = inverse ? '#fff' : black;
    return `<g transform="translate(${x} ${y}) scale(${size / 100})" color="${fill}" fill="${fill}">
        <rect width="100" height="100" rx="4" fill="${access ? '#0757ae' : inverse ? black : ivory}"/>${icons[type]}</g>`;
}

function arrow(x: number, y: number, right: boolean, size: number, color: string) {
    return `<path transform="translate(${x} ${y}) scale(${(right ? -size : size) / 100} ${size / 100})" fill="${color}" d="M-50 0 -9 -43H18L-13 -10H48V10H-13L18 43H-9Z"/>`;
}

function lightbox(sign: BaySign, measure: Measure) {
    const width = 656;
    const plain = sign.option === 'Name only';
    let face = `<defs>${wash('lit', ['#d0d6dc', '#f4f7fa', '#fff', '#f7fbff', '#c4cbd0'])}</defs>` +
        rect(0, 0, width, 108, '#101012') + rect(8, 9, width - 16, 91, 'url(#lit)') +
        text(measure, sign.name, width / 2, 75, 65, width - (plain ? 44 : 252), black, 700, 'middle', lettering);
    if (!plain) for (const right of [false, true]) {
        const lift = right === (sign.option === 'Elevator right');
        const x = right ? width - 120 : 44;
        face += arrow(right ? width - 25 : 25, 78, right, 27, black)
            + icon(lift ? 'elevator' : 'stairs', x, 60, 36)
            + icon(lift ? 'wheelchair' : 'escalator', x + 40, 60, 36);
    }
    return suspended(width, 108, face, orange);
}

function platform(sign: BaySign, measure: Measure) {
    const right = sign.option.startsWith('Right');
    const air = sign.option.endsWith('SFO');
    const width = sign.detail ? 898 : 720;
    const height = sign.detail ? 164 : 100;
    const tile = right ? width - 85 : 18;
    const start = right ? 22 : (sign.line ? 101 : 22);
    const end = right && sign.line ? width - 101 : width - 22;
    let face = rect(0, 0, width, height, black);
    if (sign.line) face += rect(tile, 16, 67, 67, ivory) + text(measure, sign.line, tile + 33.5, 72, 60, 60, black, 700, 'middle', lettering);
    if (air) {
        const x = end - 28;
        face += `<path fill="${ivory}" transform="translate(${x} 14)" d="M-4 19V6Q0 -5 4 6V19L24 33V39L4 30V43L11 49V53L0 50 -11 53V49L-4 43V30L-24 39V33Z"/>`
            + text(measure, 'SFO', x, 84, 20, 52, ivory, 700, 'middle', lettering);
    }
    const limit = end - (air ? 62 : 0);
    for (const [i, line] of [sign.name, sign.detail].entries()) {
        face += text(measure, line, right ? limit : start, (sign.detail ? 64 : 71) + i * 70,
            sign.detail ? 53 : 58, limit - start, ivory, 700, right ? 'end' : 'start', lettering);
    }
    return suspended(width, height, face);
}

function transfer(sign: BaySign, measure: Measure) {
    const width = 600;
    const lines = [sign.name, sign.detail].filter(Boolean);
    const height = lines.length * 90 + 8;
    let face = rect(0, 0, width, height, '#0b0c12');
    if (lines.length > 1) face += rect(5, 93, width - 10, 2, ivory);
    lines.forEach((line, i) => {
        const right = (i === 1) !== (sign.option === 'Right first');
        face += arrow(right ? width - 40 : 40, 49 + i * 90, right, 52, ivory)
            + icon('train', right ? width - 138 : 74, 17 + i * 90, 64)
            + text(measure, line, right ? width - 160 : 160, 68 + i * 90, 55, width - 178, ivory, 700, right ? 'end' : 'start', lettering);
    });
    return suspended(width, height, face);
}

const downtown = 'https://www.bart.gov/news/articles/2010/news20101117';
const archive = 'https://www.bart.gov/50years/photos/';
const names = { optionLabel: 'Station color', options: stripes };

export const bartStyles: BayStyle[] = [
    {
        id: 'bart-stripe', family: 'stripe', title: 'Above the tracks', render: stripe, ...names,
        examples: [
            { title: 'Powell', name: 'Powell', source: downtown },
            { title: 'Montgomery', name: 'Montgomery', option: stripes[1],
                source: 'https://s.hdnux.com/photos/01/24/17/76/22085536/4/rawImage.jpg' },
        ],
    },
    {
        id: 'bart-eye', family: 'stripe', title: 'Eye level', render: eyeLevel, ...names, detailLabel: 'Second line',
        examples: [
            { title: 'Powell Street Station', name: 'Powell', detail: 'Street', source: 'https://images.squarespace-cdn.com/content/v1/5cc724c90490797bcbc46ffe/e0713353-4629-4119-9ca3-ee9c9e27c7de/powell%2Bst%2Bbart%2Bstation.jpg?format=1500w' },
            { title: 'Montgomery Street Station', name: 'Montgomery', detail: 'Street', option: stripes[1], source: downtown },
        ],
    },
    {
        id: 'bart-lightbox', family: 'lightbox', title: 'Backlit station name', render: lightbox,
        optionLabel: 'Exit directions', options: ['Elevator left', 'Elevator right', 'Name only'],
        examples: [
            { title: 'Powell · Lightbox', name: 'Powell', source: 'https://i.abcnewsfe.com/a/ac750661-432e-4b5a-9727-a0b21bf1ed28/powell-gty-er-240703_1720025545159_hpMain_16x9.jpg?w=1600' },
        ],
    },
    {
        id: 'bart-classic', family: 'lightbox', title: 'Original suspended sign', render: classic,
        examples: [
            { title: 'Lake Merritt · 1972', name: 'Lake Merritt', source: archive + '10' },
            { title: 'Powell · 1973', name: 'Powell', source: 'https://www.bart.gov/sites/default/files/images/50_years_basic_page/1973_Powell_Square.JPG' },
            { title: 'Embarcadero · 1976', name: 'Embarcadero', source: archive + '13' },
        ],
    },
    {
        id: 'bart-platform', family: 'bartWay', title: 'Platform destinations', render: platform,
        nameLabel: 'Destinations', detailLabel: 'Second line', lineLabel: 'Platform', lineLimit: 2,
        optionLabel: 'Platform number and airport', options: ['Left · SFO', 'Right · SFO', 'Left', 'Right'],
        examples: [
            { title: 'Daly City · SFO', name: 'Daly City, Millbrae', line: '1', source: 'https://www.bart.gov/news/articles/2024/news20240312' },
            { title: 'East Bay · Platform 2', name: 'Richmond, Antioch,', detail: 'Dublin/Pleasanton, Berryessa', line: '2', option: 'Left',
                source: 'https://s.hdnux.com/photos/01/21/22/54/21310260/4/rawImage.jpg' },
        ],
    },
    {
        id: 'bart-transfer', family: 'bartWay', title: 'Train directions', render: transfer,
        nameLabel: 'Destination', detailLabel: 'Second direction', optionLabel: 'Arrows', options: ['Left first', 'Right first'],
        examples: [
            { title: 'Fremont and Richmond', name: 'Fremont  Millbrae', detail: 'Richmond', source: 'https://s.hdnux.com/photos/07/23/67/1916388/14/rawImage.jpg' },
        ],
    },
    ...bartDisplays,
];
