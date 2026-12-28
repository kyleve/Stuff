import { modelSurface } from '../rendering/context.ts';
import { setupStreetControls } from '../streets/controls.ts';
import { readStreet, streetEras, streetLink, validateStreet, visibleStreet, type StreetSign } from '../streets/street.ts';
import { systems, systemFor, allFamilies, bayExample, bayStyle, examplesFor, familyFor, isBay, modelView, renderExample, type Agency, type DesignFamily, type Rendering } from '../signs/agencies.ts';
import type { BaySign } from '../signs/bay/bay-art.ts';
import { setupBayControls, visibleBay } from './bay-controls.ts';
import { bayLink, readBay, validateBay } from '../signs/bay/bay-links.ts';
import { reflectsTube } from '../mosaic/walls/platform-depth.ts';
import { exitChoices, exitTilesFor } from '../mosaic/ind/exit-tiles.ts';
import { hasRim, indFrame } from '../mosaic/ind/frames.ts';
import { borderless, canarsieArrow, colorsFor, finishKeys, groutColor, overheadLevel, initial, printed, isHistoricTablet, princeStreet, lettering, maxLength, maxPaint, panelName, styles, tablets, tabletStyle, type Design, type Direction, type Motif, type Style, type Tablet, type TileColor } from '../mosaic/design.ts';
import { mosaicDisplay } from './mosaic-display.ts';
import { fullscreenFrame, setupFullscreen, shadePanel } from './fullscreen.ts';
import { setupExport } from './export.ts';
import { isLighting } from '../rendering/lighting.ts';
import { balanceLines } from '../mosaic/lines.ts';
import { editableLink, readDesign } from '../mosaic/links.ts';
import { byId, drawSample, progressIndicator, raster, retrySamples } from '../rendering/painting.ts';
import { setupSignControls } from './sign-controls.ts';
import { readSign, signLink, validateSign } from '../signs/sign-links.ts';
import { families, isFlat, placements, type Artwork, type TransitSign } from '../signs/signs.ts';
import { draftPreview, previewLimit } from './previews.ts';
import { setupLibrary } from './library.ts';
import { backgroundFor, backgrounds, historicWalls, plaqueText, type Background } from '../mosaic/walls/catalog.ts';
import { selectPanel, setupPickers, updateWall } from './pickers.ts';

const second = byId<HTMLInputElement>('second');
const layout = byId<HTMLSelectElement>('layout');
const secondWrap = byId('second-wrap');
const labels = [0, 1].map(i => ({
    field: byId<HTMLInputElement>('direction-' + i),
    arrow: byId<HTMLSelectElement>('arrow-' + i),
}));
const copy = byId<HTMLButtonElement>('copy-link');
const notice = byId('notice');
const reset = byId<HTMLButtonElement>('reset');
let recover: (() => void) | undefined;

const paint = byId<HTMLInputElement>('paint');
const tip = byId('paint-tip');
const undo = byId<HTMLButtonElement>('undo');
const clear = byId<HTMLButtonElement>('clear-paint');
const colors = document.querySelectorAll<HTMLInputElement>('[data-color]');
const artwork = document.querySelectorAll<HTMLInputElement>('[name="motif"]');
const name = byId<HTMLInputElement>('name');
const mode = byId<HTMLFieldSetElement>('sign-mode');
const modelMode = byId<HTMLInputElement>('mode-3d');
const flatMode = byId<HTMLInputElement>('flat-mode');
const signLight = byId<HTMLSelectElement>('sign-lighting');
const tileLight = byId<HTMLSelectElement>('tile-lighting');
const slider = byId<HTMLInputElement>('wear');
const sign = byId<HTMLCanvasElement>('sign');
const wall = byId('wall');
const stage = byId('preview');
const message = byId('message');
const zoom = byId<HTMLButtonElement>('zoom');
const exportButton = byId<HTMLButtonElement>('export-button');
const guide = byId<HTMLDialogElement>('guide');
const ordinals = byId<HTMLInputElement>('ordinals');
const tablet = byId<HTMLSelectElement>('tablet');
const exitTiles = byId<HTMLSelectElement>('exit-tiles');
let frameStyle: Style | undefined;
const swatches = document.querySelectorAll<HTMLInputElement>('input[name="palette"]');
const eras = document.querySelectorAll<HTMLInputElement>('input[name="style"]');
let design = { ...princeStreet };

let active: Artwork = design;
const previewProgress = progressIndicator(byId('progress'), () => 'kind' in active ? 'Updating sign…' : 'Updating mosaic…');
const drafts = new Map<DesignFamily, TransitSign | BaySign | StreetSign>();
let lastTransit: DesignFamily = 'mosaic';
const lastFamily: Record<Agency, DesignFamily> = { mta: 'mosaic', muni: 'metro', bart: 'stripe' };
const changed = new Set<DesignFamily>();

function currentFamily(): DesignFamily {
    return familyFor(active);
}

function rendering(): Rendering {
    return flatMode.checked ? 'flat' : '3d';
}

