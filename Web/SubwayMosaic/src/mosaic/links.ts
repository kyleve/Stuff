import { exitTilesFor } from './ind/exit-tiles.ts';
import { backgrounds, hasFullPlatform, plaqueLimit } from './walls/catalog.ts';
import { arrows, finishKeys, lettering, maxLength, maxPaint, mosaicLooks, motifs, panelName, styles, tablets, tabletStyle, tileColors, type Design, type Direction, type TileColor } from './design.ts';

// Strokes identify pieces by their position in the foreground. A new
// cut can give an old number to a different piece, even when the name
// still fits. Keep the new strokes in a separate field so an editor
// opened before the update cannot apply them to its older cuts.
function paintField({ tablet, motif }: Design) {
    const recut = tablet === 'panel' || tablet === 'broadway' || tablet === 'caravel' || tablet === 'interlocked' ||
        motif === 'monarch' || motif === 'stockade';
    return recut ? 'paint2' : 'paint';
}

export function editableLink(design: Design, address: string, stop?: string) {
    const url = new URL(address);
    const fields = new URLSearchParams({
        v: '1', name: design.text, style: design.style, palette: String(design.palette), wear: String(design.wear),
    });
    if (design.background) fields.set('background', design.background);
    if (stop) fields.set('stop', stop);
    if (design.fullPlatform) fields.set('platform', '1');
    if (design.ordinals) fields.set('ordinals', '1');
    if (design.badge) fields.set('badge', design.badge);
    if (design.tablet) fields.set('tablet', design.tablet);
    if (design.view) fields.set('view', design.view);
    if (design.look) fields.set('look', design.look);
    if (design.line2) {
        fields.set('line', design.line2);
        fields.set('layout', design.layout ?? 'equal');
    }
    if (design.motif) fields.set('art', design.motif);
    if (design.exitTiles) fields.set('exit', design.exitTiles);
    for (const { text, arrow } of design.directions ?? []) {
        fields.append('sign', text);
        fields.append('arrow', arrow);
    }
    for (const [key, value] of Object.entries(design.colors ?? {})) fields.set(key, value);
    if (design.grout) fields.set('grout', design.grout);
    for (const key of finishKeys) {
        if (design[key] !== undefined) fields.set(key, String(design[key]));
    }
    if (design.paint?.length) {
        fields.set(paintField(design), design.paint.map(p => p.tile.toString(36) + p.color.slice(1)).join('.'));
    }
    // A fragment keeps names out of requests to the static site.
    url.hash = fields.toString();
    return url.href;
}

function member<T extends object>(options: T, key: string | null): key is keyof T & string {
    return key !== null && Object.hasOwn(options, key);
}

function validLine(text: string | null, limit = maxLength): text is string {
    return !!text && text.length <= limit && lettering(text).text === text;
}

export function readDesign(hash: string): Design | undefined {
    return readMosaicLink(hash)?.design;
}

export function readMosaicLink(hash: string) {
    if (hash.length > 2048) return;
    const fields = new URLSearchParams(hash.replace(/^#/, ''));
    const text = fields.get('name');
    const style = fields.get('style');
    const palette = Number(fields.get('palette'));
    const wear = Number(fields.get('wear'));
    if (fields.get('v') !== '1' || !validLine(text) || !member(styles, style)) return;
    if (!fields.get('palette') || !Number.isInteger(palette) || !styles[style].palettes[palette]) return;
    if (!fields.get('wear') || !(wear >= 0 && wear <= 1)) return;
    const design: Design = { text, style, palette, wear };
    const stop = fields.getAll('stop').length === 1 ? fields.get('stop')! : undefined;
    if (fields.has('look')) {
        const look = fields.get('look');
        if (fields.getAll('look').length !== 1 || !member(mosaicLooks, look)) return;
        design.look = look;
    }
    if (fields.has('background')) {
        const background = fields.get('background');
        if (fields.getAll('background').length !== 1 || !member(backgrounds, background)) return;
        design.background = background;
    }
    if (fields.has('platform')) {
        if (fields.getAll('platform').length !== 1 || fields.get('platform') !== '1' ||
            !design.background || !hasFullPlatform(design.background)) return;
        design.fullPlatform = true;
    }
    if (fields.has('ordinals')) {
        if (style !== 'irt' || fields.get('ordinals') !== '1' || fields.getAll('ordinals').length !== 1) return;
        design.ordinals = true;
    }
    if (fields.has('badge')) {
        const badge = fields.get('badge');
        if (!design.background || fields.getAll('badge').length !== 1 || !badge ||
            badge.length > plaqueLimit(design.background) || !/^[A-Z0-9]+$/.test(badge)) return;
        design.badge = badge;
    }
    if (fields.has('tablet')) {
        const tablet = fields.get('tablet');
        if (fields.getAll('tablet').length !== 1 || !member(tablets, tablet) || tabletStyle(tablet) !== style) return;
        if (tablet === 'panel' && (text !== panelName || fields.has('line'))) return;
        design.tablet = tablet;
    }
    if (fields.has('view')) {
        if (fields.getAll('view').length !== 1 || fields.get('view') !== 'model') return;
        design.view = 'model';
    }
    if (fields.has('line')) {
        const line = fields.get('line');
        const layout = fields.get('layout');
        if (!validLine(line) || (layout !== 'equal' && layout !== 'subtitle')) return;
        design.line2 = line;
        design.layout = layout;
    }
    if (fields.has('art')) {
        const art = fields.get('art');
        if (!member(motifs, art)) return;
        design.motif = art;
    }
    const signs = fields.getAll('sign');
    const choices = fields.getAll('arrow');
    if (signs.length > 2 || choices.length !== signs.length) return;
    const directions: Direction[] = [];
    for (const [i, label] of signs.entries()) {
        const arrow = choices[i];
        if (!validLine(label) || !member(arrows, arrow)) return;
        directions.push({ text: label, arrow });
    }
    if (directions.length) design.directions = directions;
    if (fields.has('exit')) {
        const exit = exitTilesFor(design, fields.get('exit'));
        if (!exit || fields.getAll('exit').length !== 1) return;
        design.exitTiles = exit.id;
    }
    for (const key of [...Object.keys(tileColors) as TileColor[], 'grout'] as const) {
        const color = fields.get(key);
        if (color === null) continue;
        if (!/^#[0-9a-f]{6}$/i.test(color)) return;
        if (key === 'grout') design.grout = color;
        else (design.colors ??= {})[key] = color;
    }
    for (const key of finishKeys) {
        if (!fields.has(key)) continue;
        const value = fields.get(key);
        if (!value?.trim() || fields.getAll(key).length !== 1) return;
        const amount = Number(value);
        if (!(amount >= 0 && amount <= 1)) return;
        design[key] = amount;
    }
    const saved = [...fields.getAll('paint'), ...fields.getAll('paint2')];
    if (saved.length > 1) return;
    if (saved.length) {
        const strokes = saved[0].split('.');
        if (strokes.length > maxPaint) return;
        const paint = [];
        for (const stroke of strokes) {
            if (!/^[0-9a-z]{1,4}[0-9a-fA-F]{6}$/.test(stroke)) return;
            paint.push({ tile: parseInt(stroke.slice(0, -6), 36), color: '#' + stroke.slice(-6) });
        }
        if (!fields.has(paintField(design))) {
            if (fields.has('paint2')) return;
            return { design, stop, paintReset: true };
        }
        design.paint = paint;
    }
    return { design, stop, paintReset: false };
}
