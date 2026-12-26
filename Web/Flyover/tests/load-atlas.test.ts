import assert from 'node:assert/strict';
import { test } from 'node:test';
import { openAtlas } from '../src/scripts/load-atlas.ts';

void test('loader fetches the hosted manifest before starting the viewer', async t => {
    const shown: unknown[] = [];
    const manifest = { schemaVersion: 1 };
    Object.assign(globalThis, {
        location: new URL('https://example.org/reviews/atlas/'),
        document: { baseURI: 'https://example.org/reviews/atlas/' },
    });
    const fetch = t.mock.method(globalThis, 'fetch', () => Promise.resolve(Response.json(manifest)));
    const root = { removeAttribute: (name: string) => { shown.push(name); } };
    await openAtlas(root as HTMLElement, value => shown.push(value));
    assert.equal(fetch.mock.callCount(), 1);
    const [url] = fetch.mock.calls[0].arguments;
    assert.ok(url instanceof URL);
    assert.equal(url.href, 'https://example.org/reviews/atlas/manifest.json');
    assert.deepEqual(shown, [manifest, 'aria-busy']);
});

void test('load errors remain visible and never start a partial viewer', async t => {
    for (const scenario of ['http', 'json', 'schema', 'network', 'file', 'startup']) {
        const removed: string[] = [];
        let displayed: HTMLElement | undefined;
        let starts = 0;
        Object.assign(globalThis, {
            location: { protocol: scenario === 'file' ? 'file:' : 'https:' },
            document: {
                baseURI: 'https://example.org/',
                createElement: () => ({
                    children: [] as HTMLElement[],
                    setAttribute() {},
                    append(...children: HTMLElement[]) { this.children.push(...children); },
                }),
            },
        });
        const fetch = t.mock.method(globalThis, 'fetch', () => {
            if (scenario === 'network') throw Error('Network unavailable');
            if (scenario === 'http') return Promise.resolve(Response.json({ schemaVersion: 1 }, { status: 404 }));
            if (scenario === 'json') return Promise.resolve(new Response('bad JSON'));
            return Promise.resolve(Response.json({ schemaVersion: scenario === 'schema' ? 2 : 1 }));
        });
        const root = {
            replaceChildren(element: HTMLElement) { displayed = element; },
            removeAttribute(name: string) { removed.push(name); },
        };
        await openAtlas(root as HTMLElement, () => {
            starts++;
            if (scenario === 'startup') throw Error('Invalid catalog');
        });
        assert.equal(fetch.mock.callCount(), scenario === 'file' ? 0 : 1);
        fetch.mock.restore();
        assert.equal(starts, scenario === 'startup' ? 1 : 0);
        assert.ok(displayed);
        assert.equal(displayed.children[0].textContent, 'Flyover cannot open this atlas');
        assert.ok(displayed.children[1].textContent);
        assert.deepEqual(removed, ['aria-busy']);
    }
});
