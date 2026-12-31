import { intersectionFaces } from '../streets/corner.ts';
import { familyFor } from '../signs/agencies.ts';
import { isFlat, type Artwork } from '../signs/signs.ts';
import { modelSurface } from '../rendering/context.ts';
import type { ExportFrame } from '../mosaic/layout.ts';
import { byId, progressIndicator, raster, request, type StudioRequest } from '../rendering/painting.ts';
import { devices, dimensions, validDimensions, validSize, type Size } from '../rendering/size.ts';

const proofEdge = 1024;

async function encodePng(canvas: HTMLCanvasElement, name: string) {
    const blob = await new Promise<Blob | null>(resolve => canvas.toBlob(resolve, 'image/png'));
    if (!blob) throw new Error('PNG encoding failed');
    return new File([blob], name + '.png', { type: blob.type });
}

async function createFile(job: StudioRequest, proof: HTMLCanvasElement | undefined, obsolete: () => boolean) {
    const { design } = job;
    const pair = 'kind' in design && design.kind === 'street' && 'second' in design;
    const title = !('kind' in design) ? design.tablet === 'panel' ? '72 St panel' : [design.text, design.line2].join(' ')
        : pair ? design.first.name + ' and ' + design.second.name
        : design.kind === 'wayfinding' ? design.rows[0].text : design.name;
    const slug = title.toLowerCase()
        .replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'station';
    const style = 'kind' in design && design.kind === 'street' ? design.city + '-' + (pair ? 'intersection' : design.era)
        : 'kind' in design && design.kind !== 'bay' ? design.kind : design.style;
    const name = slug + '-' + style + (isFlat(design) ? '-flat' : '');
    if (job.format === 'raster' && job.width === proofEdge && proof) {
        return encodePng(proof, name);
    }
    const canvas = document.createElement('canvas');
    try {
        const image = await request(canvas, job, obsolete);
        if (obsolete()) return;
        if (typeof image === 'string') {
            return new File([image], name + '.svg', { type: 'image/svg+xml;charset=utf-8' });
        }
        if (!image) throw new Error('Image rendering failed');
        return await encodePng(canvas, name);
    } finally {
        canvas.width = 0;
    }
}

function downloadFile(file: File) {
    const link = document.createElement('a');
    link.download = file.name;
    link.href = URL.createObjectURL(file);
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 30000);
}

