import { defineConfig } from '@playwright/test';

const renderings = '**/renderings.spec.ts';
const desktop = { browserName: 'chromium' as const, viewport: { width: 1366, height: 850 } };

export default defineConfig({
    testDir: './tests/browser',
    use: {
        baseURL: process.env.MOSAIC_URL ?? 'http://localhost:4397/',
        trace: 'retain-on-failure',
    },
    updateSnapshots: 'none',
    snapshotPathTemplate: '{testDir}/__Snapshots__/{arg}{ext}',
    projects: [
        { name: 'desktop', testIgnore: renderings, use: desktop },
        {
            name: 'phone', testIgnore: renderings,
            use: { browserName: 'webkit', viewport: { width: 390, height: 844 }, hasTouch: true },
        },
        {
            name: 'renderings', testMatch: renderings,
            use: { ...desktop, launchOptions: { args: ['--use-angle=swiftshader'] } },
        },
    ],
});
