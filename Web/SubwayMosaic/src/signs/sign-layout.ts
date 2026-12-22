import type { View } from '../mosaic/layout.ts';
import { bearings, routeColor, type RailSign, type StationSign, type TransitSign, type WayRow } from './signs.ts';

export const fontFamily = 'Helvetica Neue, Helvetica, Arial, sans-serif';
export type Measure = (line: string, size: number, weight: number, family?: string) => number;
export interface Panel extends View {
    face: string;
}

export function rect(x: number, y: number, width: number, height: number, fill: string) {
    return `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;
}

const ink = '#101113';
// The plate supplies paper white in Flat and warm enamel white in Scene.
const white = 'currentColor';

// Build the plate from the same runs used to measure it. Keep the advance
// in the SVG so a different Helvetica substitute still fits between symbols.
function lettering(measure: Measure, words: string, size: number, weight = 700, scale = 1) {
    const lines = words.trim() ? words.trim().split('\n') : [];
    const widths = lines.map(line => measure(line, size, weight) * scale);
    const width = Math.max(0, ...widths);
    const height = lines.length * size;
    function draw(x: number, baseline: number, color = white, italic = false, stroke = 0) {
        const style = italic ? 'italic' : 'normal';
        return lines.map((line, i) => {
            const escaped = line.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
            return `<text x="${x}" y="${baseline + i * size}" font-size="${size}" font-weight="${weight}" font-style="${style}" textLength="${widths[i]}" lengthAdjust="spacingAndGlyphs" fill="${color}" stroke="${color}" stroke-width="${stroke}" stroke-linejoin="round">${escaped}</text>`;
        }).join('');
    }
    return { width, height, draw };
}

function arrow(symbol: WayRow['arrow'], x: number, center: number, size: number, color: string) {
    const degrees = Object.keys(bearings).indexOf(symbol) * 45;
    return `<path transform="translate(${x + size / 2} ${center}) rotate(${degrees}) scale(${size / 100})" fill="${color}" d="M-50 0 -5 -46 11 -30 -9 -11H50V11H-9L11 30 -5 46Z"/>`;
}

function accessible(x: number, center: number, size: number) {
    return `<g transform="translate(${x} ${center - size / 2}) scale(${size / 100})">
        <rect width="100" height="100" fill="#0078c6"/>
        <circle cx="39" cy="19" r="9" fill="white"/>
        <path d="M39 26 43 56H66L77 81 87 77M42 41H62M33 47A22 22 0 1 0 60 69" fill="none" stroke="white" stroke-width="7"/>
    </g>`;
}

function discs(routes: string, size: number) {
    const gap = size * 0.14;
    const pitch = gap + size;
    const width = Math.max(0, routes.length * pitch - gap);
    function draw(x: number, center: number) {
        let face = '';
        for (const route of routes) {
            const color = 'NQRW'.includes(route) ? ink : white;
            face += `<circle cx="${x + size / 2}" cy="${center}" r="${size / 2}" fill="${routeColor(route)}"/>
                <text x="${x + size / 2}" y="${center + size * 0.27}" text-anchor="middle" fill="${color}" font-size="${size * 0.75}" font-weight="700">${route}</text>`;
            x += pitch;
        }
        return face;
    }
    return { width, draw };
}

// The entrance lettering, route bullets and elevator information have
// independent sizes. The number of lines sets the railing height.
function entrance(sign: StationSign, measure: Measure): Panel {
    const name = lettering(measure, sign.name, 36);
    const detail = lettering(measure, sign.detail, 26);
    // At Columbus Circle the access symbol leads the small print below
    // the route discs. Without a caption it stands alongside the routes.
    const elevator = lettering(measure, sign.accessible ? sign.elevator : '', 17);
    const caption = elevator.height > 0;
    const diameter = caption ? 34 : 56;
    const icons = discs(sign.routes, diameter);
    const inline = sign.accessible && !caption;
    const iconTop = (caption ? 20 : 28) + name.height + detail.height;
    const foot = iconTop + (icons.width || inline ? diameter : 0);
    const single = elevator.height === 17;
    const height = foot + (caption ? 52 : 15);
    const captionY = height - (single ? 20 : 31);
    const width = Math.max(caption ? 0 : 345, (caption ? 1 : 1.16) * name.width, 1.1 * detail.width,
        icons.width + (inline ? diameter + 8 : 0), elevator.width + 36) + 32;
    const rule = caption ? 8 : 14;
    const face = rect(0, rule, width, 1.6, white) + name.draw(12, rule + 35) + detail.draw(12, rule + 26 + name.height)
        + icons.draw(13, iconTop + diameter / 2)
        + (inline ? accessible(13 + icons.width + (icons.width ? 8 : 0), iconTop + diameter / 2, diameter) : '')
        + (caption ? accessible(13, captionY, single ? 18 : 26) + elevator.draw(single ? 35 : 47, captionY + (single ? 6 : 2)) : '');
    return { x: 0, y: 0, width, height, face };
}

function station(sign: StationSign, measure: Measure): Panel {
    if (sign.placement === 'entrance') return entrance(sign, measure);
    const column = sign.placement === 'column';
    const name = lettering(measure, sign.name, column ? 32 : 82);
    const detail = lettering(measure, sign.detail, column ? 14 : 42);
    const icon = !column && sign.accessible;
    const indent = column ? 4 : 8;
    const end = indent + Math.max(name.width, detail.width);
    const width = Math.max(column ? 96 : 160, end + (icon ? 80 : column ? 6 : 24));
    const height = Math.max(column ? width * 1.09 : 100, 18 + name.height + detail.height);
    const face = rect(0, 11, width, 1.5, white) + (icon ? accessible(end + 6, 47, 58) : '')
        + name.draw(indent, column ? 40 : 76) + detail.draw(indent, name.height + (column ? 24 : 48));
    return { x: 0, y: 0, width, height, face };
}

function direction(row: WayRow, measure: Measure) {
    const exit = row.type === 'exit';
    const symbol = discs(row.type === 'text' ? '' : row.routes, 70);
    let x = exit && !row.arrow ? 0 : 10;
    let face = '';
    if (row.arrow) {
        face += arrow(row.arrow, x, 55, 70, white);
        x += 82;
    }
    if (exit) {
        const word = lettering(measure, 'Exit', 78);
        face += rect(x, 12, word.width + 20, 88, '#df202d') + word.draw(x + 10, 82);
        x += word.width + 34;
    }
    if (row.accessible) {
        const small = exit && row.text.includes('\n');
        face += small ? accessible(x, 37, 40) : accessible(x, 55, 70);
        x += small ? 46 : 84;
    }
    function routes() {
        if (!symbol.width) return;
        face += symbol.draw(x, 55);
        x += symbol.width + 14;
    }
    if (row.type === 'transfer') routes();
    const two = row.text.trim().includes('\n');
    const words = lettering(measure, row.text, two ? 40 : 76);
    if (words.width) {
        face += words.draw(x, two ? 46 : 78);
        x += words.width + 14;
    }
    if (row.type !== 'transfer') routes();
    return { face, width: x };
}

function wayfinding(rows: WayRow[], measure: Measure): Panel {
    const parts = rows.map(row => direction(row, measure));
    const width = Math.max(...parts.map(p => p.width)) * 1.05;
    const face = parts.map((part, i) =>
        `<g transform="translate(0 ${i * 100})">${rect(0, 10, width, 2, white)}${part.face}</g>`).join('');
    return { x: 0, y: 0, width, height: parts.length * 100, face };
}

// Unit height is 100 per name board. Broadway has a narrow blue header
// and nearly full-height type. New Rochelle has a deeper band and lower
// baseline-to-edge ratio. The directions sit on a separate, smaller plate.
function rail(sign: RailSign, measure: Measure): Panel[] {
    const north = sign.kind === 'north';
    // Short LIRR names run at full width. Longer names use a narrower
    // face before the panel itself grows, as at Mastic – Shirley.
    const scale = north ? 1.04 : Math.max(0.86, Math.min(1, 500 / measure(sign.name, 90, 700)));
    const name = lettering(measure, sign.name, north ? 70 : 90, 700, scale);
    const width = Math.max(north ? 590 : 500, name.width * 1.12 + 20);
    const face = rect(0, 0, width, north ? 17 : 11, sign.band)
        + name.draw(14, north ? 73 : 80, ink, sign.italic, north ? 3 : 0);
    const boards = [{ x: 0, y: 0, width, height: 100, face }];
    const labels = [sign.left, sign.right];
    const count = labels.filter(s => s.trim()).length;
    if (!count) return boards;
    const lines = labels.map(s => lettering(measure, s, north ? 37 : 28, north ? 700 : 400));
    const span = Math.max(...lines.map(line => line.width)) + 90;
    let directions = north ? '' : rect(0, 0, span, 11, sign.band);
    let y = north ? 0 : 11;
    lines.forEach((line, i) => {
        if (!line.width) return;
        if (north) directions += rect(0, y, span, 5, ink);
        directions += arrow(i ? '→' : '←', i ? span - 37 : 4, y + 23, 33, ink)
            + line.draw(45, y + (north ? 38 : 31), ink, sign.italic);
        y += north ? 50 : 45;
    });
    boards.push({ x: (width - span) / 2, y: 170, width: span, height: y, face: directions });
    return boards;
}

export function panels(sign: TransitSign, measure: Measure) {
    switch (sign.kind) {
        case 'station': return [station(sign, measure)];
        case 'wayfinding': return [wayfinding(sign.rows, measure)];
        default: return rail(sign, measure);
    }
}
