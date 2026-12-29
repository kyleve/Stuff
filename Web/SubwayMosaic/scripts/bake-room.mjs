// Rebuild the editor's neutral reflection map with the workspace versions
// of Three.js and Chromium. No server, installed GPU or external images needed.
import { writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';
import { roomFormat } from '../src/rendering/room-format.ts';

const three = import.meta.resolve('three');
const modules = new Map([
    ['/three.js', three],
    ['/three.core.js', new URL('three.core.js', three)],
    ['/room.js', import.meta.resolve('three/addons/environments/RoomEnvironment.js')],
]);

async function bake({ levels, maxSide, logScale }) {
    const THREE = await import('three');
    const { RoomEnvironment } = await import('/room.js');
    const renderer = new THREE.WebGLRenderer({ alpha: true, antialias: true });
    const gl = renderer.getContext();
    const room = new RoomEnvironment();
    const generator = new THREE.PMREMGenerator(renderer);
    const target = generator.fromScene(room, .04);
    const samples = [];
    if (target.texture.mipmaps.map(mip => mip.width).join() !== levels.join()) {
        throw new Error('Review the new Three.js roughness levels before rebuilding the editor light');
    }
    // Three.js reflects X when sampling a loaded cube, but leaves a render
    // target alone. Swap the two X faces and mirror each row to compensate.
    for (const face of [1, 0, 2, 3, 4, 5]) {
        for (const [level, { width }] of target.texture.mipmaps.entries()) {
            renderer.setRenderTarget(target, face, level);
            const rgba = new Float32Array(width * width * 4);
            gl.readPixels(0, 0, width, width, gl.RGBA, gl.FLOAT, rgba);
            if (gl.getError() !== gl.NO_ERROR) throw new Error('Could not read the room reflections');
            const step = Math.max(1, width / maxSide);
            const offset = step === 1 ? 0 : 1;
            function sample(x, y) {
                const i = 4 * (y * width + width - 1 - x);
                if (rgba[i] !== rgba[i + 1] || rgba[i] !== rgba[i + 2]) throw new Error('The studio light must be neutral');
                return rgba[i];
            }
            // At even reductions the new texel center falls between four samples.
            for (let y = Math.floor(step / 2); y < width; y += step) {
                for (let x = Math.floor(step / 2); x < width; x += step) {
                    const value = (sample(x, y) + sample(x - offset, y) + sample(x, y - offset) + sample(x - offset, y - offset)) / 4;
                    // Log intensity keeps faint reflections and light sources brighter
                    // than white in the same byte. A linear byte loses the shadows.
                    const light = Math.round(logScale * Math.log1p(value));
                    if (!(light >= 0 && light <= 255)) throw new Error('Room light outside the stored range');
                    samples.push(light);
                }
            }
        }
    }
    if (!samples.some(light => light > 0)) throw new Error('Missing room lighting');
    return samples;
}

const browser = await chromium.launch({ args: ['--use-angle=swiftshader'] });
try {
    const page = await browser.newPage();
    await page.route('**/*', route => {
        const path = new URL(route.request().url()).pathname;
        if (path === '/') return route.fulfill({
            contentType: 'text/html',
            body: '<script type="importmap">{"imports":{"three":"/three.js"}}</script>',
        });
        return route.fulfill({ contentType: 'text/javascript', path: fileURLToPath(modules.get(path)) });
    });
    await page.goto('http://localhost/');
    const samples = await page.evaluate(bake, roomFormat);
    await writeFile(new URL('../src/rendering/room.bin', import.meta.url), Buffer.from(samples));
} finally {
    await browser.close();
}