function describe(current: Artwork) {
    if (!('kind' in current)) {
        const name = current.tablet === 'panel' ? '72 St on Broadway, blue and buff decorative mosaic panel'
            : [current.text, current.line2].filter(Boolean).join(' / ');
        const signs = current.directions?.map(d => d.text + ' (' + d.arrow + ')') ?? [];
        const frame = current.tablet;
        const description = frame && frame !== 'panel' ? name + ', ' + tablets[frame]
            : name + ' in the ' + styles[current.style].title + ' style';
        const arrow = frame === 'inlaidArrow' || frame === 'inlaidSerif' ? 'arrow pointing left' : '';
        const exit = exitTilesFor(current, current.exitTiles);
        return [description, arrow, ...signs, exit?.title, current.motif].filter(Boolean).join(', ');
    }
    if (current.kind === 'street') {
        return ['San Francisco', streetEras[current.era], current.name, current.block && current.block + ' ' + current.arrow]
            .filter(Boolean).join(', ');
    }
    if (current.kind === 'bay') {
        const style = bayStyle(current.style);
        const camera = current.view === 'led' ? 'LED display, straight on'
            : current.view === '3d' ? '3D close-up' : 'Straight on';
        return [systems[systemFor(style.family)], style.title, camera, current.line, current.name, current.detail, current.option]
            .filter(Boolean).join(', ');
    }
    if (current.kind === 'wayfinding') {
        return current.rows.map(row => [
            row.arrow, row.type === 'exit' && 'Exit', row.accessible && 'Accessible',
            row.text, row.type !== 'text' && row.routes,
        ].filter(Boolean).join(' ')).join(', ');
    }
    if (current.kind === 'station') {
        const entrance = current.placement === 'entrance';
        return [placements[current.placement], current.name, current.detail, entrance && current.routes,
            current.placement !== 'column' && current.accessible && 'Accessible',
            entrance && current.accessible && current.elevator].filter(Boolean).join(', ');
    }
    return [families[current.kind], current.name, current.left && '← ' + current.left,
        current.right && '→ ' + current.right].filter(Boolean).join(', ');
}


function updatePalette() {
    updateWall(design);
    if (frameStyle !== design.style) {
        const options = (Object.keys(tablets) as Tablet[])
            .filter(key => tabletStyle(key) === design.style)
            .map(key => new Option(tablets[key], key));
        if (design.style === 'ind') tablet.replaceChildren(...options, new Option('IND · Wide spacing', ''));
        else tablet.replaceChildren(new Option(design.style === 'irt' ? 'Woven border' : 'Standard border', ''), ...options);
        frameStyle = design.style;
        byId('tablet-picker').hidden = !options.length;
    }
    tablet.value = design.tablet ?? '';
    ordinals.checked = !!design.ordinals;
    byId('ordinal-picker').hidden = design.style !== 'irt' || design.tablet === 'panel';
    byId('lettering').hidden = design.tablet === 'panel';
    byId('panel-note').hidden = design.tablet !== 'panel';
    const palettes = styles[design.style].palettes;
    swatches.forEach((input, i) => {
        const p = palettes[i];
        input.checked = !design.colors && i === design.palette;
        input.setAttribute('aria-label', p.name);
        const label = input.labels![0];
        label.title = p.name;
        label.style.setProperty('--base', borderless(design.tablet) ? p.outer : p.field);
        label.style.setProperty('--stripe', design.style === 'ind' ? p.outer : p.trim);
        label.style.setProperty('--end', design.style === 'ind' ? p.letter : p.accent);
    });
    byId('palette-name').textContent = design.colors ? 'Custom colors' : palettes[design.palette].name;
    const palette = colorsFor(design);
    const frame = indFrame(design.tablet);
    const mixed = frame?.form === 'name' && frame.grid.mixed;
    const rim = hasRim(frame);
    for (const input of colors) {
        const key = input.dataset.color as TileColor | 'grout';
        input.parentElement!.hidden = key === 'outer'
            ? borderless(design.tablet) || canarsieArrow(design.tablet)
            : design.style === 'ind' && (key === 'trim' || key === 'rim' && !rim || key === 'accent' && !mixed);
        input.value = key === 'grout' ? groutColor(design) : palette[key];
    }
    for (const key of finishKeys) {
        const range = byId<HTMLInputElement>(key);
        if (key === 'overhead') range.parentElement!.hidden = !reflectsTube(design);
        const value = key === 'overhead' ? overheadLevel(design) : design[key] ?? .5;
        range.value = String(Math.round(100 * value));
        byId('materials').querySelector('output[for="' + key + '"]')!.textContent = range.value + '%';
    }
}

const clamp = (value: number) => Math.min(1, Math.max(0, value));
let enlarged = false;
const display = mosaicDisplay(sign, wall, () => enlarged);
let focusX = 0.5,
    focusY = 0.5;
