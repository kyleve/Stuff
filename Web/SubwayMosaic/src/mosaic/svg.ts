import type { Mosaic, Tile, View } from './layout.ts';
import { clearPigment, continuousFinish, smaltiPitch, stencilWear, wooden } from './walls/geometry.ts';
import { noise } from '../rendering/noise.ts';
import { groutColor, type Design } from './design.ts';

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
function enamel(tile: Tile, { wear, gloss = 0.5, light = 0.5 }: Design) {
    const {
        x,
        y,
        material,
        rgb: [r, g, b],
    } = tile;
    if (material === 'mortar') return hex(...tile.rgb);
    // A sample at each polygon's center would turn a continuous
    // painted wall into a checkerboard as the wallpaper gets taller.
    if (tile.paintEdge) {
        const tone = (value: number) => value * (.6 + light * .8) - 12 * wear;
        return hex(tone(r), tone(g), tone(b));
    }
    const patina = Math.min(1, Math.max(0, (noise(x * 0.22 - 21, y * 0.21) + 0.03) * 2)) * wear;
    const shade = patina * (material === 'letter' || material === 'wall' ? 34 : 13);
    const glaze = tile.wallSurface === 'cement' || wooden(tile.wallSurface) ? 0 : gloss * 0.4 * Math.max(0, (tile.gloss - 0.77) / 0.23) ** 4;
    const channel = (value: number) => value * (0.6 + light * 0.8) + (250 - value) * glaze - shade;
    return hex(channel(r), channel(g) - patina * 4, channel(b) - patina * 14);
}

// A pale wash over a dark letter should leave the letter visible.
// Move the neutral part of the ink into transparency so even editors
// without multiply blending can still see the polygons underneath.
function stencil({ rgb, stencil }: Tile, wear: number) {
    if (typeof stencil === 'object') {
        const opacity = round(stencil.deposit * (1 - wear * stencilWear));
        return `fill="${hex(...rgb)}" fill-opacity="${opacity}"`;
    }
    const base = Math.max(0, Math.min(...rgb, clearPigment));
    const strength = clearPigment - base;
    const color = strength ? hex(...rgb.map(c => 255 * (c - base) / strength)) : '#ffffff';
    const opacity = round(strength / clearPigment * (1 - wear * stencilWear));
    return `fill="${color}" fill-opacity="${opacity}"`;
}

function round(n: number) {
    return Math.round(n * 1000) / 1000;
}

function extent({ x, y, width, height }: View) {
    return `x="${round(x)}" y="${round(y)}" width="${round(width)}" height="${round(height)}"`;
}

const joint = .075;

function outline(tile: Tile) {
    // Antialiasing two coincident edges lets the wall behind
    // the paint show through as a hairline. Keep the polygons
    // independently editable without adding cover strokes.
    // Preserve smooth edges on arches painted in the same coat.
    if (tile.paintEdge === 'panel') return ' stroke="none" shape-rendering="crispEdges"';
    if (tile.material === 'print' || tile.material === 'mortar' || tile.stencil || tile.wallSurface === 'ink' || continuousFinish(tile)) return ' stroke="none"';
    if (tile.ceramicJoint) return ` stroke-width="${round(tile.ceramicJoint)}"`;
    if (tile.glass) return ` stroke-width="${round(tile.glass.joint * tile.glass.pitch)}"`;
    const color = tile.grout ? ' stroke="' + hex(...tile.grout) + '"' : '';
    if (tile.wallSurface === 'smalti') return color + ` stroke-width="${round(joint * smaltiPitch)}"`;
    return color;
}

export function svg(mosaic: Mosaic, view: View, wall: boolean): string {
    const { line2, directions } = mosaic.design;
    const names = mosaic.design.tablet === 'panel' ? ['72 St decorative panel'] : [mosaic.design.text, line2];
    const text = [...names, ...(directions ?? []).map(d => d.text)].filter(Boolean).join(' / ');
    const title = text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
    const grout = groutColor(mosaic.design);
    const box = [view.x, view.y, view.width, view.height].map(round).join(' ');
    const backing = wall ? [view] : mosaic.backing;
    const parts = [
        `<svg xmlns="http://www.w3.org/2000/svg" width="${round(view.width * 16)}" height="${round(view.height * 16)}" viewBox="${box}">`,
        `<title>${title}</title>`,
        '<defs><linearGradient id="light" x2="0" y2="1">' +
            '<stop stop-color="#fffceb" stop-opacity=".07"/>' +
            '<stop offset=".42" stop-opacity="0"/>' +
            '<stop offset="1" stop-opacity=".075"/></linearGradient></defs>',
        ...backing.map(bed => `<rect ${extent(bed)} fill="${grout}"/>`),
        // Use the same pairs of crossings as the PNG scanline painter.
        // A lowercase a on a red tile has a second loop inside its bowl.
        `<g fill-rule="evenodd" stroke="${grout}" stroke-width="${joint}" stroke-linejoin="round">`,
    ];
    let staining = false;
    for (const tile of mosaic.tiles) {
        if (!wall && tile.material === 'wall') continue;
        // Blend each continuous run once. A weathered wall can
        // contain hundreds of marks between two pieces of tile.
        const multiply = tile.stencil === 'multiply';
        if (multiply !== staining) {
            staining = multiply;
            parts.push(staining ? '<g style="mix-blend-mode:multiply">' : '</g>');
        }
        const points = tile.shape.map(([x, y]) => `${round(x)},${round(y)}`).join(' ');
        const fill = tile.stencil ? stencil(tile, mosaic.design.wear) : `fill="${enamel(tile, mosaic.design)}"`;
        parts.push(`<polygon points="${points}" ${fill}${outline(tile)}/>`);
    }
    if (staining) parts.push('</g>');
    parts.push('</g>');
    if (wall) parts.push(`<rect ${extent(view)} fill="url(#light)" pointer-events="none"/>`);
    parts.push('</svg>');
    return parts.join('\n');
}
