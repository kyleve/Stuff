import { expect, type Page } from '@playwright/test';

// Software renderers compile street and car lighting on the CPU. Give that
// first WebGL frame its own budget and keep interaction timeouts short.
export async function waitForDrive(page: Page) {
    await expect(page.locator('#dashboard')).toBeVisible({ timeout: 45000 });
}
