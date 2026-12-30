import { modelSurface } from '../rendering/context.ts';
import { setupStreetControls } from '../streets/controls.ts';
import { readStreetLink, streetLink } from '../streets/links.ts';
import { describeStreets, streetLayout, streetName, validateStreets } from '../streets/corner.ts';
import { streetDraft, visibleStreet, type StreetDraft } from '../streets/draft.ts';
import { systems, systemFor, allFamilies, bayExample, bayStyle, examplesFor, familyFor, isBay, isCity, isStreetFamily, modelView, renderExample, type Agency, type DesignFamily, type Rendering } from '../signs/agencies.ts';
import type { BaySign } from '../signs/bay/bay-art.ts';
import { setupBayControls, visibleBay } from './bay-controls.ts';
import { bayLink, readBay, validateBay } from '../signs/bay/bay-links.ts';
import { reflectsTube } from '../mosaic/walls/platform-depth.ts';
import { exitChoices, exitTilesFor } from '../mosaic/ind/exit-tiles.ts';
import { hasRim, independentExits, indFrame, pairedCaptions } from '../mosaic/ind/frames.ts';
import { borderless, canarsieArrow, colorsFor, finishKeys, groutColor, overheadLevel, printed, isHistoricTablet, princeStreet, lettering, maxLength, maxPaint, mosaicLook, panelName, styles, tablets, tabletStyle, type Design, type Direction, type MosaicLook, type Motif, type Style, type Tablet, type TileColor } from '../mosaic/design.ts';
import { mosaicDisplay } from './mosaic-display.ts';
import { showPercentage } from './percentage.ts';
import { fullscreenFrame, setupFullscreen, shadePanel } from './fullscreen.ts';
import { setupExport } from './export.ts';
import { isLighting } from '../rendering/lighting.ts';
import { balanceLines } from '../mosaic/lines.ts';
import type { Preview } from '../mosaic/layout.ts';
import { editableLink, readMosaicLink } from '../mosaic/links.ts';
import { byId, progressIndicator, retrySamples } from '../rendering/painting.ts';
import { setupSignControls } from './sign-controls.ts';
import { readSign, signLink, validateSign } from '../signs/sign-links.ts';
import { families, isFlat, placements, type Artwork, type TransitSign } from '../signs/signs.ts';
import { draftPreview, previewLimit } from './previews.ts';
import { setupLibrary } from './library.ts';
import { backgroundFor, backgrounds, historicWalls, plaqueText } from '../mosaic/walls/catalog.ts';
import { setupPickers } from './pickers.ts';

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
const undoSwitch = byId<HTMLButtonElement>('undo-switch');
interface Recovery {
    kind: 'reset' | 'switch';
    restore: () => void;
}
let recovery: Recovery | undefined;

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
const lookPicker = byId<HTMLFieldSetElement>('mosaic-look');
const looks = lookPicker.querySelectorAll<HTMLInputElement>('input');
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
let mosaicStop: string | undefined;

let active: Artwork = design;
const previewProgress = progressIndicator(byId('progress'), () => 'kind' in active ? 'Updating sign…' : 'Updating mosaic…');
const drafts = new Map<DesignFamily, TransitSign | BaySign | StreetDraft>();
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
        return [systems[current.city], ...describeStreets(current)].filter(Boolean).join(', ');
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


