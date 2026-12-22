import { rect, type BayPanel, type BaySign, type BayStyle, type Measure, type View } from '../bay/bay-art.ts';
import { bartDisplays } from './bart-displays.ts';
import { enamel, foldedEdge, gradient, screw } from '../board-material.ts';
import type { Lighting } from '../../rendering/lighting.ts';
import { setLine } from '../lettering.ts';
import { modern, original } from './lettering.ts';

const ivory = '#fffef7';
const black = '#101319';
const orange = '#d54f22';
const burgundy = '#803046';
const stripes = ['Powell orange', 'Montgomery burgundy'];

// The pitch at the wall stays fixed. Extend each slat toward the viewer
// from there, keeping its lit edge aligned as a wallpaper gains headroom.
function ceilingSlats({ x, y, width }: View, bottom: number, hanging: boolean) {
    if (y >= bottom) return '';
    const mid = x + width / 2;
    const depth = 1 + (bottom - y) / 590;
    const pitch = hanging ? 218 : 13;
    const gap = hanging ? 28 : 2;
    const top = (at: number) => (mid + at * depth).toFixed(1);
    let joints = '';
    let edges = '';
    for (let at = -Math.ceil(width / 2 / pitch) * pitch; at < width / 2; at += pitch) {
        const start = `M${(mid + at).toFixed(1)} ${bottom}`;
        joints += `${start}h${gap}L${top(at + gap)} ${y}H${top(at)}Z`;
        edges += `${start}L${top(at)} ${y}`;
    }
    return rect(x, y, width, bottom - y, 'url(#soffit)') +
        `<path d="${joints}" fill="url(#joints)"/><path d="${edges}" stroke="#ffecbe5c" fill="none"/>` +
        rect(x, bottom - 5, width, 6, '#2817108a') + rect(x, bottom - 1, width, 1.25, '#180d0c');
}

