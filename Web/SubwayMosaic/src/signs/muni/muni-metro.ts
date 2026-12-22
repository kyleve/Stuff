import { escapeText, rect, text, wormPath, type BayPanel, type BaySign, type BayStyle, type Measure, type View } from '../bay/bay-art.ts';
import { foldedEdge, screw } from '../board-material.ts';
import { gradient } from '../sign-surface.ts';
import type { Lighting } from '../../rendering/lighting.ts';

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
    // The condensed lettering on the tunnel wall leaves a clear margin
    // after the second name. Measure both scripts as a single line.
    const width = Math.min(1480, Math.max(900, 222 + measure(name, 57, 400) * .89));
    const face = rect(0, 0, width, 100, '#17161a') + rect(5, 5, width - 10, 90, '#f6f7fb')
        + worm(23, 28, 90) + text(measure, name, 149, 70, 57, width - 232, '#171620', 400);
    function background(view: View) {
        const { x, y, width: span, height } = view;
        const bay = width + 128;
        return `<defs>
            ${gradient('pipe', ['#151515', '#3a3937', '#272627', '#161618', '#09090a', '#141416'], true)}
            ${gradient('tunnel', ['#262428', '#55504c', '#282727', '#151315'], true)}
            <pattern id="holes" width="40" height="40" patternUnits="userSpaceOnUse">
                <circle cx="10" cy="10" r="7" fill="#242323"/><circle cx="30" cy="30" r="7" fill="#242323"/>
            </pattern>
            <pattern id="panels" width="${bay}" height="296" x="-64" y="-72" patternUnits="userSpaceOnUse">
                ${rect(6, 7, bay - 12, 282, '#eeece6')}${rect(26, 28, bay - 52, 240, 'url(#holes)')}
            </pattern></defs>`
            + rect(x, y, span, height, '#161412') + rect(x, y, span, height, 'url(#panels)')
            + rect(-64, -72, bay, 296, 'url(#tunnel)')
            + [0.16, 0.79].map(at => rect(width * at, -72, 6, 296, '#191a1f')).join('')
            + [-55, 101, 143, 185].map((top, i) => {
                const size = i ? 40 : 17;
                return rect(-64, top, bay, size, 'url(#pipe)')
                    + rect(width * .74 + i * 5, top, 9, size, '#716d62')
                    + rect(width * .74 + i * 5, top + 5, 9, 4, '#9a9991');
            }).join('')
            + rect(width * .63, 119, 36, 9, '#ccc5a8') + rect(width * .67, 119, 19, 13, '#e7ac2a')
            + rect(-3, 10, width + 7, 100, '#00000066');
    }
    return { width, height: 100, face, background };
}

// Keep the painted reflection on the same sightline as the platform in
// the 3D scene, using world coordinates for the edge and both rail heads.
export const castroTrack = {
    edgeY: -.307, edgeZ: -3.47, railY: -1.01, rails: [-2.67, -1.05],
};

