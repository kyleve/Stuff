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
        // The snapshot file runs on one worker. Queue it before the phone
        // suite so the second CI worker can keep running WebKit tests.
        {
            name: 'renderings', testMatch: renderings,
            // SwiftShader renders the 3D scene. Painting the many small
            // strokes in its 2D textures is faster on the CPU directly.
            use: {
                ...desktop,
                launchOptions: { args: ['--use-angle=swiftshader', '--disable-accelerated-2d-canvas'] },
            },
        },
        {
            name: 'phone', testIgnore: renderings,
            use: { browserName: 'webkit', viewport: { width: 390, height: 844 }, hasTouch: true },
        },
    ],
});
