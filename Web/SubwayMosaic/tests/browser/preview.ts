import type { BrowserContext, Page } from '@playwright/test';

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

// A brush tap can straddle a joint. Look for the pink brush color
// beside the tap as well, on the horizontal midline at either zoom.
export function hasPinkTile(page: Page, x: number) {
    return page.locator('#sign').evaluate((canvas: HTMLCanvasElement, u) => {
        const { data } = canvas.getContext('2d')!.getImageData(canvas.width * u - 5, canvas.height / 2 - 5, 11, 11);
        return data.some((r, i) => i % 4 === 0 && r > 170 && data[i + 1] < 75 && data[i + 2] > 50);
    }, x);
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
