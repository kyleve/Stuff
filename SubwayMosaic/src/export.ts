import type { Design } from './design.ts';
import type { View } from './layout.ts';
import { byId, draw, progressIndicator, raster, request } from './painting.ts';
import { devices, dimensions, validDimensions, validSize, type Size } from './size.ts';
import type { PaintRequest } from './paint.worker.ts';

async function createFile(job: PaintRequest) {
    const { design } = job;
    const slug = [design.text, design.line2].join(' ').toLowerCase()
        .replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'station';
    const name = slug + '-' + design.style;
    const image = await request(job);
    if (typeof image === 'string') {
        return new File([image], name + '.svg', { type: 'image/svg+xml;charset=utf-8' });
    }
    if (!image) throw new Error('Image rendering failed');
    const canvas = document.createElement('canvas');
    draw(canvas, image);
    const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/png'));
    if (!blob) throw new Error('PNG encoding failed');
    return new File([blob], name + '.png', { type: blob.type });
}

function downloadFile(file: File) {
    const link = document.createElement('a');
    link.download = file.name;
    link.href = URL.createObjectURL(file);
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 30000);
}

export function setupExport(getDesign: () => Design) {
    const sheet = byId<HTMLDialogElement>('export');
    const proof = byId<HTMLCanvasElement>('proof');
    const progress = progressIndicator(byId('proof-progress'), 'Updating preview…');
    const options = byId<HTMLFieldSetElement>('export-options');
    const png = byId<HTMLInputElement>('png');
    const wallpaper = byId<HTMLInputElement>('wallpaper');
    const surround = byId<HTMLInputElement>('include-wall');
    const custom = byId<HTMLInputElement>('long-edge');
    const exact = byId<HTMLInputElement>('exact-size');
    const width = byId<HTMLInputElement>('export-width');
    const height = byId<HTMLInputElement>('export-height');
    const resolution = byId<HTMLFieldSetElement>('resolution');
    const download = byId<HTMLButtonElement>('download');
    const share = byId<HTMLButtonElement>('share-image');
    const error = byId('download-error');
    const sample = new File([], 'station.png', { type: 'image/png' });
    const supportsFiles = typeof navigator.share === 'function' && navigator.canShare?.({ files: [sample] });
    let design: Design;
    let view: View | undefined;
    let prepared: File | undefined;
    let version = 0;
    let includeWall = surround.checked;

    function sizeChoice() {
        return resolution.querySelector<HTMLInputElement>('input:checked')!.value;
    }

    function longEdge() {
        return sizeChoice() === 'custom' ? custom.valueAsNumber : Number(sizeChoice());
    }

    function exactSize(): Size | undefined {
        if (png.checked && sizeChoice() === 'custom' && exact.checked) {
            return { width: width.valueAsNumber, height: height.valueAsNumber };
        }
    }

    function sizeError(size?: Size) {
        if (!png.checked) return '';
        if (size && validDimensions(size)) return '';
        if (!size && (!view || validSize(view, longEdge()))) return '';
        const fields = size ? [width, height] : [custom];
        if (fields.some(input => !input.value || !input.validity.valid)) {
            return 'Enter whole numbers from 128 to 8,192.';
        }
        if (size && (size.width > size.height * 12 || size.height > size.width * 4)) {
            return 'Choose an aspect ratio from 1:4 to 12:1.';
        }
        return 'Choose a smaller size to stay within 16,777,216 pixels.';
    }

    function updateControls() {
        const requested = exactSize();
        const issue = sizeError(requested);
        resolution.hidden = !png.checked;
        byId('vector-detail').hidden = png.checked;
        byId('custom-size').hidden = sizeChoice() !== 'custom';
        byId('size-title').textContent = requested ? 'PNG size' : 'Long edge';
        byId('edge-row').hidden = !!requested;
        byId('dimension-row').hidden = !requested;
        byId('size-error').textContent = issue;
        custom.setAttribute('aria-invalid', String(!!issue && !requested));
        for (const input of [width, height]) input.setAttribute('aria-invalid', String(!!issue && !!requested));
        const size = png.checked && view && !issue ? requested ?? dimensions(view, longEdge()) : null;
        byId('file-detail').textContent = size
            ? size.width.toLocaleString('en-US') + ' × ' + size.height.toLocaleString('en-US') + ' px' : '';
        download.disabled = share.disabled = !view || !!issue;
        download.textContent = png.checked ? 'Download PNG' : 'Download SVG';
        share.hidden = !png.checked || !supportsFiles;
        share.textContent = prepared ? 'Share now' : 'Share PNG';
        byId('share-status').textContent = prepared ? 'PNG ready. Tap Share now to choose an app.' : '';
    }

    function frame() {
        return { wallpaper: wallpaper.checked ? devices.phone : undefined, exact: exactSize() };
    }

    async function updateProof() {
        const current = ++version;
        const requested = exactSize();
        view = undefined;
        surround.checked = wallpaper.checked || includeWall;
        surround.disabled = wallpaper.checked;
        byId('wall-detail').textContent = wallpaper.checked
            ? requested ? 'The wall extends to fit your screen size.' : '9:19.5 portrait with room for the clock.'
            : surround.checked ? 'Uncheck for a transparent background.' : 'The background will be transparent.';
        updateControls();
        if (requested && !validDimensions(requested)) {
            progress(false);
            proof.hidden = true;
            return;
        }
        progress(true);
        try {
            const image = await raster(design, 1024, surround.checked, undefined, frame());
            if (current !== version || !sheet.open) return;
            if (!image) throw new Error('Preview unavailable');
            draw(proof, image);
            proof.hidden = false;
            view = image.view;
        } catch {
            if (current !== version || !sheet.open) return;
            proof.hidden = true;
            error.textContent = 'Could not preview this frame. Reopen Export to retry.';
        } finally {
            if (current === version && sheet.open) {
                progress(false);
                updateControls();
            }
        }
    }

    options.oninput = (event) => {
        prepared = undefined;
        error.textContent = '';
        const target = event.target;
        if (target === surround) includeWall = surround.checked;
        if (target === exact && exact.checked && !width.value && !height.value) {
            const suggestion = view && dimensions(view, longEdge());
            const size = suggestion && validDimensions(suggestion) ? suggestion
                : wallpaper.checked ? { width: 1170, height: 2532 } : { width: 1920, height: 1080 };
            width.value = String(size.width);
            height.value = String(size.height);
        }
        // Switching formats or presets can leave an exact crop. Redraw the
        // original framing before enabling download, even for a vector file.
        const frameChanged = target === surround || (target instanceof HTMLInputElement && target.name === 'frame');
        if (frameChanged || target === exact || exact.checked) void updateProof();
        else updateControls();
    };

    async function save(button: HTMLButtonElement) {
        const current = version;
        error.textContent = '';
        download.disabled = share.disabled = options.disabled = true;
        button.setAttribute('aria-busy', 'true');
        button.textContent = prepared && button === share ? 'Sharing…' : 'Preparing file…';
        try {
            const size = exactSize();
            const edge = size ? Math.max(size.width, size.height) : longEdge();
            const file = prepared ?? await createFile({
                design, frame: frame(), width: png.checked ? edge : 1024,
                wall: surround.checked, format: png.checked ? 'raster' : 'svg',
            });
            if (current !== version || !sheet.open) return;
            if (button === share) {
                if (!navigator.canShare({ files: [file] })) {
                    error.textContent = 'This file cannot be shared here. Download the PNG instead.';
                    return;
                }
                // A large PNG may outlive the browser's user activation.
                // Keep it ready for a fresh tap without encoding it again.
                if (!prepared && !navigator.userActivation?.isActive) {
                    prepared = file;
                    return;
                }
                await navigator.share({ files: [file] });
            } else downloadFile(file);
            if (current === version && sheet.open) sheet.close();
        } catch (reason) {
            if (current !== version || !sheet.open || (reason instanceof DOMException && reason.name === 'AbortError')) return;
            error.textContent = button === share
                ? 'Could not share this image. Download the PNG instead.'
                : 'Could not create the file. Try a smaller size or another format.';
        } finally {
            if (current === version && sheet.open) {
                options.disabled = false;
                button.removeAttribute('aria-busy');
                updateControls();
            }
        }
    }

    download.onclick = () => void save(download);
    share.onclick = () => void save(share);
    sheet.onclose = () => {
        if (sheet.open) return;
        version++;
        progress(false);
        prepared = undefined;
    };
    byId('export-button').onclick = () => {
        design = getDesign();
        error.textContent = '';
        prepared = undefined;
        proof.hidden = true;
        options.disabled = false;
        for (const button of [download, share]) button.removeAttribute('aria-busy');
        sheet.showModal();
        void updateProof();
    };
}
