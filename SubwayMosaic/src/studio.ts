import { agencies, agencyFor, allFamilies, bayExample, bayFamily, bayStyle, examplesFor, isBay, scenes, type Agency, type DesignFamily } from './agencies.ts';
import { isWideScene, lightboxCameras, type BaySign } from './bay-art.ts';
import { setupBayControls, visibleBay } from './bay-controls.ts';
import { bayLink, readBay, validateBay } from './bay-links.ts';
import { colorsFor, groutColor, initial, lettering, maxLength, maxPaint, styles, type Design, type Direction, type Motif, type Style, type TileColor } from './design.ts';
import type { Painting } from './paint.worker.ts';
import { setupExport } from './export.ts';
import { isLighting } from './lighting.ts';
import { balanceLines } from './lines.ts';
import { editableLink, readDesign } from './links.ts';
import { byId, draw, progressIndicator, raster } from './painting.ts';
import { setupSignControls } from './sign-controls.ts';
import { readSign, signLink, validateSign } from './sign-links.ts';
import { families, isFlat, placements, type Artwork, type TransitSign } from './signs.ts';
import { selectPanel, setupPickers } from './pickers.ts';

const second = byId<HTMLInputElement>('second');
const layout = byId<HTMLSelectElement>('layout');
const labels = [0, 1].map(i => ({
    field: byId<HTMLInputElement>('direction-' + i),
    arrow: byId<HTMLSelectElement>('arrow-' + i),
}));
const copy = byId<HTMLButtonElement>('copy-link');
const notice = byId('notice');
const paint = byId<HTMLInputElement>('paint');
const tip = byId('paint-tip');
const undo = byId<HTMLButtonElement>('undo');
const clear = byId<HTMLButtonElement>('clear-paint');
let pieces: Painting['pieces'];
const colors = document.querySelectorAll<HTMLInputElement>('[data-color]');
const artwork = document.querySelectorAll<HTMLInputElement>('[name="motif"]');
const finish = ['gloss', 'light'] as const;
const name = byId<HTMLInputElement>('name');
const mode = byId<HTMLFieldSetElement>('sign-mode');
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
const swatches = document.querySelectorAll<HTMLInputElement>('input[name="palette"]');
const eras = document.querySelectorAll<HTMLInputElement>('input[name="style"]');
const samples = document.querySelectorAll<HTMLCanvasElement>('[data-style]');
let design = { ...initial };

let active: Artwork = design;
const previewProgress = progressIndicator(byId('progress'), () => 'kind' in active ? 'Updating sign…' : 'Updating mosaic…');
const drafts = new Map<DesignFamily, TransitSign | BaySign>();
const sceneDrafts = new Map<string, BaySign>();
const lastFamily: Record<Agency, DesignFamily> = { mta: 'mosaic', muni: 'metro', bart: 'stripe' };
const changed = new Set<DesignFamily>();

function currentFamily(): DesignFamily {
    if (!('kind' in active)) return 'mosaic';
    return active.kind === 'bay' ? bayFamily(active) : active.kind;
}

function describe(current: Artwork) {
    if (!('kind' in current)) {
        const name = [current.text, current.line2].filter(Boolean).join(' / ');
        const signs = current.directions?.map(d => d.text + ' (' + d.arrow + ')') ?? [];
        return [name + ' in the ' + styles[current.style].title + ' style', ...signs, current.motif].filter(Boolean).join(', ');
    }
    if (current.kind === 'bay') {
        const style = bayStyle(current.style);
        const camera = !current.view ? '' : current.view === 'led' ? 'LED display, straight on'
            : current.view === '3d' ? '3D close-up' : lightboxCameras[current.view];
        return [agencies[agencyFor(style.family)], style.title, camera, current.line, current.name, current.detail, current.option]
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
    const palettes = styles[design.style].palettes;
    swatches.forEach((input, i) => {
        const p = palettes[i];
        input.checked = !design.colors && i === design.palette;
        input.setAttribute('aria-label', p.name);
        const label = input.labels![0];
        label.title = p.name;
        label.style.setProperty('--base', p.field);
        label.style.setProperty('--stripe', design.style === 'ind' ? p.outer : p.trim);
        label.style.setProperty('--end', design.style === 'ind' ? p.letter : p.accent);
    });
    byId('palette-name').textContent = design.colors ? 'Custom colors' : palettes[design.palette].name;
    const palette = colorsFor(design);
    for (const input of colors) {
        const key = input.dataset.color as TileColor | 'grout';
        input.parentElement!.hidden = design.style === 'ind' && ['trim', 'rim', 'accent'].includes(key);
        input.value = key === 'grout' ? groutColor(design) : palette[key];
    }
    for (const key of finish) {
        const range = byId<HTMLInputElement>(key);
        range.value = String(Math.round(100 * (design[key] ?? 0.5)));
        byId('materials').querySelector('output[for="' + key + '"]')!.textContent = range.value + '%';
    }
}

const clamp = (value: number) => Math.min(1, Math.max(0, value));
let enlarged = false;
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
    stage.classList.toggle('zoomed', value);
    zoom.title = value ? 'Zoom out' : 'Zoom in';
    zoom.setAttribute('aria-label', zoom.title);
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
        'Changing the text, layout, style or artwork clears painted tiles. ' + count + ' / ' + maxPaint;
}