function position(x: number, y: number) {
    focusX = clamp(x);
    focusY = clamp(y);
    sign.style.transformOrigin = 100 * focusX + '% ' + 100 * focusY + '%';
    sign.style.transform = enlarged ? 'scale(3)' : '';
}

function setZoom(value: boolean, x = 0.5, y = 0.5) {
    enlarged = value;
    display.fit();
    stage.classList.toggle('zoomed', value);
    zoom.title = value ? 'Zoom out' : 'Zoom in';
    zoom.setAttribute('aria-label', zoom.title);
    zoom.querySelector('span')!.textContent = value ? 'Zoom out' : 'Zoom';
    zoom.setAttribute('aria-pressed', String(value));
    position(x, y);
}

zoom.onclick = () => setZoom(!enlarged);
zoom.onkeydown = (event) => {
    if (!enlarged) return;
    const key = event.key;
    if (key === 'Escape') setZoom(false);
    if (!key.startsWith('Arrow')) return;
    event.preventDefault();
    position(
        focusX + (key === 'ArrowRight' ? 0.1 : key === 'ArrowLeft' ? -0.1 : 0),
        focusY + (key === 'ArrowDown' ? 0.1 : key === 'ArrowUp' ? -0.1 : 0),
    );
};
let drag: { id: number; x: number; y: number; originX: number; originY: number } | undefined;

function paintTip() {
    const count = design.paint?.length ?? 0;
    undo.disabled = clear.disabled = !count;
    tip.textContent = !paint.checked && !count ? '' :
        count === maxPaint ? 'All ' + maxPaint + ' strokes used. Undo a stroke to paint again.' :
        (paint.checked ? 'Tap a tile on the sign or artwork. Use the magnifier for detail. ' : '') +
        'Changing the text, layout, style, frame, directions or artwork clears painted tiles. ' + count + ' / ' + maxPaint;
}

function paintTile(x: number, y: number) {
    const frame = display.current;
    if (!frame?.pieces || (design.paint?.length ?? 0) >= maxPaint) return;
    const { pieces, width, height } = frame;
    const rect = sign.getBoundingClientRect();
    const column = Math.floor((x - rect.left) * width / rect.width);
    const row = Math.floor((y - rect.top) * height / rect.height);
    if (column < 0 || column >= width || row < 0 || row >= height) return;
    const id = pieces.ids[row * width + column];
    if (id === undefined || id === 0xffffffff || id < pieces.first) {
        tip.textContent = 'Choose a tile on the sign or artwork. Use Wall to change the surrounding tiles.';
        return;
    }
    const stroke = { tile: id - pieces.first, color: byId<HTMLInputElement>('brush').value };
    edit({ paint: [...(design.paint ?? []), stroke] });
}

paint.onchange = paintTip;
undo.onclick = () => edit({ paint: design.paint?.slice(0, -1) });
clear.onclick = () => edit({ paint: undefined });
sign.onpointerdown = (event) => {
    if (!event.isPrimary || event.button !== 0) return;
    sign.setPointerCapture(event.pointerId);
    drag = { id: event.pointerId, x: event.clientX, y: event.clientY, originX: focusX, originY: focusY };
};
sign.onpointermove = (event) => {
    if (!enlarged || !drag || drag.id !== event.pointerId) return;
    position(
        drag.originX - (event.clientX - drag.x) / (2 * wall.clientWidth),
        drag.originY - (event.clientY - drag.y) / (2 * wall.clientHeight),
    );
};
sign.onpointerup = (event) => {
    if (!drag || drag.id !== event.pointerId) return;
    if (Math.hypot(event.clientX - drag.x, event.clientY - drag.y) < 5) {
        if (!('kind' in active) && paint.checked && !byId('materials').hidden && !byId('editor-panel').hidden) {
            drag = undefined;
            paintTile(event.clientX, event.clientY);
            return;
        }
        const rect = wall.getBoundingClientRect();
        setZoom(!enlarged, (event.clientX - rect.left) / rect.width, (event.clientY - rect.top) / rect.height);
    }
    drag = undefined;
};
sign.onlostpointercapture = () => {
    drag = undefined;
};

let samplesStarted = false;
// Leave the shared worker free for direct sign links. Submit the style
// samples just behind the first mosaic, even if a sign is still finishing
// when the user switches tabs.
function startSamples() {
    if (samplesStarted) return;
    samplesStarted = true;
    for (const sample of document.querySelectorAll<HTMLCanvasElement>('canvas[data-style]')) {
        const style = sample.dataset.style as Style;
        void drawSample(sample, { design: { ...initial, text: 'NY', style }, width: 390, wall: false });
    }
}