// A single length of tubing and its two clips repeat along the platform.
// The face and the wall can be drawn separately but their joints must meet.
function band(x: number, width: number, color: string, id: string) {
    const tubes = [24, 102].map(top =>
        rect(0, top + 5, 588, 10, '#290e0a57') + rect(0, top + 7, 588, 5, '#21100c8a')
        + rect(0, top, 588, 9, `url(#${id}-tube)`) + rect(0, top + 1.2, 588, .6, '#d1a98b57')
        + rect(27, top - 2, 12, 16, '#250b0466') + rect(27, top - 1, 9, 11, `url(#${id}-clip)`)
        + rect(28, top - 1, 1, 11, '#ebae7b40') + screw(32, top + 4, 1.2)).join('');
    return `<defs>
        ${gradient(id + '-tube', ['#1e1916', '#5f473b', '#221710', '#0e0b0a', '#090807', '#37251c'], true)}
        ${gradient(id + '-clip', ['#2e2421', '#806553', '#3c2b22', '#1d1410', '#2f1e18'], true)}
        ${gradient(id + '-shade', ['#14090280', '#ffdc9c12', '#ffffea18', '#4c1c0c29', '#00000036'], true)}
        <pattern id="${id}" patternUnits="userSpaceOnUse" width="588" height="132">
            ${rect(0, 0, 588, 132, color)}${rect(0, 0, 588, 132, `url(#${id}-shade)`)}
            ${rect(31, 0, 1.5, 132, '#471a1470')}${rect(32.5, 0, .65, 132, '#ffcf8880')}${tubes}
        </pattern>
    </defs>` + rect(x, 0, width, 132, `url(#${id})`);
}

function station(
    view: View, ceiling: number, bandTop: number, color: string, light: Lighting = 'station',
    hanging?: Pick<BayPanel, 'width' | 'height'>,
) {
    const { x, y, width, height } = view;
    const bandBottom = bandTop + 132;
    const lamp = light === 'sunset' ? '#ffc183' : light === 'night' || light === 'daylight' ? '#d7ecff' : '#ffefcb';
    let art = `<defs>
        ${gradient('soffit', ['#746252', '#b8987a', '#734e37'], true)}
        ${gradient('joints', ['#403630', '#725645', '#301910'], true)}
        ${gradient('hanger', ['#161312', '#5b5551', '#171413', '#080708'])}
        ${gradient('cap', ['#65605a', '#282525', '#12110f'], true)}
        ${gradient('lintel', ['#4a3626', '#9c8166', '#c3af8f', '#ac8b72'], true)}
        ${gradient('sandstone', ['#beb096', '#dfd5bd', '#c7bca7'], true)}
        <pattern id="masonry" patternUnits="userSpaceOnUse" width="560" height="256" x="${x + width / 2 - 280}" y="${bandBottom}">
            ${rect(0, 0, 560, 256, '#9a8d7b')}${rect(0, 0, 558, 254, 'url(#sandstone)')}
            <path d="M0 254V0H558" fill="none" stroke="#ede1cb"/>
        </pattern>
        <radialGradient id="lamp"><stop stop-color="${lamp}" stop-opacity=".72"/>
            <stop offset=".4" stop-color="${lamp}" stop-opacity=".21"/><stop offset="1" stop-color="${lamp}" stop-opacity="0"/>
        </radialGradient>
    </defs>`;
    art += rect(x, y, width, height, 'url(#masonry)') + ceilingSlats(view, ceiling, !!hanging)
        + rect(x, ceiling, width, bandTop - ceiling, 'url(#lintel)')
        + `<g transform="translate(0 ${bandTop})">${band(x, width, color, 'raceway')}</g>`
        + rect(x, bandBottom, width, 3, '#251a144f');
    for (const at of [x + width / 2 - 326, x + width / 2 + 350]) {
        art += `<ellipse cx="${at}" cy="${ceiling - 82}" rx="200" ry="184" fill="url(#lamp)"/>`
            + rect(at - 61, ceiling - 96, 122, 9, '#584a3b') + rect(at - 56, ceiling - 94, 112, 9, lamp)
            + rect(at - 54, ceiling - 92, 108, 6, '#fff');
    }
    if (hanging && y < 0) {
        for (const at of [hanging.width * .18, hanging.width * .82]) {
            art += rect(at - 3, y, 6, -y, 'url(#hanger)') + rect(at - 5, -13, 10, 8, 'url(#hanger)')
                + rect(at - 13, -7, 26, 7, 'url(#cap)') + screw(at - 8, -4, 1.6) + screw(at + 8, -4, 1.6);
        }
        art += rect(2, 4, hanging.width + 3, hanging.height + 4, '#1a120f46')
            + rect(1, 2, hanging.width + 1, hanging.height + 2, '#110b098c');
    }
    return art;
}

function suspended(sign: BaySign, width: number, height: number, face: string): BayPanel {
    const lit = sign.style === 'bart-lightbox';
    const finish = lit ? '' : enamel(width, height, sign.lighting);
    return {
        width, height, face: face + finish + foldedEdge(width, height),
        background: view => station(view, 32, height + 14, lit ? orange : '#514c48', sign.lighting, { width, height }),
    };
}

function tallCapitals(value: string) {
    return /\p{Lu}\p{M}/u.test(value.normalize('NFD'));
}

// BART's above-train name is a reflective metal insert between dark
// conduits. The eye-level name instead sits directly on the pale wall.
function stripe(sign: BaySign, measure: Measure): BayPanel {
    const width = 652;
    const color = sign.option === stripes[1] ? burgundy : orange;
    // Keep the tails of g and y above the lower conduit on Montgomery.
    const tails = /[gjpqyQ(),]/.test(sign.name);
    const cap = (tails ? 41 : 46) - (tallCapitals(sign.name) ? 7 : 0);
    const name = setLine(modern, sign.name, cap, measure, width - 80);
    const span = Math.max(184, name.width + 76);
    const left = (width - span) / 2;
    const face = band(0, width, color, 'stripe')
        + rect(left + 2, 37, span, 67, '#3a140f88') + rect(left, 34, span, 67, color)
        + rect(left, 34, span, 67, '#fffef712') + rect(left, 34, span, 3, '#390a0066')
        + rect(left, 36, 1.3, 65, '#fff9df73') + rect(left, 100, span, 1, '#3a140f80')
        + name.draw(width / 2, tails ? 84 : 90, ivory)
        + `<g transform="translate(${left} 34)">${enamel(span, 67, sign.lighting)}</g>`;
    return { width, height: 132, face, background: view => station(view, 0, 0, color, sign.lighting) };
}

function eyeLevel(sign: BaySign, measure: Measure): BayPanel {
    const lines = [sign.name, sign.detail, 'Station'].filter(Boolean).map(value => setLine(modern, value, 32, measure, 494));
    const width = Math.max(...lines.map(line => line.width)) + 36;
    // Leave room between a descender in the name and an accent on
    // the next line without moving the top or bottom margins.
    const leading = tallCapitals(sign.detail) ? 9 : 0;
    const height = lines.length * 48 + leading + 18;
    const color = sign.option === stripes[1] ? burgundy : orange;
    const face = rect(0, 0, width, height, '#dcd7cb') + lines.map((line, i) =>
        line.draw(width / 2, 47 + 48 * i + (i ? leading : 0), '#383733')).join('');
    return {
        width, height, face: face + enamel(width, height, sign.lighting) + foldedEdge(width, height),
        background: view => station(view, -177, -138, color, sign.lighting) + rect(1, 2, width + 2, height + 2, '#2c1e144f'),
    };
}

// The 1972–76 name boards have widely spaced capitals, a thick lower lip
// and thin ceiling hangers. They predate today's white backlit panels.
function classic(sign: BaySign, measure: Measure): BayPanel {
    const name = setLine(original, sign.name.toUpperCase(), 41, measure, 710);
    const width = Math.max(645, name.width + 110);
    const face = rect(0, 0, width, 100, '#222326') + rect(0, 92, width, 8, '#101010')
        + rect(0, 92, width, 1, '#67635e')
        + name.draw(width / 2, 66, ivory);
    const panel = suspended(sign, width, 100, face);
    // WebKit can antialias the boundary of a filtered group. A solid
    // backing keeps the outermost wallpaper pixels opaque.
    return { ...panel, background: view => rect(view.x, view.y, view.width, view.height, '#838383') +
        `<defs><filter id="archive" color-interpolation-filters="sRGB">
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
    // The lit area in the Powell photograph is about nine squares wide
    // per square of height, using the wheelchair pictogram for scale.
    const width = 656;
    const plain = sign.option === 'Name only';
    // The fluorescent tubes are visible as two broad lobes inside the
    // diffuser. Keep the falloff at the ends inside the aluminum bezel.
    let face = `<defs>
        ${gradient('housing', ['#171615', '#4b4643', '#151415', '#090809', '#292929'], true)}
        ${gradient('lit', ['#b0b8ba', '#ecf2f4', '#fff', '#f6f9ff', '#e3ecf2', '#f2f9ff', '#fff', '#e7eef0', '#a7afb7'], true)}
        <linearGradient id="diffuser">
            <stop stop-color="#2b313d" stop-opacity=".45"/><stop offset=".03" stop-color="#404759" stop-opacity=".11"/>
            <stop offset=".14" stop-color="#fffce6" stop-opacity=".25"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/>
            <stop offset=".97" stop-color="#404759" stop-opacity=".08"/><stop offset="1" stop-color="#162232" stop-opacity=".48"/>
        </linearGradient>
    </defs>` + rect(0, 0, width, 88, 'url(#housing)') + rect(2, 6, width - 4, 76, '#171614')
        + rect(6, 7, width - 12, 73, '#0a0a0a') + rect(8, 9, width - 16, 71, 'url(#lit)')
        + rect(8, 9, width - 16, 71, 'url(#diffuser)') + rect(7, 80, width - 14, 1, '#787b7c')
        + rect(0, 3, width, 1, '#f6e6d24a')
        + setLine(modern, sign.name, 36.5, measure, width - (plain ? 44 : 246)).draw(width / 2, 60, black);
    if (!plain) for (const right of [false, true]) {
        const lift = right === (sign.option === 'Elevator right');
        const x = right ? width - 111 : 47;
        face += arrow(right ? width - 25 : 25, 62, right, 24, black)
            + icon(lift ? 'elevator' : 'stairs', x, 47, 30)
            + icon(lift ? 'wheelchair' : 'escalator', x + 34, 47, 30);
    }
    for (const side of [4, width - 4]) {
        for (const top of [12, 76]) face += screw(side, top, 1.55);
    }
    return suspended(sign, width, 88, face);
}

function platform(sign: BaySign, measure: Measure) {
    const right = sign.option.startsWith('Right');
    const air = sign.option.endsWith('SFO');
    // Both sizes have the same line length. On the short board the
    // airport symbol follows the name, leaving a black field beyond it.
    const width = 900;
    const height = sign.detail ? 178 : 108;
    const tile = right ? width - 84 : 20;
    const start = sign.line && !right ? 110 : 22;
    const end = sign.line && right ? width - 110 : width - 22;
    const limit = end - (air ? 80 : 0);
    let face = rect(0, 0, width, height, black);
    if (sign.line) {
        const cap = /^[A-Z0-9]+$/.test(sign.line) ? 45 : 32;
        face += rect(tile, 21, 64, 64, ivory)
            + setLine(modern, sign.line, cap, measure, 54).draw(tile + 32, 53 + Math.floor(cap / 2), black);
    }
    const name = setLine(modern, sign.name, 39, measure, limit - start);
    const detail = setLine(modern, sign.detail, 39, measure, limit - start);
    if (air) {
        // The SFO label hangs just below row one. Keep the whole marker
        // clear of the next line, including accents on capitals.
        const x = right ? end - 26 : start + Math.max(name.width, detail.width) + 54;
        face += `<path fill="${ivory}" transform="translate(${x} 21)" d="M-4 19V6Q0 -5 4 6V19L24 33V39L4 30V43L11 49V53L0 50 -11 53V49L-4 43V30L-24 39V33Z"/>`
            + setLine(modern, 'SFO', 14, measure, 52).draw(x, 91, ivory);
    }
    const x = right ? limit : start;
    const align = right ? 'end' : 'start';
    face += name.draw(x, sign.detail ? 70 : 73, ivory, align);
    face += detail.draw(x, 134, ivory, align);
    return suspended(sign, width, height, face);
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
            + setLine(modern, line, 39, measure, width - 178)
                .draw(right ? width - 160 : 160, 68 + i * 90, ivory, right ? 'end' : 'start');
    });
    return suspended(sign, width, height, face);
}

const downtown = 'https://www.bart.gov/news/articles/2010/news20101117';
const archive = 'https://www.bart.gov/50years/photos/';
const urbanRail = 'https://www.urbanrail.net/am/snfr/pix/BART-';
const eastBay = 'https://s.hdnux.com/photos/01/21/22/54/21310260/4/rawImage.jpg';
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
            { title: 'Civic Center', name: 'Civic Center', source: urbanRail + 'Civic-Center-01.JPG' },
            { title: 'Downtown Berkeley', name: 'Berkeley', source: urbanRail + 'Berkeley-06.JPG' },
            { title: 'Fremont', name: 'Fremont', source: urbanRail + 'Fremont-02.JPG' },
            { title: 'Richmond', name: 'Richmond', source: urbanRail + 'Richmond-01.JPG' },
        ],
    },
    {
        id: 'bart-platform', family: 'bartWay', title: 'Platform destinations', render: platform,
        nameLabel: 'Destinations', detailLabel: 'Second line', lineLabel: 'Platform', lineLimit: 2,
        optionLabel: 'Platform number and airport', options: ['Left · SFO', 'Right · SFO', 'Left', 'Right'],
        examples: [
            { title: 'Daly City · SFO', name: 'Daly City, Millbrae', line: '1', source: 'https://www.bart.gov/news/articles/2024/news20240312' },
            { title: 'East Bay · Platform 2', name: 'Richmond, Antioch,', detail: 'Dublin/Pleasanton, Berryessa', line: '2', option: 'Left',
                source: eastBay },
            { title: 'Dublin/Pleasanton · Platform 1', name: 'Dublin/Pleasanton', line: '1', option: 'Left',
                source: 'https://sfbayca.com/2022/03/16/bart-station-reopens-after-second-track-fatality-this-year/' },
            { title: 'Millbrae · Platform 1', name: 'Daly City, Millbrae', line: '1', option: 'Right · SFO', source: eastBay },
            { title: 'East Bay · Pittsburg/Bay Point', name: 'Richmond, Pittsburg/Bay Point,', detail: 'Dublin/Pleasanton, Fremont',
                option: 'Right', source: 'https://s.hdnux.com/photos/47/63/63/10435790/4/rawImage.jpg' },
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