function paintTile(x: number, y: number) {
    if (!pieces || (design.paint?.length ?? 0) >= maxPaint) return;
    const rect = sign.getBoundingClientRect();
    const column = Math.floor((x - rect.left) * sign.width / rect.width);
    const row = Math.floor((y - rect.top) * sign.height / rect.height);
    const id = pieces.ids[row * sign.width + column];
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
        if (!('kind' in active) && paint.checked && !byId('materials').hidden) {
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

// Keep only the latest edit while a render is in flight. A slow first frame
// must never replace the new name or re-enable exporting invalid input.
const compact = matchMedia('(max-width: 700px)');
let painting = false;
let pending: Artwork | undefined;
async function refresh() {
    if (painting) return;
    painting = true;
    try {
        while (pending) {
            const current = pending;
            pending = undefined;
            const image = await raster(
                current,
                Math.min(2880, Math.max(1600, Math.ceil(wall.clientWidth * 2.3))),
                true,
                compact.matches ? 'compact' : 'wide',
            );
            if (current !== active || pending) continue;
            if (!image && 'kind' in current && current.kind === 'bay' && current.view) {
                // An unavailable library scene must not overwrite an edited
                // Train or Lightbox draft. Fresh links keep their own text.
                const family = bayStyle(current.style).family;
                const draft = drafts.get(family);
                const scene = bayFamily(current) === 'scenes';
                const restore = scene && draft?.kind === 'bay' && changed.has(family);
                // Context loss can interrupt a session with two independent
                // edits. Preserve the scene if we restore a different draft.
                if (scene && !(restore && changed.has('scenes'))) {
                    sceneDrafts.delete(current.style);
                    drafts.delete('scenes');
                }
                load({ ...(restore ? draft : current), view: undefined });
                notice.textContent = restore ? '3D is unavailable here. Restored your ' + allFamilies[family] + ' draft.'
                    : '3D is unavailable here. Showing the front view instead.';
                continue;
            }
            if (!image) {
                message.textContent = 'Could not render this design. Reload to try again.';
                sign.hidden = true;
                break;
            }
            draw(sign, image);
            wall.classList.toggle('flat', isFlat(current));
            wall.classList.toggle('platform', 'kind' in current && current.kind === 'bay' && isWideScene(current));
            pieces = image.pieces;
            message.textContent = '';
            sign.hidden = false;
            sign.setAttribute('aria-label', describe(current));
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
    byId('second-wrap').hidden = layout.hidden = !enabled;
    byId('add-line').hidden = enabled;
    name.maxLength = enabled ? maxLength : 2 * maxLength;
    if (!enabled) second.value = '';
}

function edit(changes: Partial<Design> = {}) {
    const style = changes.style ?? design.style;
    const input = lettering(name.value, name.maxLength);
    const auto = layout.hidden && input.text.length > maxLength;
    const [text, last] = auto ? balanceLines(input.text, style) : [input.text, second.value];
    const { error } = input;
    const extra = last.trim() ? lettering(last) : undefined;
    let problem = name.value.trim() ? error : '';
    if (extra?.error) problem = 'Second line. ' + extra.error;
    const directions: Direction[] = [];
    labels.forEach(({ field, arrow }, index) => {
        const label = field.value.trim() ? lettering(field.value, field.maxLength) : undefined;
        field.setAttribute('aria-invalid', String(!!label?.error));
        if (label?.error) problem = 'Destination ' + (index + 1) + '. ' + label.error;
        else if (label) directions.push({ text: label.text, arrow: arrow.value as Direction['arrow'] });
    });
    design = {
        ...design, ...changes, text: problem ? '' : text, line2: extra?.text,
        layout: auto || layout.value !== 'subtitle' ? 'equal' : 'subtitle',
        directions, wear: slider.valueAsNumber / 100,
    };
    byId('length').textContent = auto ? 'Auto · 2 lines' : name.value.length + ' / ' + name.maxLength;
    byId('wear-value').textContent = slider.value + '%';
    name.setAttribute('aria-invalid', String(!!error && !!name.value.trim() || auto && !!extra?.error));
    second.setAttribute('aria-invalid', String(!auto && !!extra?.error));
    byId<HTMLButtonElement>('balance').disabled = !!error || !!extra?.error || (name.value + second.value).trim().length < 2;
    byId<HTMLButtonElement>('add-line').disabled = !!error && name.value.length > maxLength;
    byId('directions-tab').classList.toggle('used', !!directions.length);
    byId('art-tab').classList.toggle('used', !!design.motif);
    byId('materials-tab').classList.toggle('used', !!design.lighting || !!design.colors || !!design.grout || design.light !== undefined || design.gloss !== undefined || !!design.paint?.length);
    paintTip();
    updatePalette();
    if (changes.style || document.activeElement === name || !design.text) setZoom(false);
    queue(design, design.text ? undefined : problem || '');
}

function queue(next: Artwork, problem?: string) {
    active = next;
    pending = problem === undefined ? next : undefined;
    notice.textContent = '';
    byId('validation').textContent = problem ?? '';
    exportButton.disabled = zoom.disabled = copy.disabled = true;
    stage.setAttribute('aria-busy', String(!!pending));
    previewProgress(!!pending);
    if (!pending) {
        setZoom(false);
        sign.hidden = true;
        message.textContent = !problem ? 'Type a name to begin' : 'Check the text below';
        return;
    }
    message.textContent = '';
    void refresh();
}

// Keep text from other placements in the local draft and out of copied links.
// Flat links retain lighting and wear so switching to Scene restores the finish.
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
    const draft = { ...sign, lighting: environment(signLight) };
    if (draft.kind === 'station' || draft.kind === 'wayfinding') draft.flat = flatMode.checked ? true : undefined;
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
    const draft = { ...sign, lighting: environment(signLight) };
    const family = bayFamily(draft);
    drafts.set(family, draft);
    if (family === 'scenes') sceneDrafts.set(draft.style, draft);
    const next = visibleBay(draft);
    queue(next, validateBay(next));
}

// Seed a scene from the corresponding sign once. Editing either version
// afterwards must leave the other draft intact, including incomplete text.
function openScene(id: string) {
    const scene = scenes.find(item => item.id === id)!;
    const style = bayStyle(id);
    const draft = drafts.get(style.family);
    const source = draft?.kind === 'bay' && draft.style === id ? draft : bayExample(style);
    load(sceneDrafts.get(id) ?? { ...source, view: scene.view });
}

const populateBay = setupBayControls(editBay, openScene);
mode.onchange = signLight.onchange = () => {
    const family = currentFamily();
    const draft = drafts.get(family)!;
    changed.add(family);
    if (draft.kind === 'bay') editBay(draft);
    else editSign(draft);
};
tileLight.onchange = () => edit({ lighting: environment(tileLight) });
const agencyButtons = document.querySelectorAll<HTMLButtonElement>('[data-agency]');
const familyButtons = document.querySelectorAll<HTMLButtonElement>('[data-family]');
const headings = {
    station: 'Subway station', wayfinding: 'Wayfinding', lirr: 'Long Island Rail Road', north: 'Metro-North Railroad',
};

function show(family: DesignFamily) {
    const agency = agencyFor(family);
    lastFamily[agency] = family;
    document.documentElement.dataset.network = agency;
    for (const button of agencyButtons) button.setAttribute('aria-pressed', String(button.dataset.agency === agency));
    for (const button of familyButtons) {
        button.hidden = agencyFor(button.dataset.family as DesignFamily) !== agency;
        button.setAttribute('aria-pressed', String(button.dataset.family === family));
    }
    byId('mosaic-tabs').hidden = byId('mosaic-controls').hidden = family !== 'mosaic';
    mode.hidden = family !== 'station' && family !== 'wayfinding';
    byId('sign-environment').hidden = byId('sign-heading').hidden = family === 'mosaic';
    byId('sign-controls').hidden = family === 'mosaic' || isBay(family);
    byId('bay-controls').hidden = !isBay(family);
    if (family !== 'mosaic') byId('sign-heading').textContent = isBay(family)
        ? agencies[agency] + ' · ' + allFamilies[family] : headings[family];
    setZoom(false);
    pieces = undefined;
}

function selectFamily(family: DesignFamily) {
    if (family === currentFamily()) return;
    if (family === 'scenes' && 'kind' in active && active.kind === 'bay') {
        const id = active.style;
        if (scenes.some(scene => scene.id === id)) {
            openScene(id);
            return;
        }
    }
    if (family === 'mosaic') {
        // Keep the original fields, including incomplete or invalid input.
        show(family);
        edit();
    } else {
        const draft = drafts.get(family);
        if (draft?.kind === 'bay') {
            show(family);
            signLight.value = draft.lighting ?? 'station';
            populateBay.restore(draft);
        } else load(draft ?? examplesFor(family)[0].design);
    }
}

for (const button of familyButtons) button.onclick = () => selectFamily(button.dataset.family as DesignFamily);
for (const id of ['mosaic-controls', 'sign-controls', 'bay-controls']) {
    byId(id).addEventListener('input', () => changed.add(currentFamily()));
}
byId('vehicles').addEventListener('click', () => changed.add(currentFamily()));

function customName() {
    // A valid edit can arrive while the previous frame is still blank.
    // Use the validated draft even if the worker hasn't painted it yet.
    if (!('kind' in active)) return active.text ? [name.value, second.value].join(' ').trim() : '';
    if (active.kind === 'wayfinding') return '';
    if (active.kind === 'bay' ? validateBay(active) : validateSign(active)) return '';
    return active.name.replaceAll('\n', ' ');
}

function switchAgency(agency: Agency) {
    const from = currentFamily();
    if (agency === agencyFor(from)) return;
    const target = lastFamily[agency];
    // Seed a fresh agency with the user's wording. Never replace a draft,
    // even if its name is temporarily blank while the user is typing.
    if (target !== 'scenes' && changed.has(from) && !changed.has(target)) {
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
    if ('kind' in next) {
        signLight.value = next.lighting ?? 'station';
        if (next.kind === 'bay') {
            show(bayFamily(next));
            populateBay.start(next);
            return;
        }
        show(next.kind);
        flatMode.checked = isFlat(next);
        byId<HTMLInputElement>('scene-mode').checked = !flatMode.checked;
        populateSign(next);
        editSign(next);
        return;
    }
    show('mosaic');
    paint.checked = false;
    design = { ...next };
    tileLight.value = next.lighting ?? 'station';
    lines(!!next.line2);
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
    pieces = undefined;
    edit({ ...changes, paint: undefined });
}
for (const field of [name, second, layout, ...labels.flatMap(d => [d.field, d.arrow])]) {
    field.oninput = () => recut();
}
slider.oninput = () => edit();
compact.onchange = () => {
    pieces = undefined;
    if ('kind' in active) queue(active, active.kind === 'bay' ? validateBay(active) : validateSign(active));
    else edit();
};
for (const input of eras) input.onchange = () => recut({ style: input.value as Style, palette: 0, colors: undefined });
for (const input of swatches) input.onchange = () => edit({ palette: Number(input.value), colors: undefined });
for (const input of artwork) input.onchange = () => recut({ motif: input.value ? input.value as Motif : undefined });
for (const input of colors) {
    input.oninput = () => {
        const key = input.dataset.color!;
        edit(key === 'grout' ? { grout: input.value } : { colors: { ...design.colors, [key]: input.value } });
    };
}
for (const key of finish) {
    const range = byId<HTMLInputElement>(key);
    range.oninput = () => edit({ [key]: range.valueAsNumber / 100 });
}
byId('restore').onclick = () => {
    tileLight.value = 'station';
    edit({ colors: undefined, grout: undefined, gloss: undefined, light: undefined, lighting: undefined });
};
byId('remove-line').onclick = () => {
    lines(false);
    name.focus();
    recut();
};
function balance() {
    const parts = balanceLines([name.value, second.value].join(' '), design.style);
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
byId('reset').onclick = () => {
    history.replaceState(null, '', location.pathname + location.search);
    changed.delete(currentFamily());
    if (!('kind' in active)) load(initial);
    else if (active.kind === 'bay') {
        const next = bayExample(bayStyle(active.style));
        if (bayFamily(active) === 'scenes') next.view = scenes.find(s => s.id === next.style)!.view;
        load(next);
    } else load(examplesFor(active.kind)[0].design);
};

async function shareLink() {
    const current = active;
    const url = !('kind' in current) ? editableLink(current, location.href)
        : current.kind === 'bay' ? bayLink(current, location.href) : signLink(current, location.href);
    try {
        await navigator.clipboard.writeText(url);
        if (current === active) notice.textContent = 'Editable link copied.';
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
    const shared = readBay(location.hash) ?? readSign(location.hash) ?? readDesign(location.hash);
    load(shared ?? initial);
    if (shared) changed.add(currentFamily());
    if (location.hash && !shared) notice.textContent = 'This link could not be read. Showing the original design.';
}
window.addEventListener('hashchange', openLink);
setupPickers(() => design, example => {
    load(example);
    changed.add(currentFamily());
}, currentFamily);
setupExport(() => active);
openLink();

for (const sample of samples) {
    const style = sample.dataset.style as Style;
    void raster({ ...initial, text: 'NY', style }, 390, false).then((image) => {
        if (image) draw(sample, image);
    });
}
