import type { BrowserContext, Page } from '@playwright/test';
import type { WorkerRequest } from '../../src/rendering/paint.worker.ts';

type Target = Page | BrowserContext;

// The editor reads the canvas settings once, after parsing the page. Install
// them before its module runs, including when a test follows a shared link.
export async function limitPreview(target: Target, width: number, draft = false) {
    await target.addInitScript(({ width, draft }) => {
        document.addEventListener('readystatechange', () => {
            const sign = document.getElementById('sign');
            if (!sign) return;
            sign.dataset.previewLimit = String(width);
            if (draft) sign.dataset.draft = '';
        }, { once: true });
    }, { width, draft });
}

// Keep real layout, the paint worker and tile picking. Skip surface effects
// unless the test samples them. The export sheet controls its proof separately.
export async function interactionPreview(target: Target, { finish = false, width = 522 } = {}) {
    await limitPreview(target, width, !finish);
}

// A reply that cannot be decoded fires messageerror instead of message.
// Target the editor so a late style sample cannot consume the failure.
export function losePreviewReply(page: Page, column: number) {
    return page.evaluate(column => {
        const send = Object.getOwnPropertyDescriptor(Worker.prototype, 'postMessage')!.value as typeof Worker.prototype.postMessage;
        Worker.prototype.postMessage = function (job: WorkerRequest, options) {
            if (job.pickTiles && (job.format === 'raster' ? job.column.index : 0) === column) {
                Worker.prototype.postMessage = send;
                queueMicrotask(() => this.dispatchEvent(new MessageEvent('messageerror')));
                return;
            }
            send.call(this, job, Array.isArray(options) ? { transfer: options } : options);
        };
    }, column);
}

// A brush tap can straddle a joint. Look for the pink brush color
// around its position, expressed as a fraction of the canvas.
export function hasPinkTile(page: Page, x: number, y = .5) {
    return page.locator('#sign').evaluate((canvas: HTMLCanvasElement, { x, y }) => {
        const { data } = canvas.getContext('2d')!.getImageData(canvas.width * x - 5, canvas.height * y - 5, 11, 11);
        return data.some((r, i) => i % 4 === 0 && r > 170 && data[i + 1] < 75 && data[i + 2] > 50);
    }, { x, y });
}

// Layout and accessibility checks need the export controls and crop.
// A full lighting pass can block the browser while it scans the dialog.
export async function draftExportProof(page: Page) {
    await page.locator('#proof').evaluate(canvas => canvas.setAttribute('data-draft', ''));
}

export async function disableWebGL(page: Target) {
    await page.addInitScript(() => {
        const canvas = HTMLCanvasElement.prototype;
        const original = Object.getOwnPropertyDescriptor(canvas, 'getContext')!.value as typeof canvas.getContext;
        canvas.getContext = new Proxy(original, {
            apply(target, receiver, args: unknown[]) {
                if (args[0] === 'webgl2') return null;
                return Reflect.apply(target, receiver, args) as RenderingContext | null;
            },
        });
    });
}

// A paint often completes just after an assertion polls. Check the same
// readiness signal on each frame without a round trip to the test runner.
export async function waitForPreview(page: Page, timeout = 5_000) {
    await page.waitForFunction(
        () => document.querySelector('#preview')?.getAttribute('aria-busy') === 'false',
        undefined, { timeout },
    );
}
