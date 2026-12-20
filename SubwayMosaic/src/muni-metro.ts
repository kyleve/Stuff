import { escapeText, rect, text, wormPath, type BayPanel, type BaySign, type BayStyle, type Measure, type View } from './bay-art.ts';
import { gradient } from './sign-surface.ts';

function worm(x: number, y: number, width: number) {
    return `<path fill="#cd242f" transform="translate(${x} ${y}) scale(${width / 445})" d="${wormPath}"/>`;
}

function market(sign: BaySign, measure: Measure): BayPanel {
    const name = sign.name.toLowerCase();
    const blue = sign.option === 'Montgomery blue';
    const colors = blue ? ['#2159ae', '#1a54bb', '#154090'] : ['#cd2934', '#c71d2a', '#ac1622'];
    const width = Math.min(1150, Math.max(780, 242 + measure(name, 86, 300)));
    const height = sign.detail ? 314 : 154;
    const center = width / 2;
    const label = sign.detail.toUpperCase();
    const length = Math.min(width - 185, measure(label, 39, 800) + label.length * 13);
    const arrow = blue ? `<circle cx="${center - length / 2 - 12}" cy="168" r="20" fill="#15161a"/>
        <path transform="translate(${center - length / 2 - 12} 168)" fill="white" d="M-14 0 -2 -12 2 -8 -3 -3H13V3H-3L2 8 -2 12Z"/>` : '';
    // The name strip and boarding marker share one wall panel. Keep both
    // inside the exported bounds even with the surrounding wall removed.
    const boarding = label ? `<g transform="translate(0 80)"><rect x="${center - length / 2 - 55}" y="140" width="${length + 110}" height="56" rx="28"
        fill="${blue ? '#bf2331' : 'none'}" stroke="#36191d" stroke-width="3"/>${arrow}
        <text x="${center + (blue ? 19 : 0)}" y="182" text-anchor="middle" font-size="39" font-weight="800"
        stroke="#f8dfcb" stroke-width="2.2" paint-order="stroke" fill="#231c1d" textLength="${length}"
        lengthAdjust="spacingAndGlyphs" letter-spacing="13">${escapeText(label)}</text></g>` : '';
    const face = `<defs>${gradient('band', colors, true)}${gradient('strip', ['#21191e', '#0e0f11', '#22191b'])}</defs>`
        + rect(0, 0, width, height, 'url(#band)') + rect(1, 0, 1.3, height, '#301a274d')
        + rect(width - 2, 0, 2, height, '#201e2766') + rect(37, 26, width - 74, 103, '#70201a55')
        + rect(38, 27, width - 76, 100, 'url(#strip)') + rect(39, 28, width - 78, 1.1, '#fff4de33')
        + worm(68, 52, 103) + text(measure, name, 187, 98, 86, width - 242, '#fffaf3', 300) + boarding;
    function background(view: View) {
        const { x, y, width: span, height: rise } = view;
        return `<defs>${gradient('porcelain', ['#a9a49b', '#fffcf6', '#d2c9bd'], true)}
            ${gradient('rail', ['#736e66', '#262222', '#433c3a', '#110e0e'], true)}
            <pattern id="clamps" width="268" height="16" patternUnits="userSpaceOnUse">
                ${rect(44, 0, 15, 15, '#231d1a')}${rect(45, 1, 3, 14, '#65534c')}
                <circle cx="54" cy="5" r="2.5" fill="#6a6053"/>
            </pattern></defs>`
            + rect(x, y, span, rise, 'url(#porcelain)') + rect(-1, y, 2, rise, '#60585745')
            + rect(width - 1, y, 2, rise, '#60585745') + rect(x, 0, span, height, 'url(#band)')
            + rect(x, -85, span, 4, '#553d3830') + rect(x, -75, span, 2, '#43383526')
            + rect(x, -16, span, 17, '#45322a29') + rect(x, -10, span, 11, 'url(#rail)')
            + rect(x, -16, span, 16, 'url(#clamps)')
            + rect(x, -1, span, 2, '#ffe3cd') + rect(x, height, span, 2, '#6d6462');
    }
    return { width, height, face, background };
}

