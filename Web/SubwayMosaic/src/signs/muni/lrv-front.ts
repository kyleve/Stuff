import { rect, wormPath, type BaySign, type View } from '../bay/bay-art.ts';
import { gradient, screw } from '../board-material.ts';
import type { Lighting } from '../../rendering/lighting.ts';

// The Boeing blind occupies about two thirds of the black surround. The
// Breda already includes its markers in the display. Keep these fittings
// outside the editable plate so a transparent export still isolates it.
export function hasFrontSkin(sign: BaySign) {
    return sign.style === 'boeing' || (sign.style.startsWith('breda') && sign.option === 'Front');
}

export function framedPanel(sign: BaySign, panel: View) {
    if (!hasFrontSkin(sign)) return panel;
    const boeing = sign.style === 'boeing';
    const x = boeing ? 113 : 72;
    const y = boeing ? 39 : 29;
    return { x: panel.x - x, y: panel.y - y, width: panel.width + 2 * x, height: panel.height + 2 * y };
}

export function frontProfile(width: number, boeing: boolean) {
    const edge = boeing ? 112 : 21;
    const roof = boeing ? -81 : -64;
    const shoulder = boeing ? 148 : 172;
    const bottom = (boeing ? 156 : 152) + (width + (boeing ? 178 : 8)) * 685 / 720;
    const floor = bottom + 390;
    return { edge, roof, shoulder, bottom, floor };
}

// The roller is behind a broad, nearly black window. The two marker wells
// are part of that window, well outside the removable destination cassette.
function markers(x: number) {
    return `<g transform="translate(${x} 65)">
        <rect x="-25" y="-54" width="50" height="108" rx="23" fill="url(#well)" stroke="#151719" stroke-width="3"/>
        ${[-30, 30].map(y => `<g transform="translate(0 ${y})">
            <circle r="19" fill="url(#lip)" stroke="#05070a" stroke-width="2"/>
            <circle r="16" fill="url(#lens)" stroke="#161b1a" stroke-width="2"/>
            <circle r="14" fill="${y < 0 ? '#8d3832' : '#428275'}" opacity=".34"/>
            <circle r="14" fill="url(#grooves)"/>
            <path d="M-12 -3Q-8 -14 5 -12" fill="none" stroke="#e7f5f2" stroke-opacity=".4" stroke-width="1.6"/>
            <circle cx="-6" cy="-7" r="3" fill="#f5fffb" opacity=".6"/>
        </g>`).join('')}
        ${screw(-17, 0, 1.8)}${screw(17, 0, 1.8)}
    </g>`;
}

function windshield(width: number, height: number, boeing: boolean) {
    const x = boeing ? -89 : -4;
    const w = width - 2 * x;
    const shade = boeing ? '' : `<rect width="720" height="135" fill="url(#shade)"/>
        <path d="M0 135H720" stroke="#23282b" stroke-width="5"/>
        <path d="M363 132v23h-9v-23" fill="#1b2027"/>`;
    return `<g transform="translate(${x} ${height + (boeing ? 26 : 2)}) scale(${w / 720})">
        <clipPath id="windshield"><rect width="720" height="685" rx="${boeing ? 17 : 4}"/></clipPath>
        <g clip-path="url(#windshield)">
            <rect width="720" height="685" fill="#131b1f"/>
            ${[0, 142, 301, 472, 617].map((at, i) =>
                `<rect x="${at}" width="120" height="384" rx="18" fill="url(#interior)"/>
                <rect x="${at + 95}" width="5" height="400" fill="#0e191c"/>
                <rect x="${at - 7}" width="4" height="390" fill="#d8cead" opacity=".6"/>
                <path d="M${at} ${i % 2 ? 99 : 143}h120" stroke="#171915" stroke-width="9"/>`).join('')}
            <path d="M58 0h129l118 124h-37Z M537 0h127L453 124h-35Z" fill="#fff3c1" opacity=".9"/>
            <path d="M370 0H708V116H370Z" fill="#111718" opacity=".91"/>
            <path d="M370 117H710" stroke="#968772" stroke-width="4"/>
            <rect width="720" height="685" fill="url(#windTint)"/>
            ${shade}
            <path d="M0 0H720V27Q329 21 0 38Z" fill="#080b1180"/>
            <path d="M0 0H720V250H0Z" fill="url(#overhang)"/>
            <path d="M-2 165Q401 54 722 86 M9 43Q333 103 724 192" stroke="#10191d" stroke-width="2" fill="none" opacity=".28"/>
            <path d="M26 0H103L226 482H200Z M504 0H627L479 456H422Z" fill="#adcde2" opacity=".08"/>
            ${(boeing ? [34, 342] : [71]).map(at => `<g transform="translate(${at} 0)">
                <path d="M0 ${boeing ? 68 : 139}l18 382 M8 303L155 683 M21 299L170 683" stroke="#0a1115" stroke-width="9"/>
                <path d="M-3 ${boeing ? 69 : 140}l18 380 M8 303L155 683 M21 299L170 683" stroke="#afb9bd" stroke-width="${boeing ? 3 : 1}"/>
            </g>`).join('')}
        </g>
    </g>`;
}