// Keep only the latest edit while a render is in flight. A slow first frame
// must never replace the new name or re-enable exporting invalid input.
const compact = matchMedia('(max-width: 700px)');
let painting = false;
let validDraft = false;
let pending: Artwork | undefined;
async function refresh() {
    if (painting) return;
    painting = true;
    try {
        while (pending) {
            const current = pending;
            pending = undefined;
            const obsolete = () => current !== active || !!pending;
            const width = Math.min(previewLimit, Math.max(1600, Math.ceil(wall.clientWidth * 2.3)));
            const frame = raster({
                design: current, width, frame: fullscreenFrame(width),
                wall: true, vectorProof: draftPreview,
                preview: compact.matches ? 'compact' : 'wide',
            }, obsolete);
            if (!('kind' in current)) startSamples();
            const image = await frame;
            if (obsolete()) continue;
            if (!image) {
                const unavailable = current.view && !draftPreview && !modelSurface();
                display.clear();
                setZoom(false);
                sign.hidden = true;
                zoom.disabled = true;
                exportButton.disabled = copy.disabled = !unavailable;
                message.textContent = unavailable
                    ? '3D rendering requires WebGL 2.\n' + (mode.hidden
                        ? 'You can still copy a link or export an SVG.'
                        : 'Switch to Flat to preview this sign or export a PNG.')
                    : 'Could not render this design. Edit it to try again.';
                break;
            }
            display.show(image);
            shadePanel(sign);
            retrySamples();
            wall.classList.toggle('flat', isFlat(current));
            message.textContent = '';
            sign.hidden = false;
            if ('kind' in current) sign.removeAttribute('aria-description');
            else {
                const id = backgroundFor(current);
                const badge = current.badge ?? plaqueText(id);
                const detail = badge ? ', plaque ' + badge : '';
                const description = current.fullPlatform ? 'Full platform view, ' : 'Station wall, ';
                sign.setAttribute('aria-description', description + backgrounds[id].title + detail);
            }
            sign.setAttribute('aria-label', (current.view === 'model' ? '3D scene, ' : '') + describe(current));
            exportButton.disabled = zoom.disabled = copy.disabled = false;
            break;
        }
    } finally {
        painting = false;
        previewProgress(false);
        stage.setAttribute('aria-busy', 'false');
    }
}

function lines(enabled: boolean) {
    secondWrap.hidden = !enabled;
    byId('add-line').hidden = enabled;
    name.maxLength = enabled ? maxLength : 2 * maxLength;
    if (!enabled) second.value = '';
}

function captionLabels(paired: boolean) {
    const label = paired ? 'Right caption' : 'Second line';
    const pair = paired && !secondWrap.hidden;
    byId('name-label').textContent = pair ? 'Left caption' : paired ? 'Caption' : 'Station name';
    byId('second-caption').hidden = !pair;
    if (pair) byId('second-length').textContent = second.value.length + ' / ' + second.maxLength;
    if (second.placeholder !== label) {
        second.placeholder = label;
        second.setAttribute('aria-label', label);
        const remove = byId('remove-line');
        remove.title = paired ? 'Remove right caption' : 'Remove second line';
        remove.setAttribute('aria-label', remove.title);
        byId('add-line').textContent = paired ? '+ Add caption' : '+ Add a line';
        const balance = byId('balance');
        balance.textContent = paired ? 'Split text' : 'Balance lines';
        balance.title = paired ? 'Split text between captions' : 'Balance lines by letter width';
    }
    return label;
}

function edit(changes: Partial<Design> = {}) {
    const next: Design = { ...design, ...changes, view: 'model' };
    if (backgroundFor(next) !== backgroundFor(design)) {
        next.badge = undefined;
        next.fullPlatform = undefined;
    }
    // Keep unpublished lettering in the controls so Add lettering can restore
    // it. The plain panel's links, initials and exports only use its own name.
    const panel = next.tablet === 'panel';
    const input = lettering(panel ? panelName : name.value, name.maxLength);
    const frame = indFrame(next.tablet);
    const paired = frame?.form === 'squares' && typeof frame.arrangement === 'object';
    const secondLabel = captionLabels(paired);
    layout.hidden = secondWrap.hidden || printed(next.tablet);
    const auto = secondWrap.hidden && input.text.length > maxLength;
    const [text, last] = auto ? balanceLines(input.text, next) : [input.text, panel ? '' : second.value];
    const { error } = input;
    const extra = last.trim() ? lettering(last) : undefined;
    let problem = name.value.trim() ? error : '';
    if (extra?.error) problem = secondLabel + '. ' + extra.error;
    const directions: Direction[] = [];
    labels.forEach(({ field, arrow }, index) => {
        const label = field.value.trim() ? lettering(field.value, field.maxLength) : undefined;
        field.setAttribute('aria-invalid', String(!!label?.error));
        if (label?.error) problem = 'Destination ' + (index + 1) + '. ' + label.error;
        else if (label) directions.push({ text: label.text, arrow: arrow.value as Direction['arrow'] });
    });
    design = {
        ...next, text: problem ? '' : text, line2: extra?.text,
        layout: layout.hidden || layout.value !== 'subtitle' ? 'equal' : 'subtitle',
        directions, wear: slider.valueAsNumber / 100,
    };
    const options = exitChoices(design);
    byId('exit-picker').hidden = !options.length;
    if (options.length) {
        const complete = options.some(o => 'omitTip' in o) ? 'Complete arrow' : 'Centered';
        exitTiles.replaceChildren(new Option(complete, ''), ...options.map(o => new Option(o.title, o.id)));
    }
    // An edit can take the strip to a different exit. It must never
    // carry missing squares over to the new lettering or a shared link.
    design.exitTiles = exitTilesFor(design, next.exitTiles)?.id;
    exitTiles.value = design.exitTiles ?? '';
    byId('length').textContent = auto ? paired ? 'Auto · 2 captions' : 'Auto · 2 lines' : name.value.length + ' / ' + name.maxLength;
    byId('wear-value').textContent = slider.value + '%';
    name.setAttribute('aria-invalid', String(!!error && !!name.value.trim() || auto && !!extra?.error));
    second.setAttribute('aria-invalid', String(!auto && !!extra?.error));
    byId<HTMLButtonElement>('balance').disabled = !!error || !!extra?.error || (name.value + second.value).trim().length < 2;
    byId<HTMLButtonElement>('add-line').disabled = !!error && name.value.length > maxLength;
    byId('directions-tab').classList.toggle('used', !!directions.length);
    byId('art-tab').classList.toggle('used', !!design.motif);
    byId('materials-tab').classList.toggle('used', !!design.colors || !!design.grout || finishKeys.some(key => design[key] !== undefined) || !!design.paint?.length);
    paintTip();
    updatePalette();
    if (changes.background || changes.style || document.activeElement === name || !design.text) setZoom(false);
    queue(design, design.text ? undefined : problem || '');
}