export function setupExport(getDesign: () => Artwork) {
    const sheet = byId<HTMLDialogElement>('export');
    const proof = byId<HTMLCanvasElement>('proof');
    const expand = byId<HTMLButtonElement>('expand-proof');
    const large = byId<HTMLDialogElement>('large-preview');
    const progress = progressIndicator(byId('proof-progress'), 'Updating preview…');
    const options = byId<HTMLFieldSetElement>('export-options');
    const png = byId<HTMLInputElement>('png');
    const wallpaper = byId<HTMLInputElement>('wallpaper');
    const screens = byId('devices');
    const choices = screens.querySelectorAll<HTMLInputElement>('input[name=device]');
    const margin = byId<HTMLInputElement>('wall-margin');
    const surround = byId<HTMLInputElement>('include-wall');
    const custom = byId<HTMLInputElement>('long-edge');
    const exact = byId<HTMLInputElement>('exact-size');
    const width = byId<HTMLInputElement>('export-width');
    const height = byId<HTMLInputElement>('export-height');
    const streetTarget = byId<HTMLSelectElement>('street-target');
    const resolution = byId<HTMLFieldSetElement>('resolution');
    const download = byId<HTMLButtonElement>('download');
    const share = byId<HTMLButtonElement>('share-image');
    const error = byId('download-error');
    const sample = new File([], 'station.png', { type: 'image/png' });
    const supportsFiles = typeof navigator.share === 'function' && navigator.canShare?.({ files: [sample] });
    const vectorDetail = byId('vector-detail');
    const printDetail = byId('flat-detail');
    let design: Artwork;
    let aspect: Size | undefined;
    let reusableProof: HTMLCanvasElement | undefined;
    let prepared: File | undefined;
    let version = 0;
    let includeWall = surround.checked;
    let device: keyof typeof devices = 'phone';
    let rotated = false;
    let rendering = false;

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
        if (!size && (!aspect || validSize(aspect, longEdge()))) return '';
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
        const size = png.checked && aspect && !issue ? requested ?? dimensions(aspect, longEdge()) : null;
        byId('file-detail').textContent = size
            ? size.width.toLocaleString('en-US') + ' × ' + size.height.toLocaleString('en-US') + ' px' : '';
        expand.disabled = !aspect;
        download.disabled = share.disabled = !aspect || !!issue;
        download.textContent = png.checked ? 'Download PNG' : 'Download SVG';
        share.hidden = !png.checked || !supportsFiles;
        share.textContent = prepared ? 'Share now' : 'Share PNG';
        byId('share-status').textContent = prepared ? 'PNG ready. Tap Share now to choose an app.' : '';
    }

    function frame(): ExportFrame {
        if (isFlat(design)) return { exact: exactSize() };
        const screen = devices[device];
        const ratio = rotated ? { width: screen.height, height: screen.width } : screen;
        return {
            wallpaper: wallpaper.checked ? ratio : undefined,
            exact: exactSize(),
            margin: margin.valueAsNumber,
        };
    }

    async function updateProof() {
        const current = ++version;
        const obsolete = () => current !== version || !sheet.open;
        const crop = frame();
        const requested = crop.exact;
        aspect = undefined;
        reusableProof = undefined;
        prepared = undefined;
        error.textContent = '';
        screens.hidden = !crop.wallpaper;
        if (crop.wallpaper) {
            for (const choice of choices) choice.checked = !requested && choice.value === device;
            byId('aspect').textContent = requested ? 'Custom size' : crop.wallpaper.width + ':' + crop.wallpaper.height;
        }
        const flat = isFlat(design);
        printDetail.hidden = !flat || !png.checked;
        printDetail.textContent = requested
            ? 'The sign keeps its proportions. Extra space is transparent.'
            : 'Cropped to the sign edges, with solid colors and no surface effects.';
        const vectorStreet = 'kind' in design && design.kind === 'street' && !png.checked;
        byId('background-label').textContent = vectorStreet ? 'Leave space around the plates'
            : 'kind' in design ? 'Include background and supports' : 'Include surrounding wall';
        surround.checked = !flat && (!!crop.wallpaper || includeWall);
        surround.disabled = !!crop.wallpaper;
        byId('wall-option').hidden = flat || !!crop.wallpaper;
        byId('wall-detail').textContent = vectorStreet ? 'SVG backgrounds are transparent.'
            : surround.checked ? 'Uncheck for a transparent background.' : 'The background will be transparent.';
        byId('margin-option').hidden = !surround.checked;
        const rows = margin.value + (margin.valueAsNumber === 1 ? ' row' : ' rows');
        byId('margin-value').textContent = rows;
        margin.setAttribute('aria-valuetext', rows);
        updateControls();
        if (requested && !validDimensions(requested)) {
            progress(false);
            proof.hidden = true;
            return;
        }
        progress(true);
        // Dragging the slider can queue many slow renders. Finish the one
        // in flight and then render only the newest frame.
        if (rendering) return;
        rendering = true;
        try {
            const vectorProof = !png.checked || proof.hasAttribute('data-draft');
            const image = await raster(proof, {
                design, width: proofEdge, wall: surround.checked, frame: crop, vectorProof,
            }, obsolete);
            if (obsolete()) return;
            if (!image) throw new Error('Preview unavailable');
            proof.hidden = false;
            aspect = image.aspect;
            // A draft has the right dimensions but lacks the surface effects for a PNG.
            if (!vectorProof) reusableProof = proof;
        } catch {
            if (obsolete()) return;
            proof.hidden = true;
            error.textContent = 'Could not preview this frame. Reopen Export to retry.';
        } finally {
            rendering = false;
            if (!obsolete()) {
                progress(false);
                updateControls();
            } else if (sheet.open) void updateProof();
        }
    }

    byId('rotate').onclick = () => {
        if (exactSize()) [width.value, height.value] = [height.value, width.value];
        else {
            rotated = !rotated;
            if (!exact.checked) width.value = height.value = '';
        }
        void updateProof();
    };

    expand.onclick = () => {
        const canvas = large.querySelector('canvas')!;
        canvas.width = proof.width;
        canvas.height = proof.height;
        canvas.getContext('2d')!.drawImage(proof, 0, 0);
        large.classList.toggle('transparent', !surround.checked);
        large.showModal();
    };
    large.querySelector('button')!.onclick = () => large.close();

    options.oninput = (event) => {
        prepared = undefined;
        error.textContent = '';
        const target = event.target;
        if (target === streetTarget) {
            const source = getDesign();
            if ('kind' in source && source.kind === 'street' && 'second' in source) {
                design = streetTarget.value === 'both' ? source : intersectionFaces(source)[streetTarget.value === 'first' ? 0 : 1];
                void updateProof();
            }
            return;
        }
        if (!(target instanceof HTMLInputElement)) return;
        if (target.name === 'device') {
            device = target.value as keyof typeof devices;
            rotated = false;
            exact.checked = false;
            width.value = height.value = '';
        }
        if (target === surround) includeWall = surround.checked;
        if (target === exact && exact.checked && !width.value && !height.value) {
            // A new screen may still be rendering. Its ratio is known before
            // the proof arrives, even if the current long edge is too short.
            const screen = frame().wallpaper;
            const shape = screen ?? aspect;
            const suggestion = shape && dimensions(shape, longEdge());
            const size = suggestion && validDimensions(suggestion) ? suggestion
                : screen ? dimensions(screen, 4096) : { width: 1920, height: 1080 };
            width.value = String(size.width);
            height.value = String(size.height);
        }
        // Switching formats or presets can leave an exact crop. Redraw the
        // original framing before enabling download, even for a vector file.
        const frameChanged = target === surround || target === margin || target.name === 'frame' || target.name === 'device';
        if (frameChanged || target.name === 'format' || target === exact || exact.checked) void updateProof();
        else updateControls();
    };

    async function save(button: HTMLButtonElement) {
        const current = version;
        const obsolete = () => current !== version || !sheet.open;
        error.textContent = '';
        expand.disabled = download.disabled = share.disabled = options.disabled = true;
        button.setAttribute('aria-busy', 'true');
        button.textContent = prepared && button === share ? 'Sharing…' : 'Preparing file…';
        try {
            const size = exactSize();
            const edge = size ? Math.max(size.width, size.height) : longEdge();
            const file = prepared ?? await createFile({
                design, frame: frame(), width: png.checked ? edge : proofEdge,
                wall: surround.checked, format: png.checked ? 'raster' : 'svg',
            }, reusableProof, obsolete);
            if (!file || obsolete()) return;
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
            if (!obsolete()) sheet.close();
        } catch (reason) {
            if (obsolete() || (reason instanceof DOMException && reason.name === 'AbortError')) return;
            error.textContent = button === share
                ? 'Could not share this image. Download the PNG instead.'
                : 'Could not create the file. Try a smaller size or another format.';
        } finally {
            if (!obsolete()) {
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
        const sign = 'kind' in design;
        const pair = 'kind' in design && design.kind === 'street' && 'second' in design ? design : undefined;
        byId('street-export').hidden = !pair;
        if (pair) {
            streetTarget.value = 'both';
            streetTarget.options[1].text = 'First · ' + pair.first.name;
            streetTarget.options[2].text = 'Cross · ' + pair.second.name;
        }
        byId('frame-options').hidden = isFlat(design);
        byId('export-title').textContent = isFlat(design) ? 'Export flat sign' : sign ? 'Export sign' : 'Export mosaic';
        byId('art-frame').textContent = sign ? 'Sign' : 'Mosaic';
        byId('margin-label').textContent = sign ? 'Background margin' : 'Wall margin';
        const svgOnly = !!design.view && !modelSurface();
        if (svgOnly) byId<HTMLInputElement>('svg').checked = true;
        else if (png.disabled) png.checked = true;
        png.disabled = svgOnly;
        if (['stripe', 'lightbox', 'bartWay'].includes(familyFor(design))) {
            vectorDetail.textContent = 'SVG saves the front view with outlined lettering. Lines with unsupported characters use local fonts. '
                + (svgOnly ? 'A 3D PNG requires WebGL 2.' : 'Choose PNG to keep the 3D scene.');
        } else if (svgOnly) {
            vectorDetail.textContent = 'SVG saves the editable artwork. A 3D PNG requires WebGL 2.';
        } else if ('kind' in design && design.kind === 'street') {
            vectorDetail.textContent = design.flat ? 'Vector plates on a transparent background.'
                : 'Vector plates on a transparent background. Choose PNG to keep lighting, wear and the street scene.';
        } else if (isFlat(design)) {
            vectorDetail.textContent = 'Scalable artwork cropped to the sign edges. Text uses local fonts. Choose PNG to preserve the exact lettering.';
        } else {
            vectorDetail.textContent = sign ? 'SVG shows the editable front view. Choose PNG to keep the 3D scene.'
                : 'Both looks share the same editable vector tiles. Choose PNG to keep the selected lighting.';
        }
        error.textContent = '';
        prepared = undefined;
        proof.hidden = true;
        options.disabled = false;
        for (const button of [download, share]) button.removeAttribute('aria-busy');
        sheet.showModal();
        void updateProof();
    };
}
