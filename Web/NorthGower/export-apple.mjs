import { chromium } from '@playwright/test';
import { copyFile, readFile, readdir, stat } from 'node:fs/promises';
import { inflateRawSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';

// Run against the checkout's local Astro server. A blank page gives the
// model builders the same canvas and colour space as the browser game.
const root = fileURLToPath(new URL('.', import.meta.url));
const port = Number(process.argv[2]);
if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('Pass the local North Gower prototype port.');
const base = 'http://127.0.0.1:' + port + '/';
const output = process.argv[3];
if (!output) throw new Error('Run export-apple.rb to prepare a staging directory.');
// Keep the same canvas rasterizer as the game on the Mac. No 3D context
// or reflection targets are required to build the village.
const args = ['--disable-webgl'];
if (process.platform === 'darwin') args.push('--use-angle=metal');
const browser = await chromium.launch({ args });
try {
    const page = await browser.newPage();
    await page.route(base, r => r.fulfill({ contentType: 'text/html', body: '<title>North Gower</title>' }));
    page.on('console', message => {
        if (message.type() === 'error') console.error(message.text());
    });
    await page.goto(base);
    const files = await page.evaluateHandle(async () => (await import('/src/bake/native.ts')).bake());
    for (const name of ['Village.ng', 'Terrain.ng', 'Winter.ng', 'Groves.ng', 'Catalog.ng']) {
        const finished = page.waitForEvent('download');
        await files.evaluate((data, name) => {
            const a = globalThis.document.createElement('a');
            a.href = URL.createObjectURL(data[name]);
            a.download = name;
            a.click();
        }, name);
        const download = await finished;
        const path = resolve(output, name);
        const size = (await stat(await download.path())).size;
        if (!size || size > 95_000_000) throw new Error('Unexpected file size for ' + name);
        await download.saveAs(path);
        console.log(name, size);
    }
} finally {
    await browser.close();
}

const data = await readFile(resolve(output, 'Catalog.ng'));
const json = inflateRawSync(data.subarray(4));
if (json.byteLength !== data.readUInt32LE()) throw new Error('Incomplete North Gower catalog.');
const catalog = JSON.parse(json.toString());
for (const { name } of catalog.textures) {
    if (!/^[a-zA-Z]+$/.test(name)) throw new Error('Invalid texture name');
    await copyFile(resolve(root, 'public/textures', name + '.webp'), resolve(output, name + '.webp'));
}
await copyFile(resolve(root, 'src/hud/gt.webp'), resolve(output, 'Opel.webp'));
for (const name of Object.keys(catalog.vehicles)) {
    if (!/^[a-z0-9]+$/.test(name)) throw new Error('Invalid vehicle name');
    const file = name + '-preview.webp';
    await copyFile(resolve(root, 'src/hud', file), resolve(output, file));
}
for (const key of await readdir(resolve(root, 'public/sounds'))) {
    if (key.endsWith('.wav')) await copyFile(resolve(root, 'public/sounds', key), resolve(output, key));
}
await copyFile(resolve(root, 'public/three-LICENSE.txt'), resolve(output, 'Three.txt'));
console.log(catalog.blocks.length, 'blocks,', catalog.trees.length, 'trees,', catalog.decals.length, 'decals.');