function queue(next: Artwork, problem?: string) {
    if (recover) offerUndo(undefined);
    active = next;
    validDraft = problem === undefined;
    pending = validDraft ? next : undefined;
    copy.removeAttribute('data-copied');
    notice.textContent = '';
    byId('validation').textContent = problem ?? '';
    exportButton.disabled = zoom.disabled = copy.disabled = true;
    stage.setAttribute('aria-busy', String(!!pending));
    previewProgress(!!pending);
    if (!pending) {
        display.clear();
        setZoom(false);
        sign.hidden = true;
        message.textContent = !problem ? 'Type a name to begin' : 'Check the text below';
        return;
    }
    message.textContent = '';
    void refresh();
}

// Keep text from other placements in the local draft and out of copied links.
// Flat links retain lighting and wear so switching back restores the finish.
function visibleSign(draft: TransitSign): TransitSign {
    if (draft.kind === 'station') {
        const entrance = draft.placement === 'entrance';
        return {
            ...draft, routes: entrance ? draft.routes : '',
            accessible: draft.placement !== 'column' && draft.accessible,
            elevator: entrance && draft.accessible ? draft.elevator : '',
        };
    }
    if (draft.kind === 'wayfinding') {
        return { ...draft, rows: draft.rows.map(row => row.type === 'text' ? { ...row, routes: '' } : row) };
    }
    return draft;
}

function editSign(sign: TransitSign) {
    const draft: TransitSign = {
        ...sign, lighting: environment(signLight),
        view: rendering() === '3d' ? 'model' : undefined, flat: flatMode.checked ? true : undefined,
    };
    byId('sign-environment').hidden = byId('sign-weathering').hidden = isFlat(draft);
    drafts.set(draft.kind, draft);
    const next = visibleSign(draft);
    queue(next, validateSign(next));
}

const populateSign = setupSignControls(editSign);
function environment(control: HTMLSelectElement) {
    return isLighting(control.value) && control.value !== 'station' ? control.value : undefined;
}

function editBay(sign: BaySign) {
    const draft = { ...sign, lighting: environment(signLight), view: modelView(sign.style) };
    drafts.set(familyFor(draft), draft);
    const next = visibleBay(draft);
    queue(next, validateBay(next));
}

const populateBay = setupBayControls(editBay);

function editStreet(sign: StreetSign) {
    const draft: StreetSign = {
        ...sign, lighting: environment(signLight),
        view: rendering() === '3d' ? 'model' : undefined, flat: flatMode.checked ? true : undefined,
    };
    byId('sign-environment').hidden = byId('street-weathering').hidden = isFlat(draft);
    drafts.set('street', draft);
    queue(visibleStreet(draft), validateStreet(draft));
}

const populateStreet = setupStreetControls(editStreet);

// Rerender the full draft, including fields hidden by the current placement.
// Reloading the visible artwork here would discard those edits.
function renderDraft() {
    const draft = drafts.get(currentFamily())!;
    if (draft.kind === 'bay') editBay(draft);
    else if (draft.kind === 'street') editStreet(draft);
    else editSign(draft);
}

