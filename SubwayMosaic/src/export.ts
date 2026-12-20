import type { Design } from './design.ts';
import type { View } from './layout.ts';
import { byId, draw, progressIndicator, raster, request } from './painting.ts';
import { dimensions, validSize } from './size.ts';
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

    function updateControls() {
        const edge = longEdge();
        const invalid = png.checked && !!view && !validSize(view, edge);
        resolution.hidden = !png.checked;
        byId('vector-detail').hidden = png.checked;
        byId('custom-size').hidden = sizeChoice() !== 'custom';
        byId('size-error').textContent = !invalid ? ''
            : !Number.isInteger(edge) || edge < Number(custom.min) || edge > Number(custom.max)
                ? 'Enter a whole number from 128 to 8,192.'
                : 'Choose a smaller size for this frame. The image would exceed 16.8 megapixels.';
        custom.setAttribute('aria-invalid', String(invalid));
        const size = png.checked && view && !invalid ? dimensions(view, edge) : null;
        byId('file-detail').textContent = size
            ? size.width.toLocaleString('en-US') + ' × ' + size.height.toLocaleString('en-US') + ' px' : '';
        download.disabled = share.disabled = !view || invalid;
        download.textContent = png.checked ? 'Download PNG' : 'Download SVG';
        share.hidden = !png.checked || !supportsFiles;
        share.textContent = prepared ? 'Share now' : 'Share PNG';
        byId('share-status').textContent = prepared ? 'PNG ready. Tap Share now to choose an app.' : '';
    }

    async function updateProof() {
        const current = ++version;
        view = undefined;
        surround.checked = wallpaper.checked || includeWall;
        surround.disabled = wallpaper.checked;
        byId('wall-detail').textContent = wallpaper.checked ? '9:19.5 portrait with room for the clock.'
            : surround.checked ? 'Uncheck for a transparent background.' : 'The background will be transparent.';
        updateControls();
        progress(true);
        try {
            const image = await raster(design, 1024, surround.checked, undefined, wallpaper.checked);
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
        if (event.target === surround) includeWall = surround.checked;
        if (event.target === surround || (event.target instanceof HTMLInputElement && event.target.name === 'frame')) {
            void updateProof();
        } else updateControls();
    };

    async function save(button: HTMLButtonElement) {
        const current = version;
        error.textContent = '';
        download.disabled = share.disabled = options.disabled = true;
        button.setAttribute('aria-busy', 'true');
        button.textContent = prepared && button === share ? 'Sharing…' : 'Preparing file…';
        try {
            const file = prepared ?? await createFile({
                design, width: png.checked ? longEdge() : 1024, wall: surround.checked,
                wallpaper: wallpaper.checked, format: png.checked ? 'raster' : 'svg',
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
