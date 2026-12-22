import type { Lighting } from '../rendering/lighting.ts';
import { rect } from './sign-layout.ts';

export function gradient(id: string, stops: string[], vertical = false) {
    const direction = vertical ? 'x2="0" y2="1"' : '';
    return `<linearGradient id="${id}" ${direction}>` +
        stops.map((color, i) => `<stop offset="${i / (stops.length - 1)}" stop-color="${color}"/>`).join('') + '</linearGradient>';
}

export function screw(x: number, y: number, radius: number) {
    return `<g transform="translate(${x} ${y}) scale(${radius})">
        <circle cy=".25" r="1.17" fill="#09090ab3"/>
        <circle r="1" fill="#787775"/>
        <path d="M-1 0a1 1 0 0 1 2 0L.4-.3H-.4Z" fill="#e5e2d5"/>
        <path d="m-.54-.36 1.08.72m-.9.18.72-1.08" stroke="#1d2020" stroke-width=".26"/>
    </g>`;
}

// A narrow highlight on the folded top edge and a dark return underneath
// keep the profile inside the face even when exported without a background.
export function foldedEdge(width: number, height: number) {
    return rect(0, 0, width, 1.2, '#00000085') + rect(0, .7, width, .65, '#fffde582')
        + rect(0, 1, .85, height - 1, '#fffce63b') + rect(width - 1.5, 0, 1.5, height, '#00000059')
        + rect(0, height - 2, width, .6, '#fffceb34') + rect(0, height - 1.4, width, 1.4, '#010204ab');
}

// A fixture reflects across the lettering as well as the dark enamel.
// Secondary rail boards need distinct IDs in the same SVG document.
export function enamel(width: number, height: number, lighting: Lighting = 'station', id = 'lacquer') {
    const strip = lighting === 'station' || lighting === 'night';
    const tint = lighting === 'sunset' ? '#ffc676' : strip ? '#fff9dc' : '#e0f2ff';
    return `<defs>
        <linearGradient id="${id}" x1="0" y1=".47" x2="1" y2=".56">
            <stop stop-color="#11100e" stop-opacity=".108"/>
            <stop offset=".16" stop-color="${tint}" stop-opacity=".045"/>
            <stop offset=".25" stop-color="${tint}" stop-opacity=".058"/>
            <stop offset=".38" stop-color="${tint}" stop-opacity=".028"/>
            <stop offset=".6" stop-color="#000" stop-opacity=".05"/>
            <stop offset=".88" stop-color="${tint}" stop-opacity=".05"/>
            <stop offset="1" stop-color="#000" stop-opacity=".108"/>
        </linearGradient>
        <linearGradient id="${id}-strip" x1=".51" y1="0" x2=".49" y2="1">
            <stop stop-color="${tint}" stop-opacity=".015"/>
            <stop offset=".18" stop-color="${tint}" stop-opacity=".02"/>
            <stop offset=".22" stop-color="${tint}" stop-opacity=".085"/>
            <stop offset=".25" stop-color="${tint}" stop-opacity=".07"/>
            <stop offset=".33" stop-color="${tint}" stop-opacity="0"/>
            <stop offset=".91" stop-color="${tint}" stop-opacity="0"/>
            <stop offset="1" stop-color="#000" stop-opacity=".24"/>
        </linearGradient>
    </defs>` + rect(0, 0, width, height, 'url(#' + id + ')')
        + (strip ? rect(0, 0, width, height, 'url(#' + id + '-strip)') : '');
}