mode.onchange = signLight.onchange = () => {
    changed.add(currentFamily());
    renderDraft();
};
tileLight.onchange = () => {
    changed.add('mosaic');
    edit({ lighting: environment(tileLight) });
};
const quickFamily = byId<HTMLSelectElement>('quick-family');
quickFamily.onchange = () => {
    const family = quickFamily.value as DesignFamily;
    const system = systemFor(family);
    if (system === 'sf' || currentFamily() === 'street') selectFamily(family);
    else switchAgency(system, family);
};
const agencyButtons = document.querySelectorAll<HTMLButtonElement>('[data-agency]');
const familyButtons = document.querySelectorAll<HTMLButtonElement>('[data-family]');
const headings = {
    station: 'Subway station', wayfinding: 'Wayfinding', lirr: 'Long Island Rail Road', north: 'Metro-North Railroad',
};

function show(next: Artwork) {
    const family = familyFor(next);
    quickFamily.value = family;
    byId('fields').scrollTop = 0;
    const street = family === 'street';
    const mtaSign = !street && family !== 'mosaic' && !isBay(family);
    signLight.querySelector('option[value="station"]')!.textContent = street ? 'Fog' : 'Station';
    mode.hidden = mode.disabled = !mtaSign && !street;
    if (isFlat(next)) flatMode.checked = true;
    else modelMode.checked = true;
    const agency = systemFor(family);
    if (agency !== 'sf') {
        lastFamily[agency] = family;
        lastTransit = family;
    }
    byId('transit').setAttribute('aria-pressed', String(!street));
    byId('streets').setAttribute('aria-pressed', String(street));
    byId('street-controls').hidden = !street;
    const library = street ? 'Street library' : 'Station library';
    byId('library-label').textContent = library;
    byId('library-button').title = library;
    byId('library-button').setAttribute('aria-label', library);
    document.documentElement.dataset.network = agency;
    for (const button of agencyButtons) button.setAttribute('aria-pressed', String(button.dataset.agency === agency));
    for (const button of familyButtons) {
        button.hidden = systemFor(button.dataset.family as DesignFamily) !== agency;
        button.setAttribute('aria-pressed', String(button.dataset.family === family));
    }
    byId('mosaic-tabs').hidden = byId('mosaic-controls').hidden = family !== 'mosaic';
    byId('tile-environment').hidden = family !== 'mosaic';
    byId('sign-environment').hidden = byId('sign-heading').hidden = family === 'mosaic';
    byId('sign-controls').hidden = !mtaSign;
    byId('bay-controls').hidden = !isBay(family);
    if (family !== 'mosaic') byId('sign-heading').textContent = street ? 'Street names' : isBay(family)
        ? systems[agency] + ' · ' + allFamilies[family] : headings[family];
    display.discardPicks();
    setZoom(false);
}

function selectFamily(family: DesignFamily) {
    if (family === currentFamily()) return;
    if (family === 'mosaic') {
        // Keep the original fields, including incomplete or invalid input.
        show(design);
        edit();
    } else {
        const draft = drafts.get(family);
        if (draft?.kind === 'bay') {
            show(draft);
            signLight.value = draft.lighting ?? 'station';
            populateBay.restore(draft);
        } else load(draft ?? examplesFor(family)[0].design);
    }
}

// Street names and transit destinations keep independent, unfinished drafts.
byId('transit').onclick = () => selectFamily(lastTransit);
byId('streets').onclick = () => selectFamily('street');
for (const button of familyButtons) button.onclick = () => selectFamily(button.dataset.family as DesignFamily);
for (const id of ['mosaic-controls', 'sign-controls', 'bay-controls', 'street-controls']) {
    const controls = byId(id);
    controls.addEventListener('input', () => changed.add(currentFamily()));
    // Shuffle, route rows and vehicle choices can change a design without
    // firing input. Keep those drafts when carrying text between agencies.
    controls.addEventListener('click', event => {
        if (event.target instanceof Element && event.target.closest('button:not(#guide-button)')) changed.add(currentFamily());
    });
}

function customName() {
    // A valid edit can arrive while the previous frame is still blank.
    // Use the validated draft even if the worker hasn't painted it yet.
    if (!('kind' in active)) {
        if (active.tablet === 'panel' || !active.text) return '';
        return [name.value, second.value].join(' ').trim();
    }
    if (active.kind === 'street') return validateStreet(active) ? '' : active.name;
    if (active.kind === 'wayfinding') return '';
    if (active.kind === 'bay' ? validateBay(active) : validateSign(active)) return '';
    return active.name.replaceAll('\n', ' ');
}

