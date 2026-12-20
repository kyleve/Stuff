import type { BrowserContext, Page } from '@playwright/test';

// Exercise ordinary editor interactions on the software fallback. The model
// tests cover real GPU capture, which can take nearly a minute per CI frame.
export async function disableWebGL(page: Page | BrowserContext) {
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
