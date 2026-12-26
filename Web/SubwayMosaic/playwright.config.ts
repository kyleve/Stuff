import { defineConfig } from '@playwright/test';
import pkg from './package.json' with { type: 'json' };

const renderings = '**/renderings.spec.ts';
const desktop = { width: 1366, height: 850 };

export default defineConfig({
    testDir: './tests/browser',
    use: {
        baseURL: process.env.MOSAIC_URL ?? 'http://localhost:4397/',
        trace: 'retain-on-failure',
    },
    updateSnapshots: 'none',
    snapshotPathTemplate: '{testDir}/__Snapshots__/{arg}{ext}',
    projects: pkg.browserProjects.map(({ name, browserName }) => {
        const engine = browserName as 'chromium' | 'webkit';
        if (name === 'renderings') {
            // Queue the single-worker snapshots before phone tests so the second worker stays busy.
            return {
                name, testMatch: renderings,
                use: {
                    browserName: engine, viewport: desktop,
                    // SwiftShader draws the 3D scene. CPU painting is faster for the many small texture strokes.
                    launchOptions: { args: ['--use-angle=swiftshader', '--disable-accelerated-2d-canvas'] },
                },
            };
        }
        return {
            name, testIgnore: renderings,
            use: {
                browserName: engine,
                viewport: name === 'phone' ? { width: 390, height: 844 } : desktop,
                hasTouch: name === 'phone',
            },
        };
    }),
});