function switchAgency(agency: Agency, choice?: DesignFamily) {
    const from = currentFamily();
    const target = choice ?? lastFamily[agency];
    // An explicit Mosaic selection must always open the tile editor. Only
    // the general MTA shortcut can use a platform sign for an incoming name.
    if (agency === systemFor(from) || choice === 'mosaic') {
        selectFamily(target);
        return;
    }
    // Seed a fresh agency with the user's wording. Never replace a draft,
    // even if its name is temporarily blank while the user is typing.
    if (changed.has(from) && !changed.has(target)) {
        const title = customName();
        if (title && isBay(target)) {
            const next = examplesFor(target)[0].design;
            if ('kind' in next && next.kind === 'bay' && !validateBay({ ...next, name: title })) {
                load({ ...next, name: title });
                changed.add(target);
                return;
            }
        }
        if (title && (target === 'station' || target === 'mosaic') && !changed.has('station')) {
            load({ kind: 'station', name: title, placement: 'platform', detail: '', routes: '',
                accessible: false, elevator: '', wear: 0.1 });
            changed.add('station');
            return;
        }
        if (title && (target === 'lirr' || target === 'north')) {
            const rail = examplesFor(target)[0].design;
            if ('kind' in rail && (rail.kind === 'north' || rail.kind === 'lirr') && title.length <= 42) {
                load({ ...rail, name: title, left: '', right: '' });
                changed.add(target);
                return;
            }
        }
    }
    selectFamily(target);
}

for (const button of agencyButtons) button.onclick = () => switchAgency(button.dataset.agency as Agency);

function load(next: Artwork) {
    show(next);
    if ('kind' in next) {
        signLight.value = next.lighting ?? 'station';
        if (next.kind === 'street') {
            populateStreet(next);
            return;
        }
        if (next.kind === 'bay') {
            populateBay.start(next);
            return;
        }
        populateSign(next);
        editSign(next);
        return;
    }
    paint.checked = false;
    design = { ...next };
    // Keep a legacy panel’s implicit Broadway courses when adding lettering.
    if (next.tablet === 'panel') design.background = backgroundFor(next);
    tileLight.value = next.lighting ?? 'station';
    lines(next.line2 !== undefined);
    name.value = next.text;
    second.value = next.line2 ?? '';
    slider.value = String(Math.round(next.wear * 100));
    layout.value = next.layout ?? 'equal';
    labels.forEach(({ field, arrow }, i) => {
        const destination = next.directions?.[i];
        field.value = destination?.text ?? '';
        arrow.value = destination?.arrow ?? (i ? 'right' : 'left');
    });
    for (const input of eras) input.checked = input.value === next.style;
    for (const input of artwork) input.checked = input.value === (next.motif ?? '');
    selectPanel('design', design);
    edit();
}

// Changing the geometry can give a tile's index to an entirely different
// piece. Finish-only edits leave both the cut map and the paint intact.
function recut(changes: Partial<Design> = {}) {
    display.discardPicks();
    edit({ ...changes, paint: undefined });
}
for (const field of [name, second, layout, ...labels.flatMap(d => [d.field, d.arrow])]) {
    field.oninput = () => recut();
}
exitTiles.onchange = () => recut({ exitTiles: exitTilesFor(design, exitTiles.value)?.id });
slider.oninput = () => edit();
function reframe() {
    // A different crop is still the same draft, including its validation
    // and any pending opportunity to undo a reset.
    if (!validDraft) return;
    display.discardPicks();
    pending = active;
    stage.setAttribute('aria-busy', 'true');
    previewProgress(true);
    void refresh();
}
compact.onchange = reframe;
setupFullscreen(reframe);

for (const input of eras) input.onchange = () => recut({
    style: input.value as Style, palette: 0, colors: undefined, ordinals: undefined,
    tablet: input.value === 'ind' ? 'indName' : undefined,
});
for (const input of document.querySelectorAll<HTMLInputElement>('[name="background"]')) {
    input.onchange = () => {
        display.discardPicks();
        edit({ background: input.value as Background });
    };
}
ordinals.onchange = () => recut({ ordinals: ordinals.checked || undefined });
const fullPlatform = byId<HTMLInputElement>('full-platform');
fullPlatform.onchange = () => {
    setZoom(false);
    display.discardPicks();
    edit({ fullPlatform: fullPlatform.checked || undefined });
};
const plaque = byId<HTMLInputElement>('plaque');
plaque.oninput = () => {
    const text = plaque.value.toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, plaque.maxLength);
    if (text !== plaque.value) plaque.value = text;
    edit({ badge: text || undefined });
};
tablet.onchange = () => {
    const frame = tablet.value as Tablet | '';
    // A named plaque has a matching setting. Glass cuts shared by
    // several stations keep the wall currently selected in the editor.
    const background = frame && isHistoricTablet(frame) ? historicWalls[frame] : design.background;
    recut({ tablet: frame || undefined, background });
};
byId('add-name').onclick = () => {
    recut({ tablet: 'broadway' });
    name.focus();
    name.select();
};
for (const input of swatches) input.onchange = () => edit({ palette: Number(input.value), colors: undefined });
for (const input of artwork) input.onchange = () => recut({ motif: input.value ? input.value as Motif : undefined });
for (const input of colors) {
    input.oninput = () => {
        const key = input.dataset.color!;
        edit(key === 'grout' ? { grout: input.value } : { colors: { ...design.colors, [key]: input.value } });
    };
}
for (const key of finishKeys) {
    const range = byId<HTMLInputElement>(key);
    range.oninput = () => edit({ [key]: range.valueAsNumber / 100 });
}
byId('restore').onclick = () => {
    tileLight.value = 'station';
    edit({ colors: undefined, grout: undefined, gloss: undefined, light: undefined, overhead: undefined, lighting: undefined });
};
byId('remove-line').onclick = () => {
    lines(false);
    name.focus();
    recut();
};
function balance() {
    const parts = balanceLines([name.value, second.value].join(' '), design);
    lines(true);
    [name.value, second.value] = parts;
    layout.value = 'equal';
    setZoom(false);
    recut();
}
byId('balance').onclick = balance;
byId('add-line').onclick = () => {
    if (name.value.length > maxLength) balance();
    else {
        lines(true);
        layout.value = 'equal';
        edit();
    }
    second.focus();
};
byId('shuffle').onclick = () => {
    const examples = ['ASTOR PLACE', '23RD ST.', 'BROOKLYN', 'UNION SQ', 'CANAL ST', 'BOWERY', 'GRAND ST', 'BROADWAY', 'CITY HALL'];
    const options = examples.filter(s => s !== design.text);
    name.value = options[Math.floor(Math.random() * options.length)];
    setZoom(false);
    recut();
};
function offerUndo(restore: (() => void) | undefined) {
    recover = restore;
    const action = restore ? 'Undo reset' : 'Reset';
    reset.toggleAttribute('data-recover', !!restore);
    reset.title = restore ? action : 'Reset design';
    reset.setAttribute('aria-label', action);
    reset.querySelector('span')!.textContent = action;
}

