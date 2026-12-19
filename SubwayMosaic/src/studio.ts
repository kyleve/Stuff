import { initial, lettering, maxLength, styles, type Design, type Style } from './design.ts';
import type { Preview } from './layout.ts';
import type { Painting, PaintRequest, PaintResult } from './paint.worker.ts';

function byId<T extends HTMLElement = HTMLElement>(id: string) {
    const node = document.getElementById(id);
    if (!node) throw new Error('Missing ' + id);
    return node as T;
}

const name = byId<HTMLInputElement>('name');
const slider = byId<HTMLInputElement>('wear');
const sign = byId<HTMLCanvasElement>('sign');
const wall = byId('wall');
const stage = byId('preview');
const message = byId('message');
const zoom = byId<HTMLButtonElement>('zoom');
const exportButton = byId<HTMLButtonElement>('export-button');
const sheet = byId<HTMLDialogElement>('export');
const proof = byId<HTMLCanvasElement>('proof');
const surround = byId<HTMLInputElement>('include-wall');
const download = byId<HTMLButtonElement>('download');
const guide = byId<HTMLDialogElement>('guide');
const swatches = document.querySelectorAll<HTMLInputElement>('input[name="palette"]');
const eras = document.querySelectorAll<HTMLInputElement>('input[name="style"]');
const png = document.querySelector<HTMLInputElement>('input[value="png"]')!;
const samples = document.querySelectorAll<HTMLCanvasElement>('[data-style]');
let design = { ...initial };

// Keep one delay across consecutive edits so the indicator stays up until
// the newest result arrives, even while the user drags the weathering slider.
function progressIndicator(status: HTMLElement, label: string) {
    let timer: number | undefined;
    return (busy: boolean) => {
        if (!busy) {
            window.clearTimeout(timer);
            timer = undefined;
            status.textContent = '';
        } else if (timer === undefined && !status.textContent) {
            timer = window.setTimeout(() => {
                status.textContent = label;
            }, 150);
        }
    };
}
const previewProgress = progressIndicator(byId('progress'), 'Updating mosaic…');
const proofProgress = progressIndicator(byId('proof-progress'), 'Updating preview…');

// A worker keeps typing and scrolling responsive while shading millions of
// pixels. It returns exactly one result per request, in posting order.
const artist = new Worker(new URL('./paint.worker.ts', import.meta.url), { type: 'module' });
const replies: ((result: PaintResult) => void)[] = [];
let unavailable = false;
artist.onmessage = ({ data }: MessageEvent<PaintResult>) => replies.shift()?.(data);
artist.onerror = () => {
    unavailable = true;
    for (const reply of replies.splice(0)) reply(null);
};

function request(job: PaintRequest) {
    return new Promise<PaintResult>((resolve) => {
        if (unavailable) return resolve(null);
        replies.push(resolve);
        artist.postMessage(job);
    });
}

async function raster(design: Design, width: number, wall: boolean, preview?: Preview) {
    const image = await request({ design, width, wall, preview, format: 'raster' });
    return image && typeof image !== 'string' ? image : null;
}

function draw(canvas: HTMLCanvasElement, image: Painting) {
    canvas.width = image.width;
    canvas.height = image.height;
    canvas.getContext('2d')!.putImageData(new ImageData(image.pixels, image.width, image.height), 0, 0);
}

