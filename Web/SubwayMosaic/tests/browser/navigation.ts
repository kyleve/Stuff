import type { Page } from '@playwright/test';

// Use the exposed shortcut when there is one. The same menu covers
// smaller screens and switching to a different agency.
export async function chooseDesign(page: Page, id: string) {
    const shortcut = page.locator(`#shortcuts [data-family="${id}"], [data-vehicle="${id}"]`);
    if (await shortcut.isVisible()) {
        await shortcut.click();
        return shortcut;
    }
    await page.locator('#switch-design').click();
    const choice = id === 'transit' ? page.locator('#transit') :
        page.locator('#design-menu').locator(`[data-family="${id}"], [data-agency="${id}"]`);
    await choice.click();
    return choice;
}