// Taller edited names extend the sheet above and below the reflection.
// Painting the lettering last keeps the orange vinyl matte.
function castroSteel(height: number, polished: boolean, light: Lighting = 'station') {
    const night = light === 'night';
    const warm = light === 'sunset';
    const lamp = warm ? '#ffb265' : light === 'daylight' ? '#c1ddff' : '#fff8dc';
    const sky = night ? '#343947' : warm ? '#cf9273' : light === 'daylight' ? '#91bad5' : '#837668';
    const rolled = gradient('rolled', ['#171619', '#c5b199', '#655448', lamp, '#625248', '#2c2424', '#ffffff65']);
    const steel = polished
        ? gradient('mirror', [sky, '#382e2a', '#775445', '#15161a', '#191b1d', '#56585a'], true)
        : gradient('steel', ['#6d6a66', '#b3b3b1', '#e4e1d7', '#919897']);
    // The straight-on pylon camera sits six world units from the post.
    const project = (y: number, z: number) => height / 2 - y * 600 / (6 - z);
    const edge = project(castroTrack.edgeY, castroTrack.edgeZ);
    const rails = castroTrack.rails.map(z => {
        const y = project(castroTrack.railY, z);
        return `<path stroke="#b5b6b4" stroke-width="1.2" opacity=".47" fill="none"
            d="M0 ${y - 47}Q5 ${y} 11 ${y}L46 ${y + 1}Q53 ${y} 56 ${y - 44}"/>`;
    }).join('');
    const ceiling = night ? '#948b80' : lamp;
    return `<defs>${steel}${rolled}
        ${gradient('rail-edge', ['#574c25', '#dbc764', '#edd069', '#c5b75e', '#5e492c'])}
    </defs>
    ${rect(0, 0, 56, height, polished ? 'url(#mirror)' : 'url(#steel)')}
    <g opacity="${polished ? 1 : .24}">
        <path fill="${ceiling}" opacity=".42" d="M5 0H50L48 47Q28 24 7 57Z"/>
        <path fill="#382e29" d="M5 40L21 0H24L5 51ZM5 60L48 14V18L6 67Z"/>
        <path fill="#231e1f" opacity=".68" d="M5 69Q24 58 51 42L51 82Q25 77 5 91Z"/>
        <path fill="#a9a397" d="M4 67L52 40L52 46L4 74Z"/>
        <path fill="${lamp}" d="M27 4L33 2 22 29 17 31ZM34 31L47 19 47 21 35 33Z"/>
        <g transform="translate(0 ${edge})">
            <path fill="#95806b" d="M5 -19H51V2H5Z"/>
            <path fill="#302b2a" opacity=".85" d="M6 -20H50V-16H6Z"/>
            <path stroke="${lamp}" stroke-width=".6" opacity=".67" fill="none" d="M6 -15H46L52 -28"/>
            <path fill="url(#rail-edge)" d="M0 -39Q6 -4 11 -4H46Q52 -4 56 -44V-33Q52 5 46 5H10Q5 5 0 -33Z"/>
        </g>
        ${rails}
        <path fill="${lamp}" opacity=".16" d="M0 24L19 0H27L0 151ZM44 0H55L49 208Z"/>
    </g>
    ${rect(0, 0, 7, height, 'url(#rolled)')}
    <g transform="translate(56 0) scale(-1 1)">${rect(0, 0, 7, height, 'url(#rolled)')}</g>`;
}

function castro(sign: BaySign, measure: Measure): BayPanel {
    const name = sign.name.toUpperCase();
    const length = measure(name, 50, 700);
    const height = Math.max(224, Math.min(358, length + 28));
    const width = 56;
    const ink = '#bd501e';
    const polished = sign.option !== 'Brushed';
    const steel = castroSteel(height, polished, sign.lighting);
    const available = height - 28;
    const lettering = `<g transform="translate(0 ${height}) rotate(-90)">
        ${text(measure, name, height / 2, 46, 50, available, ink, 700, 'middle')}
    </g>`;
    // Cut a second horizontal inscription out of the last O so the
    // reflection continues through the small lettering.
    const counter = (height - length + measure('O', 50, 700)) / 2;
    const face = steel + (name.endsWith('O') && length <= available
        ? `<mask id="inset" maskUnits="userSpaceOnUse" x="0" y="0" width="56" height="${height}">
            ${rect(0, 0, width, height, 'white')}${text(measure, name, 28, counter + 2.3, 7.4, 30, 'black', 700, 'middle')}
        </mask><g mask="url(#inset)">${lettering}${rect(12, counter - 3.7, 32, 7.4, ink)}</g>`
        : lettering);
    function background(view: View) {
        const { x, y, width: span, height: rise } = view;
        const floor = height * .42;
        return `<defs>
            <radialGradient id="lamp" cy="0" r="1"><stop stop-color="#ffdcc0" stop-opacity=".68"/><stop offset=".7" stop-color="#5a2318" stop-opacity="0"/></radialGradient>
            <pattern id="brick" width="24" height="12" patternUnits="userSpaceOnUse">
                ${rect(0, 0, 23.6, 5.7, '#894e3b')}${rect(0, 6, 11.6, 5.7, '#7f4637')}${rect(12, 6, 12, 5.7, '#854433')}
            </pattern>
            <pattern id="lamps" width="126" height="${floor}" patternUnits="userSpaceOnUse">
                ${rect(0, 0, 126, floor, 'url(#lamp)')}<ellipse cx="63" cy="3" rx="6" ry="1.5" fill="#fff8e4"/>
            </pattern></defs>`
            + rect(x, y, span, rise, '#282526') + rect(x, -4, span, floor + 4, '#58322b')
            + rect(x, -4, span, floor + 4, 'url(#brick)') + rect(x, 0, span, floor, 'url(#lamps)')
            + rect(x, floor, span, 20, '#b98d74') + rect(x, floor + 20, span, 5, '#ffdb67')
            + rect(x, floor + 25, span, height - floor - 25, '#161616')
            + [57, 81].map(offset => rect(x, floor + offset, span, 3, '#676665')).join('')
            + rect(x, height, span, rise, '#504e48') + rect(1, height, width - 2, 4, '#252425');
    }
    return { width, height, face, background };
}