function shoulders(width: number, bottom: number) {
    return [0, width].map(x => `<g transform="translate(${x} 0) scale(${x ? -1 : 1} 1)">
        <path d="M-20 -64H-82L-172 24V${bottom}H-20Z" fill="url(#silver)"/>
        <path d="M-81 -60L-167 28V${bottom}H-96Z" fill="#18222b" opacity=".28"/>
        <path d="M-82 -60L-96 ${bottom}" stroke="#f8fbfc" stroke-opacity=".53" stroke-width="2"/>
        <path d="M-105 19L-168 51V596L-103 619Q-88 621 -88 599V46Q-88 14 -105 19Z" fill="url(#wing)" stroke="#24292c" stroke-width="10"/>
        <path d="M-98 60L-161 85V220L-98 169Z" fill="#dee9ff" opacity=".16"/>
        <path d="M-88 12L-164 48" stroke="#323c43" stroke-width="4"/>
        <path d="M-104 -38L-146 6L-104 12Z" fill="#414549" stroke="#737b83" stroke-width="2"/>
        <path d="M-134 8q0 38 -18 47l-28 14" fill="none" stroke="#22292e" stroke-width="8"/>
        <path d="M-136 8q0 36 -17 45l-27 14" fill="none" stroke="#d8d7cd" stroke-width="2"/>
    </g>`).join('');
}

// Leave room above the cars in portrait crops. The gray hood of the
// Breda roof equipment peeks out behind the level front edge.
export function surroundings(width: number, view: View, boeing: boolean, light: Lighting = 'station') {
    const { x, y, width: span, height } = view;
    const sky = light === 'daylight' ? '#aecbdf' : light === 'sunset' ? '#e3a474' : '#202027';
    const ceiling = light === 'station' || light === 'night';
    const room = ceiling ? `<defs>
        <pattern id="beams" width="1" height="21" patternUnits="userSpaceOnUse">
            <rect width="1" height="18" fill="#423d3c"/><rect width="1" height="2" fill="#595451"/>
        </pattern>
    </defs>` + rect(x, y, span, height, 'url(#beams)')
        + [-1, 1].map(dir => `<g transform="translate(${width / 2} 0) scale(${dir} 1)">
            <path d="M115 0l1500 -1400" stroke="#201f1e" stroke-width="40"/>
            <path d="M115 0l1500 -1400" stroke="#fffbe4" stroke-width="12"/>
        </g>`).join('') : '';
    return rect(x, y, span, height, sky) + room + (boeing ? '' : `<path d="M-12 -62l20 -50Q${width / 2} -143 ${width - 8} -112l20 50Z" fill="#494e54"/>
        ${[17, width - 117].map(at => [0, 1, 2, 3].map(i => rect(at, -100 + i * 8, 100, 5, '#161719')).join('')).join('')}`);
}

// A tall wallpaper can show the wiper pivots and the lamps under the cab.
function nose(width: number, boeing: boolean) {
    const { bottom, shoulder, edge } = frontProfile(width, boeing);
    const span = width + 2 * shoulder;
    const enamel = boeing ? '#ecede3' : '#a5acb2';
    const stripe = boeing
        ? rect(-shoulder, 18, span, 190, '#ce591a') + rect(-shoulder, 112, span, 24, '#f09b19')
            + rect(width / 2 - 116, 90, 232, 72, '#ce591a')
        : `<rect x="${-edge}" y="-12" width="${width + edge * 2}" height="217" rx="19" fill="#34373b"/>`
            + rect(-shoulder, 261, span, 64, '#bd2c21') + [279, 301].map(y => rect(-82, y, width + 164, 9, '#7f221e')).join('');
    const lamps = [0, width].map(x => `<g transform="translate(${x} 0) scale(${x ? -1 : 1} 1)">
        ${boeing
            ? [-63, 25].map(at => `<circle cx="${at}" cy="182" r="42" fill="#1d1918" stroke="#c2c1b9" stroke-width="8"/>
                <circle cx="${at}" cy="182" r="33" fill="${at < 0 ? '#5d2417' : '#fffadc'}"/>`).join('')
            : `<circle cx="29" cy="67" r="25" fill="#642410" stroke="#171818" stroke-width="6"/>
                <circle cx="89" cy="67" r="25" fill="#6a1712" stroke="#171818" stroke-width="6"/>
                <rect x="17" y="117" width="90" height="66" rx="14" fill="#fff9dc" stroke="#232426" stroke-width="10"/>`}
        </g>`).join('');
    const scale = Math.min(.45, (width - 224) / 445);
    return `<g transform="translate(0 ${bottom})">
        ${rect(-shoulder, 0, span, 390, '#12161a')}${rect(-shoulder, 0, span, boeing ? 285 : 320, enamel)}
        ${stripe}${lamps}
        <path transform="translate(${width / 2 - scale * 222.5} 53) scale(${scale})" d="${wormPath}" fill="${boeing ? '#eee8df' : '#ce3322'}"/>
        <rect x="${-shoulder}" width="${span}" height="326" fill="url(#windTint)" opacity=".31"/>
    </g>`;
}

