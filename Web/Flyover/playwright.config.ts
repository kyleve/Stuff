import { defineConfig } from '@playwright/test';

export default defineConfig({
    globalSetup: './tests/browser/server.mjs',
    testDir: './tests/browser',
    workers: process.env.CI ? 2 : 6,
    retries: 0,
    use: { trace: 'retain-on-failure' },
    projects: ['chromium', 'webkit'].flatMap(browserName => [
        { name: `${browserName}-desktop`, use: { browserName: browserName as 'chromium' | 'webkit', viewport: { width: 1280, height: 900 } } },
        { name: `${browserName}-portrait`, use: { browserName: browserName as 'chromium' | 'webkit', viewport: { width: 390, height: 844 }, hasTouch: true } },
        { name: `${browserName}-landscape`, use: { browserName: browserName as 'chromium' | 'webkit', viewport: { width: 844, height: 390 }, hasTouch: true } },
    ]),
});