function central(sign: BaySign, measure: Measure): BayPanel {
    const name = [sign.name, sign.detail].filter(Boolean).join(' ');
    const width = Math.min(1480, Math.max(880, measure(name, 55, 500) + 218));
    const face = `<defs>${gradient('acrylic', ['#dfded9', '#fffefa', '#f4f5f1', '#d5d4ce'], true)}</defs>`
        + rect(0, 0, width, 100, '#100f11') + rect(2, 1, width - 4, 1, '#726d68')
        + rect(7, 7, width - 14, 86, 'url(#acrylic)')
        + worm(28, 25, 104) + text(measure, name, 171, 69, 55, width - 210, '#18191c', 500);
    function background(view: View) {
        const { x, y, width: span, height } = view;
        // One open section of the perforated wall exposes the utility
        // conduits. Offset the pattern by the recess so the joints line up.
        return `<defs>
            ${gradient('pipe', ['#100e0c', '#453e36', '#68635a', '#4f483e', '#26231e', '#141311', '#060605'], true)}
            <pattern id="holes" width="32" height="32" patternUnits="userSpaceOnUse">
                <circle cx="8" cy="8" r="5" fill="#282726"/><circle cx="24" cy="24" r="5" fill="#282726"/>
            </pattern>
            <pattern id="panels" width="${width + 80}" height="324" x="-40" y="-104" patternUnits="userSpaceOnUse">
                ${rect(7, 7, width + 66, 310, '#eeece6')}${rect(32, 32, width + 16, 256, 'url(#holes)')}
            </pattern></defs>`
            + rect(x, y, span, height, '#161412') + rect(x, y, span, height, 'url(#panels)')
            + rect(-40, -104, width + 80, 324, '#171614')
            + [-81, -48, 117, 153].map(top => rect(-30, top, width + 60, 33, 'url(#pipe)')).join('')
            + rect(width * 0.76, -81, 12, 267, '#76756b') + rect(width * 0.76 + 2, -81, 3, 267, '#bdbdb5')
            + rect(width * 0.66, 122, 27, 8, '#cca442') + rect(width * 0.69, 122, 17, 8, '#cbc6b2')
            + [6, 13, 22].map(offset => rect(-3, offset, width + 7, 100, '#0000003d')).join('');
    }
    return { width, height: 100, face, background };
}

function castro(sign: BaySign, measure: Measure): BayPanel {
    const name = sign.name.toUpperCase();
    const length = measure(name, 45, 700);
    const height = Math.max(216, Math.min(334, length + 22));
    const width = 48;
    const ink = '#ac401a';
    const polished = sign.option !== 'Brushed';
    const steel = polished ? ['#343338', '#efece3', '#aea89e', '#dedad2', '#7c827e', '#292e31', '#fff9e7', '#484847']
        : ['#6d6a66', '#c0bfb5', '#eae9df', '#919897'];
    // Castro has a second, horizontal inscription in the counter of the O.
    const counter = (height - length + measure('O', 45, 700)) / 2;
    const inset = name.endsWith('O') && length < height ? rect(13, counter - 3, 22, 6, ink)
        + text(measure, name, 24, counter + 1.6, 4.5, 21, '#f2bb85', 700, 'middle') : '';
    const face = `<defs>
        ${gradient('steel', steel)}
        ${gradient('reflection', ['#786459', '#f7ead6', '#beb4a5', '#aca48f', '#615d56', '#898986', '#363837'], true)}
        </defs>` + rect(0, 0, width, height, 'url(#steel)')
        + (polished ? `<g opacity=".82">${rect(4, 0, 40, height, 'url(#reflection)')}</g>` : '')
        + `<g transform="translate(0 ${height}) rotate(-90)">
            ${text(measure, name, height / 2, 40, 45, height - 22, ink, 700, 'middle')}
        </g>` + inset;
    function background(view: View) {
        const { x, y, width: span, height: rise } = view;
        const floor = height * 0.76;
        return `<defs>
            <radialGradient id="lamp" cy="0" r="1"><stop stop-color="#ffdcc0" stop-opacity=".68"/><stop offset=".7" stop-color="#5a2318" stop-opacity="0"/></radialGradient>
            <pattern id="brick" width="19" height="27" patternUnits="userSpaceOnUse">
                ${['#894e3b', '#7a4033', '#854433'].map((color, i) => rect(i * 6.33, 0, 6, 26.5, color)).join('')}
            </pattern>
            <pattern id="lamps" width="178" height="${floor}" patternUnits="userSpaceOnUse">
                ${rect(0, 0, 178, floor, 'url(#lamp)')}<ellipse cx="89" cy="10" rx="7" ry="2" fill="#fff8e4"/>
            </pattern></defs>`
            + rect(x, y, span, rise, '#282526') + rect(x, 0, span, floor, '#58322b')
            + rect(x, 0, span, floor, 'url(#brick)') + rect(x, 0, span, floor, 'url(#lamps)')
            + rect(x, -8, span, 6, '#fba421') + rect(x, -8, span, 1, '#ffdc86')
            + rect(x, floor, span, 15, '#b98d74') + rect(x, floor + 15, span, 7, '#ffcf58')
            + rect(x, floor + 22, span, 15, '#181819') + rect(x, floor + 50, span, 5, '#494847')
            + rect(-2, y, width + 4, rise, '#272524') + rect(0, y, width, rise, 'url(#steel)')
            + (polished ? `<g opacity=".82">${rect(4, y, 40, -y, '#786459')}${rect(4, height, 40, rise, '#363837')}</g>` : '');
    }
    return { width, height, face, background };
}