function cable(sign: BaySign, measure: Measure): BayPanel {
    const gold = sign.option === 'Gold';
    const family = 'Georgia, Times New Roman, serif';
    const length = Math.min(1420, measure(sign.name, 78, 700, family) * 1.58);
    const colors = gold ? ['#956027', '#efb94b', '#f8ce66', '#edbc50', '#ba802d']
        : ['#37121d', '#6b2130', '#792636', '#681b29', '#43131b'];
    const face = `<defs>
        ${gradient('board', colors, true)}
        ${gradient('brass', gold ? ['#654123', '#f6cc7d', '#97612d', '#d7ab65', '#453020']
            : ['#383835', '#dbd7c4', '#7e7969', '#c3beac', '#383331'])}
        ${gradient('edge', ['#c8b492', '#5f4430', '#1b110c'], true)}
        </defs>`
        + rect(0, 0, 1560, 100, '#231816') + rect(0, 1, 1560, 6, 'url(#edge)')
        + rect(0, 6, 1560, 88, 'url(#board)') + rect(0, 94, 1560, 6, 'url(#edge)')
        + [5, 1517].map(left => rect(left - 3, 1, 46, 99, '#100c0977')
            + rect(left, 0, 38, 100, 'url(#brass)') + rect(left, 6, 38, 2, '#fff4ca96')
            + rect(left, 91, 38, 3, '#2015088a')
            + [22, 76].map(y => `<circle cx="${left + 19}" cy="${y}" r="8" fill="#362922" stroke="#e8d6a5"/>`
                + screw(left + 19, y, 6)).join('')).join('')
        + foldedEdge(1560, 100)
        + `<text x="780" y="76" text-anchor="middle" font-family="${family}" font-size="78" font-weight="700"
            letter-spacing="9" textLength="${length}" lengthAdjust="spacingAndGlyphs" fill="${gold ? '#302319' : '#ffd657'}">${escapeText(sign.name)}</text>`;
    function background(view: View) {
        const { x, y, width, height } = view;
        const paint = gold ? '#591b20' : '#103b32';
        const glint = sign.lighting === 'sunset' ? '#ffd19c' : '#d6e8ee';
        const arch = 'M25 59 Q195 -1 365 59 V380 H25Z';
        return `<defs>
            ${gradient('glass', ['#141718', '#26302f', '#3f4847', '#191f20'], true)}
            ${gradient('wood', ['#402111', '#a65c27', '#c38947', '#d69b57', '#945326'], true)}
            ${gradient('molding', ['#4d3120', '#ffd892', '#bf803d', '#522c12', '#321d14'], true)}
            ${gradient('roof', ['#ffeabc', '#aa8b62', '#574632', '#ceaa7d', '#261b11'], true)}
            <pattern id="grain" width="280" height="23" patternUnits="userSpaceOnUse">
                <path d="M0 4Q67 7 105 4T280 4M0 16Q78 11 128 16T280 16" fill="none" stroke="#461a0c42"/>
                <path d="M0 8H131M84 21H272M245 2H280" stroke="#fff1be42"/>
            </pattern>
            <pattern id="clerestory" width="390" height="200" y="-106" patternUnits="userSpaceOnUse">
                ${rect(0, 0, 390, 200, 'url(#wood)')}${rect(0, 0, 390, 200, 'url(#grain)')}
                ${rect(17, 6, 356, 171, '#28190f')}${rect(22, 11, 346, 154, 'url(#glass)')}
                <path d="M23 15H358L210 33H86Z M206 84L365 38V52L251 84Z"
                    fill="${glint}" opacity="${sign.lighting === 'studio' ? 0 : .15}"/>
                ${rect(189, 5, 13, 161, 'url(#brass)')}${rect(22, 11, 346, 16, '#100e0c6b')}
                ${screw(0, 54, 5)}${screw(390, 54, 5)}
            </pattern>
            <pattern id="windows" width="390" height="400" patternUnits="userSpaceOnUse" y="176">
                ${rect(0, 0, 390, 400, 'url(#wood)')}${rect(0, 0, 390, 400, 'url(#grain)')}
                <path d="${arch}" stroke="#fac67e" stroke-width="18" fill="none"/>
                <path d="${arch}" stroke="#623117" stroke-width="14" fill="url(#glass)"/>
                <path d="${arch}" stroke="#20120b" stroke-width="5" fill="none"/>
                <path d="M34 66Q195 14 356 66V84Q195 28 34 84Z M63 63V374H75V60Z M290 51V374H301V55Z" fill="#17130fc2"/>
                <path d="M31 109L165 48H203L31 169Z M31 183L246 49H261L31 203Z M170 374L359 224V292L264 374Z"
                    fill="${glint}" opacity="${sign.lighting === 'studio' ? 0 : .11}"/>
                ${rect(28, 303, 334, 10, 'url(#molding)')}${rect(0, 0, 13, 400, paint)}
                ${rect(0, 0, 5, 400, 'url(#brass)')}${rect(14, 4, 2, 387, '#f5cb7a')}
                ${screw(31, 24, 4)}${screw(359, 24, 4)}
            </pattern></defs>`
            + rect(x, y, width, height, '#ccdeea') + rect(x, -141, width, 36, 'url(#roof)')
            + rect(x, -106, width, 211, 'url(#clerestory)') + rect(x, -106, width, 16, '#130e0a7d')
            + rect(x, 100, width, height, paint) + rect(x, 100, width, 31, 'url(#roof)')
            + rect(x, 128, width, 6, '#271713') + rect(x, 146, width, 8, 'url(#molding)')
            + rect(x, 164, width, 13, 'url(#molding)')
            + rect(x, 176, width, 400, 'url(#windows)') + rect(x, 584, width, 6, '#e4b354')
            + rect(x, 817, width, 8, '#e4b354') + rect(x, 833, width, 36, '#eed8b9');
    }
    return { width: 1560, height: 100, face, background };
}

