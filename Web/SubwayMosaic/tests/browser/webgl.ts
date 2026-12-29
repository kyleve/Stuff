import { test, type Page } from '@playwright/test';
import { interactionPreview, limitPreview } from './preview.ts';

function desktopCI() {
    return process.env.CI && test.info().project.name === 'desktop';
}

// A single WebGL frame has taken 53 seconds on a shared Chromium runner.
export function webGLTimeout(normal = 40_000) {
    return desktopCI() ? 60_000 : normal;
}

export async function requireWebGL(page: Page, slowFrames: number) {
    test.skip(!await page.evaluate(() => !!document.createElement('canvas').getContext('webgl2')), 'WebGL 2 required');
    // The usual 90s slow-test limit can expire across multiple captures.
    if (desktopCI()) test.setTimeout(slowFrames * webGLTimeout() + 30_000);
}

export async function prepareWebGL(page: Page, slowFrames = 3) {
    await requireWebGL(page, slowFrames);
    // Form tests use the vector proof. Tests that sample lighting or
    // wear can use the same small canvas with the real scene.
    const tags = test.info().tags;
    if (tags.includes('@draft')) return interactionPreview(page);
    if (tags.includes('@finish')) return interactionPreview(page, { finish: true });
    if (!desktopCI()) return;

    // Use the 1600px minimum for two worker columns. The seam test
    // widens the window when it needs a second WebGL capture.
    if (tags.includes('@tiled')) {
        await page.setViewportSize({ width: 1024, height: 850 });
        return;
    }

    // A smaller viewport alone still produces a 1600px canvas.
    await limitPreview(page, 1024);
}
