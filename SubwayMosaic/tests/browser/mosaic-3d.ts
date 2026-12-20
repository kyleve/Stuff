import type { Page } from '@playwright/test';

// Desktop WebGL can take over 20 seconds to shade a mosaic on a shared runner.
export const mosaic3DTimeout = 40_000;

export async function prepareMosaic3D(page: Page, project: string) {
    if (process.env.CI && project === 'desktop') {
        // Set the width before the first 2D sample. The 3D preview still spans
        // two 2048px WebGL sections and uses the same wide crop as the reference.
        await page.setViewportSize({ width: 1024, height: 850 });
    }
}