function cable(sign: BaySign, measure: Measure): BayPanel {
    const gold = sign.option === 'Gold';
    const family = 'Georgia, Times New Roman, serif';
    const length = Math.min(1420, measure(sign.name, 78, 700, family) * 1.58);
    const face = `<defs>${gradient('brass', ['#72502d', '#ffdf8b', '#bb8238', '#533323'])}</defs>`
        + rect(0, 0, 1560, 100, '#39281e') + rect(5, 5, 1550, 90, gold ? '#ffcd5e' : '#67212c')
        + [5, 1517].map(left => rect(left, 0, 38, 100, 'url(#brass)')
            + `<circle cx="${left + 18}" cy="48" r="6" fill="#4a3124"/>`).join('')
        + `<text x="780" y="76" text-anchor="middle" font-family="${family}" font-size="78" font-weight="700"
            letter-spacing="9" textLength="${length}" lengthAdjust="spacingAndGlyphs" fill="${gold ? '#302319' : '#ffd657'}">${escapeText(sign.name)}</text>`;
    function background(view: View) {
        const { x, y, width, height } = view;
        const paint = gold ? '#591b20' : '#133d34';
        return `<defs>
            ${gradient('glass', ['#222224', '#374748', '#2c3335', '#495d62', '#232828'])}
            <pattern id="clerestory" width="400" height="202" patternUnits="userSpaceOnUse">
                ${rect(0, 0, 400, 202, '#885728')}${rect(12, 11, 376, 180, 'url(#glass)')}
            </pattern>
            <pattern id="windows" width="390" height="400" patternUnits="userSpaceOnUse" y="176">
                ${rect(0, 0, 390, 400, '#da9744')}
                <path d="M25 59 Q195 -1 365 59 V380 H25Z" stroke="#704224" stroke-width="11" fill="url(#glass)"/>
                ${rect(0, 0, 9, 400, 'url(#brass)')}${rect(14, 4, 4, 387, '#f5cb7a')}
            </pattern></defs>`
            + rect(x, y, width, height, '#ccdeea') + rect(x, -141, width, 27, '#efe4c9')
            + rect(x, -118, width, 243, 'url(#clerestory)') + rect(x, -117, width, 21, '#3a2719')
            + rect(x, 100, width, height, paint) + rect(x, 102, width, 31, '#eed8b9')
            + rect(x, 128, width, 6, '#885c35') + rect(x, 146, width, 8, '#e4b354')
            + rect(x, 176, width, 400, 'url(#windows)') + rect(x, 584, width, 6, '#e4b354')
            + rect(x, 817, width, 8, '#e4b354') + rect(x, 833, width, 36, '#eed8b9');
    }
    return { width: 1560, height: 100, face, background };
}

export const metroStyles: BayStyle[] = [
    {
        id: 'muni-market', family: 'metro', title: 'Market Street', render: market,
        optionLabel: 'Wall band', options: ['Powell red', 'Montgomery blue'], detailLabel: 'Boarding label',
        examples: [
            { title: 'Powell', name: 'Powell', detail: 'Boarding zone',
                source: 'https://metrorouteatlas.net/blog/postcontent/img/20210521a-1.png' },
            { title: 'Montgomery', name: 'Montgomery', detail: 'Boarding zone', option: 'Montgomery blue',
                source: 'https://urbanrail.net/am/snfr/pix/sf-muni-montgomery.htm' },
        ],
    },
    {
        id: 'muni-central', family: 'metro', title: 'Central Subway', render: central, detailLabel: 'Second name',
        examples: [
            { title: 'Chinatown - Rose Pak', name: 'Chinatown - Rose Pak', detail: '華埠 - 白蘭站',
                source: 'https://lahueandassociates.com/sfmta-central-subway/' },
        ],
    },
    {
        id: 'muni-castro', family: 'column', title: 'Castro', render: castro,
        optionLabel: 'Finish', options: ['Polished', 'Brushed'],
        examples: [{ title: 'Castro', name: 'Castro', source: 'https://www.sfmta.com/projects/muni-metro-station-enhancements' }],
    },
    {
        id: 'muni-cable', family: 'stop', title: 'Roof board', render: cable,
        nameLabel: 'Destination', optionLabel: 'Board color', options: ['Maroon', 'Gold'],
        examples: [
            { title: 'Powell & Hyde', name: 'POWELL & HYDE Sts.',
                source: 'https://www.sfmta.com/files/teaser-images/2017/11/powell_street_turn_around_resize.jpg' },
            { title: 'Powell & Mason', name: 'POWELL & MASON Sts.', option: 'Gold',
                source: 'https://www.sfmta.com/sites/default/files/teaser-images/2019/09/img_9411.jpg' },
        ],
    },
];
