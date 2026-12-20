import { test, type Page } from '@playwright/test';

function desktopCI() {
    return process.env.CI && test.info().project.name === 'desktop';
}

// A single WebGL frame has taken 53 seconds on a shared Chromium runner.
export function mosaic3DTimeout() {
    return desktopCI() ? 60_000 : 40_000;
}

export async function prepareMosaic3D(page: Page, frames: number) {
    if (!desktopCI()) return;
    // Playwright's 90s slow-test limit can expire even when each frame
    // finishes on time. Leave a separate allowance for the other interactions.
    test.setTimeout(frames * mosaic3DTimeout() + 30_000);

    // A 1024px viewport produces a 2121px canvas. Rendering the last 73px
    // redraws the entire mesh. Only the boundary test needs that second pass.
    const width = test.info().tags.includes('@tiled') ? 1024 : 750;
    await page.setViewportSize({ width, height: 850 });
}