function updatePalette(look: MosaicLook) {
    for (const input of looks) input.checked = input.value === look;
    updateWall(mosaicStop);
    if (frameStyle !== design.style) {
        const options = (Object.keys(tablets) as Tablet[])
            .filter(key => tabletStyle(key) === design.style)
            .map(key => new Option(indFrame(key)?.title ?? tablets[key], key));
        if (design.style === 'ind') tablet.replaceChildren(...options, new Option('Wide spacing', ''));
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
    // Spring St's extension has a solid ceramic border. Only the
    // optional exit strip has an extra rim of glass.
    const simpleBorder = design.style === 'ind' || design.tablet === 'springTile';
    swatches.forEach((input, i) => {
        const p = palettes[i];
        input.checked = !design.colors && i === design.palette;
        input.setAttribute('aria-label', p.name);
        const label = input.labels![0];
        label.title = p.name;
        label.style.setProperty('--base', borderless(design.tablet) ? p.outer : p.field);
        label.style.setProperty('--stripe', simpleBorder ? p.outer : p.trim);
        label.style.setProperty('--end', simpleBorder ? p.letter : p.accent);
    });
    byId('palette-name').textContent = design.colors ? 'Custom colors' : palettes[design.palette].name;
    const palette = colorsFor(design);
    const frame = indFrame(design.tablet);
    const mixed = frame?.form === 'name' && frame.grid.mixed;
    const rim = design.tablet === 'springTile' ? !!design.directions?.length : hasRim(frame);
    for (const input of colors) {
        const key = input.dataset.color as TileColor | 'grout';
        input.parentElement!.hidden = key === 'outer'
            ? borderless(design.tablet) || canarsieArrow(design.tablet)
            : simpleBorder && (key === 'trim' || key === 'rim' && !rim || key === 'accent' && !mixed);
        input.value = key === 'grout' ? groutColor(design) : palette[key];
    }
    for (const key of finishKeys) {
        const range = byId<HTMLInputElement>(key);
        if (key === 'overhead') range.parentElement!.hidden = !reflectsTube(design);
        const value = key === 'overhead' ? overheadLevel(design) : design[key] ?? .5;
        range.value = String(Math.round(100 * value));
        showPercentage(range);
    }
}

const display = mosaicDisplay(sign, wall, (x, y) => {
    if ('kind' in active || !paint.checked || byId('materials').hidden || byId('editor-panel').hidden) return false;
    paintTile(x, y);
    return true;
}, showRenderError);

function paintTip() {
    const count = design.paint?.length ?? 0;
    undo.disabled = clear.disabled = !count;
    tip.textContent = !paint.checked && !count ? '' :
        count === maxPaint ? 'All ' + maxPaint + ' strokes used. Undo a stroke to paint again.' :
        (paint.checked ? 'Tap a tile on the sign or artwork. Use the magnifier for detail. ' : '') +
        'Changing the text, layout, station style, frame, directions or artwork clears painted tiles. ' + count + ' / ' + maxPaint;
}

function paintTile(x: number, y: number) {
    const hit = display.tileAt(x, y);
    if (!hit || (design.paint?.length ?? 0) >= maxPaint) return;
    const { id, paintRanges } = hit;
    const range = paintRanges.find(({ start, end }) => id >= start && id < end);
    if (!range) {
        tip.textContent = 'Choose a tile on the sign or artwork. Use Wall to change the surrounding tiles.';
        return;
    }
    const stroke = { tile: id - range.offset, color: byId<HTMLInputElement>('brush').value };
    edit({ paint: [...(design.paint ?? []), stroke] });
}

paint.onchange = paintTip;
undo.onclick = () => edit({ paint: design.paint?.slice(0, -1) });
clear.onclick = () => edit({ paint: undefined });

const compact = matchMedia('(max-width: 700px)');
const sideBySide = matchMedia('(min-width: 960px), (min-width: 800px) and (orientation: landscape)');
let requestedCrop: Preview | undefined;

function previewCrop(current: Artwork): Preview {
    if (compact.matches) return 'compact';
    const twoColumns = !('kind' in current) || (current.kind === 'street' && 'second' in current);
    return sideBySide.matches && twoColumns ? 'studio' : 'wide';
}

// Sticky controls and keyboard focus scrolling need the same offset.
// Measure the actual stage so it follows wrapping, zoom and type size.
new ResizeObserver(([entry]) => {
    document.documentElement.style.setProperty('--stage-height', entry.borderBoxSize[0].blockSize + 'px');
}).observe(stage.parentElement!, { box: 'border-box' });
// A flat sign can finish while a mosaic is still downloading the 3D
// camera. Let each path run once and keep only the latest pending edit.
const inFlight = new Set<'flat' | 'model'>();
let validDraft = false;
let pending: Artwork | undefined;

function setPreviewBusy(busy: boolean) {
    stage.setAttribute('aria-busy', String(busy));
    previewProgress(busy);
    // Give the first mosaic priority over its style samples. Clearing the
    // name can also end the wait without a finished frame.
    if (!busy && !('kind' in active)) {
        for (const sample of document.querySelectorAll<HTMLImageElement>('#era img[hidden]')) sample.hidden = false;
    }
}

function showRenderError() {
    const unavailable = active.view && !draftPreview && !modelSurface();
    display.clear();
    sign.hidden = true;
    zoom.disabled = true;
    exportButton.disabled = copy.disabled = !unavailable;
    message.textContent = unavailable
        ? '3D rendering requires WebGL 2.\n' + (mode.hidden
            ? 'You can still copy a link or export an SVG.'
            : 'Switch to Flat to preview this sign or export a PNG.')
        : 'Could not render this design. Edit it to try again.';
}

async function refresh() {
    const current = pending;
    if (!current) return;
    const path = isFlat(current) ? 'flat' : 'model';
    if (inFlight.has(path)) return;
    inFlight.add(path);
    pending = undefined;
    const obsolete = () => current !== active || !!pending;
    try {
        const width = Math.min(previewLimit, Math.max(1600, Math.ceil(wall.clientWidth * 2.3)));
        requestedCrop = previewCrop(current);
        const rendered = await display.show({
            design: current, width, frame: fullscreenFrame(width),
            wall: true, vectorProof: draftPreview,
            preview: requestedCrop,
            pickTiles: true,
        }, obsolete);
        if (obsolete()) return;
        if (!rendered) return showRenderError();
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
    } finally {
        inFlight.delete(path);
        if (pending) void refresh();
        else if (current === active) setPreviewBusy(false);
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
        byId('add-line').textContent = paired ? '+ Add caption' : '+ Add line';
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
        mosaicStop = undefined;
    }
    // Keep unpublished lettering in the controls so Add lettering can restore
    // it. The plain panel's links, initials and exports only use its own name.
    const panel = next.tablet === 'panel';
    const input = lettering(panel ? panelName : name.value, name.maxLength);
    const frame = indFrame(next.tablet);
    const paired = pairedCaptions(frame);
    const secondLabel = captionLabels(paired);
    layout.hidden = secondWrap.hidden || paired || printed(next.tablet);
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
    byId('lettering').classList.toggle('auto', auto);
    byId('length').textContent = auto ? paired ? 'Auto · 2 captions' : 'Auto · 2 lines' : name.value.length + ' / ' + name.maxLength;
    showPercentage(slider);
    name.setAttribute('aria-invalid', String(!!error && !!name.value.trim() || auto && !!extra?.error));
    second.setAttribute('aria-invalid', String(!auto && !!extra?.error));
    byId<HTMLButtonElement>('balance').disabled = !!error || !!extra?.error || (name.value + second.value).trim().length < 2;
    byId<HTMLButtonElement>('add-line').disabled = !!error && name.value.length > maxLength;
    byId('directions-tab').classList.toggle('used', !!directions.length);
    byId('art-tab').classList.toggle('used', !!design.motif);
    byId('materials-tab').classList.toggle('used', !!design.colors || !!design.grout || finishKeys.some(key => design[key] !== undefined) || !!design.paint?.length);
    paintTip();
    // Keep the wall's suggestion out of the user's preference for the
    // next example. Links and exports keep the visible look even if the
    // user removes the surrounding wall in the export sheet.
    const look = mosaicLook(design);
    updatePalette(look);
    queue({ ...design, look }, design.text ? undefined : problem || '');
}

function queue(next: Artwork, problem?: string) {
    if (recovery) offerUndo();
    active = next;
    validDraft = problem === undefined;
    pending = validDraft ? next : undefined;
    copy.removeAttribute('data-copied');
    notice.textContent = '';
    byId('validation').textContent = problem ?? '';
    exportButton.disabled = zoom.disabled = copy.disabled = true;
    setPreviewBusy(!!pending);
    if (!pending) {
        display.clear();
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
        ...sign, lighting: signLighting(),
        view: rendering() === '3d' ? 'model' : undefined, flat: flatMode.checked ? true : undefined,
    };
    byId('sign-environment').hidden = byId('sign-weathering').hidden = isFlat(draft);
    drafts.set(draft.kind, draft);
    const next = visibleSign(draft);
    queue(next, validateSign(next));
}

const populateSign = setupSignControls(editSign);
function signLighting() {
    const { value } = signLight;
    return isLighting(value) && value !== 'station' ? value : undefined;
}

function editBay(sign: BaySign) {
    const draft = { ...sign, lighting: signLighting(), view: modelView(sign.style) };
    drafts.set(familyFor(draft), draft);
    const next = visibleBay(draft);
    queue(next, validateBay(next));
}

const populateBay = setupBayControls(editBay);

function editStreet(sign: StreetDraft) {
    const draft: StreetDraft = {
        ...sign, lighting: signLighting(),
        view: rendering() === '3d' ? 'model' : undefined, flat: flatMode.checked ? true : undefined,
    };
    byId('sign-environment').hidden = byId('street-weathering').hidden = !!draft.flat;
    byId('street-view').hidden = draft.layout === 'single' || !!draft.flat;
    const next = visibleStreet(draft);
    const layout = streetLayout(next);
    if ('kind' in active && active.kind === 'street' && layout !== streetLayout(active)) display.invalidate('layout');
    wall.classList.toggle('stacked', layout === 'stacked' || layout === 'sheet');
    drafts.set(familyFor(next), draft);
    queue(next, validateStreets(next));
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
// Clicking the suggested look also selects it for subsequent examples.
for (const input of looks) input.onclick = () => {
    if (input.value === design.look) return;
    changed.add('mosaic');
    edit({ look: input.value as MosaicLook });
};
const menu = byId('design-menu');
const shortcuts = byId('shortcuts');
const switcher = byId('switch-design');
const agencyButtons = document.querySelectorAll<HTMLButtonElement>('[data-agency]');
const familyButtons = document.querySelectorAll<HTMLButtonElement>('[data-family]');
const headings = {
    station: 'Subway station', wayfinding: 'Wayfinding', lirr: 'Long Island Rail Road', north: 'Metro-North Railroad',
};

function show(next: Artwork) {
    const family = familyFor(next);
    byId('fields').scrollTop = 0;
    const street = isStreetFamily(family);
    if (!street) wall.classList.remove('stacked');
    const mtaSign = !street && family !== 'mosaic' && !isBay(family);
    signLight.querySelector('option[value="station"]')!.textContent = street ? family === 'street' ? 'Fog' : 'Overcast' : 'Station';
    mode.hidden = mode.disabled = !mtaSign && !street;
    if (isFlat(next)) flatMode.checked = true;
    else modelMode.checked = true;
    const agency = systemFor(family);
    if (!isCity(agency)) {
        lastFamily[agency] = family;
        lastTransit = family;
    }
    byId('transit').hidden = !street;
    shortcuts.hidden = street;
    byId('system-name').textContent = systems[agency];
    byId('type-name').textContent = street ? 'Streets' : allFamilies[family];
    switcher.ariaLabel = (street ? 'Streets, ' + systems[agency] : systems[agency] + ' ' + allFamilies[family]) + ', change design';
    byId('street-controls').hidden = !street;
    const library = street ? 'Street library' : 'Station library';
    byId('library-button').title = library;
    byId('library-button').setAttribute('aria-label', library);
    document.documentElement.dataset.network = agency;
    for (const button of agencyButtons) button.setAttribute('aria-pressed', String(button.dataset.agency === agency));
    for (const button of familyButtons) {
        if (button.parentElement === shortcuts) button.hidden = systemFor(button.dataset.family as DesignFamily) !== agency;
        button.setAttribute('aria-pressed', String(button.dataset.family === family));
    }
    byId('mosaic-tabs').hidden = byId('mosaic-controls').hidden = family !== 'mosaic';
    byId('wall-context').hidden = family !== 'mosaic';
    lookPicker.hidden = lookPicker.disabled = family !== 'mosaic';
    byId('sign-environment').hidden = byId('sign-heading').hidden = family === 'mosaic';
    byId('sign-controls').hidden = !mtaSign;
    byId('bay-controls').hidden = !isBay(family);
    if (family !== 'mosaic') byId('sign-heading').textContent = street ? 'Street names' : isBay(family)
        ? systems[agency] + ' · ' + allFamilies[family] : headings[family];
    display.invalidate('layout');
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

byId('transit').onclick = () => selectFamily(lastTransit);
// Tab can skip every menu button in WebKit. Dismiss on arrival at the
// next control, even when the menu itself never received focus.
document.addEventListener('focusin', event => {
    if (!menu.matches(':popover-open') || event.target === switcher) return;
    if (event.target instanceof Node && !menu.contains(event.target)) menu.hidePopover();
});
menu.onclick = event => {
    if (event.target instanceof Element && event.target.closest('button')) {
        menu.hidePopover();
        switcher.focus({ preventScroll: true });
    }
};
for (const button of familyButtons) button.onclick = () => {
    const family = button.dataset.family as DesignFamily;
    const system = systemFor(family);
    if (isCity(system)) selectFamily(family);
    else switchAgency(system, family);
};
for (const id of ['mosaic-controls', 'sign-controls', 'bay-controls', 'street-controls']) {
    const controls = byId(id);
    controls.addEventListener('input', event => {
        if (event.target !== byId('wall-search')) changed.add(currentFamily());
    });
    // Shuffle, route rows and vehicle choices can change a design without
    // firing input. Keep those drafts when carrying text between agencies.
    controls.addEventListener('click', event => {
        if (event.target instanceof Element && event.target.closest('button:not(#guide-button, #wall-map, #street-map, #undo-switch)')) {
            changed.add(currentFamily());
        }
    });
}

function customName() {
    // A valid edit can arrive while the previous frame is still blank.
    // Use the validated draft even if the worker hasn't painted it yet.
    if (!('kind' in active)) {
        if (active.tablet === 'panel' || !active.text) return '';
        if (independentExits(indFrame(active.tablet))) {
            // Only an automatic split puts both destinations in the same input.
            return secondWrap.hidden && active.line2 ? balanceLines(name.value, active)[0] : name.value.trim();
        }
        return [name.value, second.value].join(' ').trim();
    }
    if (active.kind === 'street') return validateStreets(active) ? '' : streetName(active);
    if (active.kind === 'wayfinding') return '';
    if (active.kind === 'bay' ? validateBay(active) : validateSign(active)) return '';
    return active.name.replaceAll('\n', ' ');
}

function switchAgency(agency: Agency, choice?: DesignFamily) {
    const from = currentFamily();
    const target = choice ?? lastFamily[agency];
    // Street names never seed transit destinations. Only the general MTA
    // shortcut can use a platform sign for an incoming transit name.
    if (isStreetFamily(from) || agency === systemFor(from) || choice === 'mosaic') {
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

function load(next: Artwork | StreetDraft, origin?: { stop?: string; photo?: StreetDraft['photo'] }) {
    if ('kind' in next && next.kind === 'street') {
        show(visibleStreet(next));
        signLight.value = next.lighting ?? 'station';
        populateStreet(origin?.photo ? { ...streetDraft(next), photo: origin.photo } : next);
        return;
    }
    show(next);
    if ('kind' in next) {
        signLight.value = next.lighting ?? 'station';
        if (next.kind === 'bay') {
            populateBay.start(next);
            return;
        }
        populateSign(next);
        editSign(next);
        return;
    }
    paint.checked = false;
    mosaicStop = sharedWallStop(next, origin?.stop);
    design = { ...next };
    // Keep a legacy panel’s implicit Broadway courses when adding lettering.
    if (next.tablet === 'panel') design.background = backgroundFor(next);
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
    selectPanel('design');
    edit();
}

// Changing the geometry can give a tile's index to an entirely different
// piece. Finish-only edits leave both the cut map and the paint intact.
function recut(changes: Partial<Design> = {}) {
    display.invalidate('layout');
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
    display.invalidate('crop');
    pending = active;
    setPreviewBusy(true);
    void refresh();
}
compact.onchange = sideBySide.onchange = () => {
    // Rotating a phone can change both queries. The first callback
    // already sees the new orientation and requests the right crop.
    if (requestedCrop !== previewCrop(active) && !document.documentElement.classList.contains('immersive')) reframe();
};
setupFullscreen(reframe);

for (const input of eras) input.onchange = () => recut({
    style: input.value as Style, palette: 0, colors: undefined, ordinals: undefined,
    tablet: input.value === 'ind' ? 'indName' : undefined,
});
ordinals.onchange = () => recut({ ordinals: ordinals.checked || undefined });
const fullPlatform = byId<HTMLInputElement>('full-platform');
fullPlatform.onchange = () => {
    changed.add('mosaic');
    display.invalidate('layout');
    edit({ fullPlatform: fullPlatform.checked || undefined });
};
const plaque = byId<HTMLInputElement>('plaque');
plaque.oninput = () => {
    const text = plaque.value.toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, plaque.maxLength);
    if (text !== plaque.value) plaque.value = text;
    // The neighboring tablet at Spring St grows with its plaque. Keep the
    // painted cuts but wait for the new crop before accepting another tap.
    display.invalidate('crop');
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
    edit({ colors: undefined, grout: undefined, gloss: undefined, light: undefined, overhead: undefined });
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
    recut();
};
function offerUndo(next?: Recovery) {
    recovery = next;
    undoSwitch.hidden = next?.kind !== 'switch';
    if (!undoSwitch.hidden) {
        const street = isStreetFamily(currentFamily());
        undoSwitch.title = street ? 'Restore your previous street design' : 'Restore your previous mosaic';
        undoSwitch.querySelector('span')!.textContent = street ? 'Undo copy' : 'Undo switch';
    }
    const undoReset = next?.kind === 'reset';
    const action = undoReset ? 'Undo reset' : 'Reset';
    reset.toggleAttribute('data-recover', undoReset);
    reset.title = undoReset ? action : 'Reset design';
    reset.setAttribute('aria-label', action);
    reset.querySelector('span')!.textContent = action;
}

// Use the original fields for mosaics. A blank destination, an invalid
// character or an automatic line break may be absent in the rendered design.
function rememberDraft(family: DesignFamily) {
    const wasEdited = changed.has(family);
    const stop = mosaicStop;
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
        load(draft, { stop });
        if (wasEdited) changed.add(family);
        else changed.delete(family);
        if ('kind' in draft) {
            if (draft.kind === 'bay') vehicle();
        } else {
            selectPanel(panel);
            paint.checked = paintingTiles;
            paintTip();
        }
    };
}

reset.onclick = () => {
    if (recovery?.kind === 'reset') {
        recovery.restore();
        return;
    }
    const restore = rememberDraft(currentFamily());
    history.replaceState(null, '', location.pathname + location.search);
    changed.delete(currentFamily());
    const example = !('kind' in active) ? princeStreet : active.kind === 'bay'
        ? bayExample(bayStyle(active.style)) : examplesFor(currentFamily())[0].design;
    load(renderExample(example, rendering()));
    offerUndo({ kind: 'reset', restore });
};

undoSwitch.onclick = () => {
    if (recovery?.kind !== 'switch') return;
    recovery.restore();
    if (isStreetFamily(currentFamily())) byId('street-name').focus();
    else document.querySelector<HTMLButtonElement>('#mosaic-tabs [aria-selected="true"]')!.focus();
};

let copyFeedback: number | undefined;
async function shareLink() {
    const current = active;
    const draft = drafts.get(currentFamily());
    const url = !('kind' in current) ? editableLink(current, location.href, mosaicStop)
        : current.kind === 'street' ? streetLink(current, location.href, draft?.kind === 'street' ? draft.photo?.id : undefined)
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
    const street = readStreetLink(location.hash);
    const other = street?.design ?? readBay(location.hash) ?? readSign(location.hash);
    const mosaic = other ? undefined : readMosaicLink(location.hash);
    const shared = other ?? mosaic?.design;
    load(shared ?? princeStreet, street ?? mosaic);
    if (shared) changed.add(currentFamily());
    if (mosaic?.paintReset) notice.textContent = 'The tile shapes have changed. This design opened without its old brush strokes.';
    if (location.hash && !shared) notice.textContent = 'This link could not be read. Showing the original design.';
}
window.addEventListener('hashchange', openLink);
const { selectPanel, updateWall, sharedWallStop } = setupPickers(() => design, background => {
    display.invalidate('layout');
    edit({ background });
});
setupLibrary({
    load(example, entry) {
        // A street map can cross cities. Protect the draft that would be
        // overwritten, even if that city's controls are currently hidden.
        const replacing = entry.family === 'mosaic' || isStreetFamily(entry.family);
        const restore = replacing && changed.has(entry.family) ? rememberDraft(entry.family) : undefined;
        load(example, entry);
        changed.add(currentFamily());
        if (restore) offerUndo({ kind: 'switch', restore });
    },
    currentFamily,
    rendering: () => ({ mode: rendering(), look: design.look }),
    currentName: () => changed.has(currentFamily()) ? customName() : '',
});
setupExport(() => active);
openLink();
