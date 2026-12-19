import type { Mosaic, Tile, View } from './layout.ts';
import { noise } from './noise.ts';

function hex(...rgb: number[]) {
    return (
        '#' +
        rgb
            .map((c) =>
                Math.max(0, Math.min(255, Math.round(c)))
                    .toString(16)
                    .padStart(2, '0'),
            )
            .join('')
    );
}

// Sample the patina at each tile's center. A solid fill stays individually
// editable even in vector editors that don't implement SVG filters.
function enamel(tile: Tile, wear: number) {
    const {
        x,
        y,
        material,
        rgb: [r, g, b],
    } = tile;
    const patina = Math.min(1, Math.max(0, (noise(x * 0.22 - 21, y * 0.21) + 0.03) * 2)) * wear;
    const shade = patina * (material === 'letter' || material === 'wall' ? 34 : 13);
    const gloss = 0.2 * Math.max(0, (tile.gloss - 0.77) / 0.23) ** 4;
    const channel = (value: number) => value + (250 - value) * gloss - shade;
    return hex(channel(r), channel(g) - patina * 4, channel(b) - patina * 14);
}

function round(n: number) {
    return Math.round(n * 1000) / 1000;
}

export function svg(mosaic: Mosaic, view: View): string {
    const { text, style, wear } = mosaic.design;
    const title = text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
    const mortar = (style === 'ind' ? 123 : 149) - 46 * wear;
    const grout = hex(mortar + 6, mortar + 2, mortar - 8);
    const box = [view.x, view.y, view.width, view.height].map(round).join(' ');
    const extent = `x="${round(view.x)}" y="${round(view.y)}" width="${round(view.width)}" height="${round(view.height)}"`;
    const wall = view.width > mosaic.width + 2 * mosaic.inset;
    const parts = [
        `<svg xmlns="http://www.w3.org/2000/svg" width="${round(view.width * 16)}" height="${round(view.height * 16)}" viewBox="${box}">`,
        `<title>${title}</title>`,
        '<defs><linearGradient id="light" x2="0" y2="1">' +
            '<stop stop-color="#fffceb" stop-opacity=".07"/>' +
            '<stop offset=".42" stop-opacity="0"/>' +
            '<stop offset="1" stop-opacity=".075"/></linearGradient></defs>',
        `<rect ${extent} fill="${grout}"/>`,
        `<g stroke="${grout}" stroke-width=".075" stroke-linejoin="round">`,
    ];
    for (const tile of mosaic.tiles) {
        if (!wall && tile.material === 'wall') continue;
        const points = tile.shape.map(([x, y]) => `${round(x)},${round(y)}`).join(' ');
        parts.push(`<polygon points="${points}" fill="${enamel(tile, wear)}"/>`);
    }
    parts.push('</g>', `<rect ${extent} fill="url(#light)" pointer-events="none"/>`, '</svg>');
    return parts.join('\n');
}
