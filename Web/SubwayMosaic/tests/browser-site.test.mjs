import assert from 'node:assert/strict';
import { existsSync, mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { buildFiles } from '../../../Tools/Web/Tests/browser-site.mjs';
import setup from './browser/server.mjs';

test('the browser runner discards its build directory even if the builder fails', () => {
    let staging;
    function build(output) {
        staging = dirname(output);
        mkdirSync(output);
        writeFileSync(join(output, 'index.html'), 'editor');
    }
    const files = buildFiles(build);
    assert.equal(files.get('index.html').toString(), 'editor');
    assert.equal(existsSync(staging), false);
    assert.throws(() => buildFiles(output => {
        build(output);
        throw new Error('partial build');
    }), /partial build/);
    assert.equal(existsSync(staging), false);
});

async function start(t) {
    const stop = await setup();
    if (stop) t.after(stop);
    return process.env.PLAYWRIGHT_TEST_BASE_URL;
}

test('only an explicit local preview can replace the editor built for this run', async t => {
    delete process.env.CI;
    delete process.env.MOSAIC_URL;
    process.env.PLAYWRIGHT_TEST_BASE_URL = 'http://localhost:4397/';
    const local = await start(t);
    const url = new URL(local);
    assert.equal(url.hostname, '127.0.0.1');
    assert.equal(url.pathname, '/Stuff/subway-tile/');
    const page = await globalThis.fetch(url);
    assert.match(await page.text(), /href="\/Stuff\/subway-tile\/tile.svg"/);
    assert.equal((await globalThis.fetch(url.origin)).status, 404);

    // Leave that server running. CI still needs a separate, fresh build.
    process.env.MOSAIC_URL = local;
    process.env.CI = 'true';
    const ci = await start(t);
    assert.notEqual(ci, local);
    assert.equal((await globalThis.fetch(ci)).status, 200);

    delete process.env.CI;
    assert.equal(await start(t), local);
    process.env.MOSAIC_URL = local.slice(0, -1);
    await assert.rejects(start(t), /MOSAIC_URL.*ending in \//);
});
