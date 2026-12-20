import { defineConfig } from '@playwright/test';

export default defineConfig({
    testDir: './tests/browser',
    use: {
        baseURL: process.env.MOSAIC_URL ?? 'http://localhost:4397/',
        trace: 'retain-on-failure',
    },
    projects: [
        { name: 'desktop', use: { browserName: 'chromium', viewport: { width: 1366, height: 850 } } },
        { name: 'phone', use: { browserName: 'webkit', viewport: { width: 390, height: 844 }, hasTouch: true } },
    ],
});
