import assert from 'node:assert/strict';
import { test, type TestContext } from 'node:test';
import { openAtlas } from '../src/scripts/load-atlas.ts';
import type { AtlasManifest } from '../src/scripts/manifest.ts';
import { fixture } from './browser/fixture.ts';

function installPage(context: TestContext) {
    const location = { protocol: 'http:' };
    const document = {
        baseURI: 'http://localhost:4321/reviews/atlas/',
        createElement() {
            const children: HTMLElement[] = [];
            const attributes = new Map<string, string>();
            return {
                children,
                setAttribute(name: string, value: string) { attributes.set(name, value); },
                getAttribute(name: string) { return attributes.get(name); },
                append(...nodes: HTMLElement[]) { children.push(...nodes); },
            };
        },
    };
    Object.assign(globalThis, { location, document });
    context.after(() => {
        Reflect.deleteProperty(globalThis, 'document');
        Reflect.deleteProperty(globalThis, 'location');
    });
}

void test('loader uses the hosted subdirectory and starts only after valid JSON arrives', async context => {
    installPage(context);
    const manifest = fixture();
    const shown: (AtlasManifest | string)[] = [];
    const requested: string[] = [];
    context.mock.method(globalThis, 'fetch', (url: URL | RequestInfo) => {
        requested.push(new Request(url).url);
        return Promise.resolve(Response.json(manifest));
    });
    const root = { removeAttribute(name: string) { shown.push(name); } } as HTMLElement;
    await openAtlas(root, value => shown.push(value));
    assert.deepEqual(requested, ['http://localhost:4321/reviews/atlas/manifest.json']);
    assert.deepEqual(shown, [manifest, 'aria-busy']);
});

void test('load errors remain visible and never start a partial viewer', async context => {
    installPage(context);
    for (const scenario of ['http', 'json', 'schema', 'network', 'file', 'startup']) {
        const removed: string[] = [];
        const displayed: HTMLElement[] = [];
        let starts = 0;
        location.protocol = scenario === 'file' ? 'file:' : 'http:';
        const request = context.mock.method(globalThis, 'fetch', () => {
            if (scenario === 'network') return Promise.reject(new Error('Network unavailable'));
            if (scenario === 'http') return Promise.resolve(Response.json(fixture(), { status: 404 }));
            if (scenario === 'json') return Promise.resolve(new Response('{'));
            return Promise.resolve(Response.json({ schemaVersion: scenario === 'schema' ? 2 : 1 }));
        });
        const root = {
            replaceChildren(...nodes: HTMLElement[]) { displayed.push(...nodes); },
            removeAttribute(name: string) { removed.push(name); },
        } as HTMLElement;
        await openAtlas(root, () => {
            starts++;
            if (scenario === 'startup') throw new Error('Invalid catalog');
        });
        assert.equal(request.mock.callCount(), scenario === 'file' ? 0 : 1, scenario);
        request.mock.restore();
        assert.equal(starts, scenario === 'startup' ? 1 : 0, scenario);
        assert.equal(displayed[0].getAttribute('role'), 'alert', scenario);
        assert.equal(displayed[0].children[0].textContent, 'Flyover cannot open this atlas', scenario);
        const message = displayed[0].children[1].textContent;
        assert.ok(message, scenario);
        if (scenario === 'http') assert.match(message, /HTTP 404/);
        assert.deepEqual(removed, ['aria-busy'], scenario);
    }
});