const centralSubway = 'https://lahueandassociates.com/sfmta-central-subway/';
const california = 'https://commons.wikimedia.org/wiki/File:San_Francisco_Cable_Cars_55,_56,_and_57_-_San_Francisco,_CA.jpg';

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
                source: centralSubway },
            { title: 'Union Square/Market Street', name: 'Union Square/Market Street', source: centralSubway },
            { title: 'Yerba Buena/Moscone', name: 'Yerba Buena / Moscone', source: centralSubway },
        ],
    },
    {
        id: 'muni-castro', family: 'column', title: 'Castro', render: castro,
        optionLabel: 'Finish', options: ['Polished', 'Brushed'],
        examples: [
            { title: 'Castro', name: 'Castro', source: 'https://www.sfmta.com/projects/muni-metro-station-enhancements' },
            { title: 'Castro · Brushed steel', name: 'Castro', option: 'Brushed',
                source: 'https://hoodline.com/2013/11/driverless-muni-train-takes-off-from-castro-station/' },
        ],
    },
    {
        id: 'muni-cable', family: 'stop', title: 'Roof board', render: cable,
        nameLabel: 'Destination', optionLabel: 'Board color', options: ['Maroon', 'Gold'],
        examples: [
            { title: 'Powell & Hyde', name: 'POWELL & HYDE Sts.',
                source: 'https://www.sfmta.com/files/teaser-images/2017/11/powell_street_turn_around_resize.jpg' },
            { title: 'Powell & Mason', name: 'POWELL & MASON Sts.', option: 'Gold',
                source: 'https://www.sfmta.com/sites/default/files/teaser-images/2019/09/img_9411.jpg' },
            { title: 'California · Van Ness', name: 'VAN NESS VIA CALIFORNIA ST.', source: california },
            { title: 'California · Chinatown', name: 'MARKET ST. CHINATOWN NOB HILL', source: california },
        ],
    },
];