// Use the original fields for mosaics. A blank destination, an invalid
// character or an automatic line break may be absent in the rendered design.
function beforeReset() {
    const family = currentFamily();
    const wasEdited = changed.has(family);
    const address = location.href;
    const draft = drafts.get(family) ?? {
        ...design, text: name.value, line2: secondWrap.hidden ? undefined : second.value,
        directions: labels.map(({ field, arrow }) => ({ text: field.value, arrow: arrow.value as Direction['arrow'] })),
    };
    const panel = document.querySelector('[role="tab"][aria-selected="true"]')!.getAttribute('aria-controls')!;
    const paintingTiles = paint.checked;
    const vehicle = populateBay.rememberVehicle();
    return () => {
        history.replaceState(null, '', address);
        load(draft);
        if (wasEdited) changed.add(family);
        if ('kind' in draft) {
            if (draft.kind === 'bay') vehicle();
        } else {
            selectPanel(panel, design);
            paint.checked = paintingTiles;
            paintTip();
        }
    };
}

reset.onclick = () => {
    if (recover) {
        recover();
        return;
    }
    const restore = beforeReset();
    history.replaceState(null, '', location.pathname + location.search);
    changed.delete(currentFamily());
    const example = !('kind' in active) ? princeStreet : active.kind === 'bay'
        ? bayExample(bayStyle(active.style)) : examplesFor(active.kind)[0].design;
    load(renderExample(example, rendering()));
    offerUndo(restore);
};

let copyFeedback: number | undefined;
async function shareLink() {
    const current = active;
    const url = !('kind' in current) ? editableLink(current, location.href)
        : current.kind === 'street' ? streetLink(current, location.href)
        : current.kind === 'bay' ? bayLink(current, location.href) : signLink(current, location.href);
    try {
        await navigator.clipboard.writeText(url);
        if (current === active) {
            notice.textContent = 'Editable link copied.';
            copy.setAttribute('data-copied', '');
            clearTimeout(copyFeedback);
            copyFeedback = window.setTimeout(() => copy.removeAttribute('data-copied'), 2200);
        }
    } catch {
        if (current !== active) return;
        const manual = byId<HTMLInputElement>('manual-link');
        manual.value = url;
        byId<HTMLDialogElement>('link-dialog').showModal();
        manual.select();
    }
}
copy.onclick = () => { void shareLink(); };
byId('guide-button').onclick = () => guide.showModal();
for (const dialog of document.querySelectorAll('dialog')) {
    dialog.addEventListener('click', (event) => {
        if (event.target !== dialog) return;
        const box = dialog.getBoundingClientRect();
        if (event.clientX < box.left || event.clientX > box.right || event.clientY < box.top || event.clientY > box.bottom)
            dialog.close();
    });
}
function openLink() {
    // Browser history can restore another design under a modal. Invalidate
    // the old file, preview and manual-copy link before switching walls.
    for (const dialog of document.querySelectorAll<HTMLDialogElement>('dialog[open]')) dialog.close();
    const shared = readStreet(location.hash) ?? readBay(location.hash) ?? readSign(location.hash) ?? readDesign(location.hash);
    load(shared ?? princeStreet);
    if (shared) changed.add(currentFamily());
    if (location.hash && !shared) notice.textContent = 'This link could not be read. Showing the original design.';
}
window.addEventListener('hashchange', openLink);
setupPickers(() => design);
setupLibrary(example => {
    load(example);
    changed.add(currentFamily());
}, currentFamily, rendering, () => changed.has(currentFamily()) ? customName() : '');
setupExport(() => active);
openLink();
