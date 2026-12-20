import type { Page } from '@playwright/test';

// A paint often completes just after an assertion polls. Check the same
// readiness signal on each frame without a round trip to the test runner.
export async function waitForPreview(page: Page, timeout = 5_000) {
    await page.waitForFunction(
        () => document.querySelector('#preview')?.getAttribute('aria-busy') === 'false',
        undefined, { timeout },
    );
}
