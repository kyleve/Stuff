import { test, type Page } from '@playwright/test';
import { interactionPreview, limitPreview } from './preview.ts';

function desktopCI() {
    return process.env.CI && test.info().project.name === 'desktop';
}

// A single WebGL frame has taken 53 seconds on a shared Chromium runner.
export function webGLTimeout(normal = 40_000) {
    return desktopCI() ? 60_000 : normal;
}

export async function prepareWebGL(page: Page, slowFrames = 3) {
    // The usual 90s slow-test limit can expire across multiple captures.
    if (desktopCI()) test.setTimeout(slowFrames * webGLTimeout() + 30_000);

    // Link and form tests need 3D mode to be selectable, but do not
    // inspect the preview pixels. Leave WebGL available for real exports.
    if (test.info().tags.includes('@draft')) return interactionPreview(page, { webGL: true });
    if (!desktopCI()) return;

    // Keep the seam test wide enough to require a second WebGL capture.
    if (test.info().tags.includes('@tiled')) {
        await page.setViewportSize({ width: 1024, height: 850 });
        return;
    }

    // A smaller viewport alone still produces a 1600px canvas.
    await limitPreview(page, 1024);
}