function updatePalette() {
    const palettes = styles[design.style].palettes;
    swatches.forEach((input, i) => {
        const p = palettes[i];
        input.checked = i === design.palette;
        input.setAttribute('aria-label', p.name);
        const label = input.labels![0];
        label.title = p.name;
        label.style.setProperty('--base', p.field);
        label.style.setProperty('--stripe', design.style === 'ind' ? p.outer : p.trim);
        label.style.setProperty('--end', design.style === 'ind' ? p.letter : p.accent);
    });
    byId('palette-name').textContent = palettes[design.palette].name;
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
async function refresh() {
    if (painting) return;
    painting = true;
    try {
        while (design.text) {
            const current = design;
            const image = await raster(
                current,
                Math.min(2880, Math.max(1600, Math.ceil(wall.clientWidth * 2.3))),
                true,
                compact.matches ? 'compact' : 'wide',
            );
            if (current !== design) continue;
            if (!image) {
                message.textContent = 'Could not render the mosaic. Reload to try again.';
                sign.hidden = true;
                break;
            }
            draw(sign, image);
            message.textContent = '';
            sign.hidden = false;
            sign.setAttribute('aria-label', current.text + ' in the ' + styles[current.style].title + ' style');
            exportButton.disabled = zoom.disabled = false;
            break;
        }
    } finally {
        painting = false;
        previewProgress(false);
        stage.setAttribute('aria-busy', 'false');
    }
}

function edit(changes: Partial<Design> = {}) {
    const { text, error } = lettering(name.value);
    design = { ...design, ...changes, text, wear: slider.valueAsNumber / 100 };
    byId('length').textContent = name.value.length + ' / ' + maxLength;
    byId('wear-value').textContent = slider.value + '%';
    byId('validation').textContent = error && name.value.trim() ? error : '';
    name.setAttribute('aria-invalid', String(!!byId('validation').textContent));
    updatePalette();
    if (changes.style || document.activeElement === name || !text) setZoom(false);
    exportButton.disabled = zoom.disabled = true;
    stage.setAttribute('aria-busy', String(!!text));
    previewProgress(!!text);
    if (!text) {
        sign.hidden = true;
        message.textContent = name.value.trim() ? 'Check the station name' : 'Type a name to begin';
        return;
    }
    message.textContent = '';
    void refresh();
}

name.oninput = () => edit();
compact.onchange = () => edit();
slider.oninput = () => edit();
eras.forEach((input) => {
    input.onchange = () => edit({ style: input.value as Style, palette: 0 });
});
swatches.forEach((input) => {
    input.onchange = () => edit({ palette: Number(input.value) });
});

const stations = [
    'ASTOR PLACE',
    '23RD ST.',
    'BROOKLYN',
    'UNION SQ',
    'CANAL ST',
    'ATLANTIC AV',
    'BOWERY',
    'GRAND ST',
    'BROADWAY',
    '14TH ST.',
    'CITY HALL',
];
byId('shuffle').onclick = () => {
    const options = stations.filter((s) => s !== design.text);
    name.value = options[Math.floor(Math.random() * options.length)];
    setZoom(false);
    edit();
};
byId('reset').onclick = () => {
    name.value = initial.text;
    slider.value = String(100 * initial.wear);
    eras.forEach((input) => {
        input.checked = input.value === initial.style;
    });
    edit(initial);
};

byId('guide-button').onclick = () => guide.showModal();
for (const dialog of [guide, sheet]) {
    dialog.addEventListener('click', (event) => {
        if (event.target !== dialog) return;
        const box = dialog.getBoundingClientRect();
        if (
            event.clientX < box.left ||
            event.clientX > box.right ||
            event.clientY < box.top ||
            event.clientY > box.bottom
        )
            dialog.close();
    });
}

const exportWidth = 4096;
let proofNumber = 0;
async function updateProof() {
    const version = ++proofNumber;
    proofProgress(true);
    const image = await raster(design, 1024, surround.checked);
    if (version !== proofNumber || !sheet.open) return;
    proofProgress(false);
    if (image) draw(proof, image);
    proof.hidden = !image;
}
function formatLabel() {
    byId('file-detail').textContent = png.checked
        ? '4,096 px on the long edge with glaze, grout and lighting.'
        : 'Editable vector tiles with simplified shading.';
    download.textContent = png.checked ? 'Download PNG' : 'Download SVG';
}
exportButton.onclick = () => {
    byId('download-error').textContent = '';
    proof.hidden = true;
    sheet.showModal();
    formatLabel();
    void updateProof();
};
surround.onchange = () => {
    void updateProof();
};
byId('format').onchange = formatLabel;

let exportSession = 0;
function lockExport(locked: boolean) {
    download.disabled = surround.disabled = byId<HTMLFieldSetElement>('format').disabled = locked;
    if (locked) download.textContent = 'Preparing file…';
    else formatLabel();
}
sheet.onclose = () => {
    exportSession++;
    proofProgress(false);
    lockExport(false);
};

async function save() {
    const session = exportSession;
    const current = design;
    const type = png.checked ? 'png' : 'svg';
    const withWall = surround.checked;
    lockExport(true);
    byId('download-error').textContent = '';
    try {
        let blob: Blob | null = null;
        if (type === 'png') {
            const image = await raster(current, exportWidth, withWall);
            if (image) {
                const canvas = document.createElement('canvas');
                draw(canvas, image);
                blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/png'));
            }
        } else {
            const xml = await request({ design: current, width: exportWidth, wall: withWall, format: 'svg' });
            if (typeof xml === 'string') blob = new Blob([xml], { type: 'image/svg+xml;charset=utf-8' });
        }
        // A dismissed dialog can reopen for a different design before a PNG
        // finishes encoding. The earlier request no longer owns the dialog.
        if (!sheet.open || session !== exportSession) return;
        if (!blob) throw new Error('No export was produced');
        const link = document.createElement('a');
        link.download =
            (current.text
                .toLowerCase()
                .replace(/[^a-z0-9]+/g, '-')
                .replace(/^-|-$/g, '') || 'station') +
            '-' +
            current.style +
            '.' +
            type;
        link.href = URL.createObjectURL(blob);
        link.click();
        setTimeout(() => URL.revokeObjectURL(link.href), 30000);
        sheet.close();
    } catch {
        if (!sheet.open || session !== exportSession) return;
        byId('download-error').textContent = 'Could not create the file. Try again or choose another format.';
        lockExport(false);
    }
}
download.onclick = () => {
    void save();
};

edit();
for (const sample of samples) {
    const style = sample.dataset.style as Style;
    void raster({ ...initial, text: 'NY', style }, 390, false).then((image) => {
        if (image) draw(sample, image);
    });
}