export function frontSkin(width: number, height: number, boeing: boolean) {
    const { edge, roof, bottom } = frontProfile(width, boeing);
    const w = width + 2 * edge;
    const body = boeing
        ? `<path d="M-148 ${bottom}V-5Q-148 -55 -105 -63Q${width / 2} -99 ${width + 105} -63Q${width + 148} -55 ${width + 148} -5V${bottom}Z" fill="url(#ivory)"/>
            <path d="M-143 -29Q-137 -58 -105 -61Q${width / 2} -97 ${width + 105} -61" stroke="#fffff2" opacity=".45" stroke-width="2" fill="none"/>`
        : shoulders(width, bottom);
    const seal = boeing
        ? `M-112 ${bottom}V0Q-112 -32 -81 -36Q${width / 2} -56 ${width + 81} -36Q${width + 112} -32 ${width + 112} 0V${bottom}Z`
        : `M-21 -24h${w}V${bottom}H-21Z`;
    const trim = boeing ? markers(-61) + markers(width + 61)
        : rect(-edge, roof, w, 48, 'url(#brow)') + rect(-edge, -17, w, 2, '#0d1013')
            + Array.from({ length: 5 }, (_, i) => screw(-edge + w * (i + 1) / 6, -35, 3.6)).join('')
            + [-14, width + 14].map(x => [43, 163, 283, 403, 523].map(y => screw(x, y, 1.75)).join('')).join('');
    return `<defs>
        ${gradient('ivory', ['#96958a', '#f4f0dc', '#fff8e7', '#eceadb', '#e5dfc6', '#a6a99d'])}
        ${gradient('silver', ['#555f68', '#788289', '#919ca3', '#b6bec3', '#c5cbcb', '#e4e8ea', '#90999e'])}
        ${gradient('brow', ['#80888b', '#cad0cf', '#abaeae', '#6f757a', '#53565b', '#27292d', '#15181b'], true)}
        ${gradient('lip', ['#494b48', '#111418', '#1c201f', '#80807b'], true)}
        ${gradient('well', ['#0a0d10', '#434847', '#1c2225', '#08090a'])}
        ${gradient('wing', ['#111417', '#465052', '#161e21', '#0c1014'])}
        ${gradient('windTint', ['#18272cbb', '#64727377', '#1d302faa', '#4f687671', '#06121be7'])}
        ${gradient('interior', ['#303431', '#bbb394', '#9b9e92', '#334146'], true)}
        ${gradient('shade', ['#222421', '#5e655f', '#7d8582', '#777f7e'], true)}
        ${gradient('overhang', ['#020204c7', '#151d220d', '#0c131400'], true)}
        ${gradient('glass', ['#131719', '#333836', '#171a1b', '#24292c', '#10161a'])}
        <radialGradient id="lens"><stop stop-color="#8b9289"/><stop offset=".6" stop-color="#182224"/><stop offset="1" stop-color="#06090a"/></radialGradient>
        <pattern id="grooves" width="2.3" height="2.3" patternUnits="userSpaceOnUse"><path d="M0 0V3" stroke="#c5ede9" opacity=".38"/></pattern>
    </defs>${body}
    <path d="${seal}" fill="url(#glass)" stroke="#111517" stroke-width="${boeing ? 15 : 4}" stroke-linejoin="round"/>
    <path d="${seal}" stroke="#616261" stroke-opacity=".63" fill="none" stroke-width="2"/>
    ${trim}${windshield(width, height, boeing)}
    <rect x="-6" y="-6" width="${width + 12}" height="${height + 12}" rx="${boeing ? 14 : 36}" fill="#090b0c" opacity=".58"/>
    ${nose(width, boeing)}`;
}
