import { Float32BufferAttribute, RepeatWrapping } from 'three';
import type { Faces } from './geometry.ts';
import glass from './glass.glsl?raw';
import type { StreetReflection } from './reflection.ts';
import { canvas, canvasMap } from './textures.ts';

function siding() {
    const ctx = canvas(256, 256);
    const board = ctx.createLinearGradient(0, 0, 0, 32);
    board.addColorStop(0, '#706f70');
    board.addColorStop(0.065, '#b9b9b9');
    board.addColorStop(0.25, '#e8e8e8');
    board.addColorStop(0.89, '#fafafa');
    board.addColorStop(1, '#ffffff');
    for (let i = 0; i < 8; i++) {
        ctx.fillStyle = board;
        ctx.fillRect(0, 0, 256, 32);
        ctx.translate(0, 32);
    }
    const map = canvasMap(ctx);
    map.wrapS = map.wrapT = RepeatWrapping;
    return map;
}

function garage() {
    const ctx = canvas(768, 384);
    ctx.fillStyle = '#c6c0b4';
    ctx.fillRect(0, 0, 768, 384);
    for (let j = 0; j < 5; j++) {
        for (let i = 0; i < 8; i++) {
            const x = i * 96, y = j * 77;
            ctx.fillStyle = '#f9f8f4';
            ctx.fillRect(x, y + 2, 96, 74);
            ctx.fillStyle = '#b6b3aa';
            ctx.fillRect(x + 8, y + 9, 80, 60);
            ctx.fillStyle = '#eeeae3';
            ctx.fillRect(x + 11, y + 14, 74, 55);
            ctx.fillStyle = j === 0 ? '#34424a' : '#fcfbf5';
            ctx.fillRect(x + 14, y + 16, 68, 46);
            if (j === 0) {
                ctx.fillStyle = '#222529';
                ctx.fillRect(x + 14, y + 16, 68, 12);
            }
        }
    }
    ctx.fillStyle = '#56534c';
    ctx.fillRect(365, 300, 38, 7);
    return canvasMap(ctx);
}

function windowGlass() {
    const ctx = canvas(384, 384);
    ctx.fillStyle = '#141c24';
    ctx.fillRect(0, 0, 384, 384);
    ctx.fillStyle = '#d4d1c7';
    ctx.fillRect(0, 175, 384, 10);
    ctx.fillRect(188, 0, 8, 384);
    ctx.strokeStyle = '#786f60';
    ctx.lineWidth = 12;
    ctx.strokeRect(0, 0, 384, 384);
    return canvasMap(ctx);
}

export function facades() {
    // A single pane spans the full opening behind a shop's freestanding
    // mullions. Use a separate surface from the residential sash texture.
    const pane = canvas(4, 4);
    pane.fillStyle = '#0c131b';
    pane.fillRect(0, 0, 4, 4);
    return { siding: siding(), garage: garage(), window: windowGlass(), shop: canvasMap(pane) };
}

type Surface = ReturnType<Faces['mesh']>;

export function glazing(mesh: Surface, reflection: StreetReflection) {
    mesh.material.onBeforeCompile = shader => {
        reflection.project(shader);
        // A room occupies four consecutive vertices in the façade batch.
        // Vary the blinds per opening and keep both triangles in agreement.
        shader.vertexShader = 'flat out float room;\n' + shader.vertexShader.replace(
            '#include <begin_vertex>', '#include <begin_vertex>\nroom = fract(float(gl_VertexID / 4) * 0.618034);');
        shader.fragmentShader = 'flat in float room;\n' + shader.fragmentShader.replace(
            '#include <envmap_fragment>', glass);
    };
}

// The ambient contribution falls off under the eave even beyond the
// directional shadow map. Measure from each wall's own top and sill.
export function wallLight(mesh: Surface) {
    const p = mesh.geometry.getAttribute('position');
    const distances = new Float32Array(p.count * 2);
    for (let i = 0; i < p.count; i += 4) {
        const low = Math.min(p.getY(i), p.getY(i + 1));
        const high = Math.max(p.getY(i + 2), p.getY(i + 3));
        for (let j = i; j < i + 4; j++) {
            distances[j * 2] = Math.max(0, p.getY(j) - low);
            distances[j * 2 + 1] = Math.max(0, high - p.getY(j));
        }
    }
    mesh.geometry.setAttribute('edges', new Float32BufferAttribute(distances, 2));
    mesh.material.onBeforeCompile = shader => {
        shader.vertexShader = 'attribute vec2 edges; varying vec2 reveal;\n' + shader.vertexShader.replace(
            '#include <begin_vertex>', '#include <begin_vertex>\nreveal = edges;');
        shader.fragmentShader = 'varying vec2 reveal;\n' + shader.fragmentShader.replace('#include <aomap_fragment>', `
            float underRoof = exp(-3.7 * reveal.y);
            reflectedLight.indirectDiffuse *= (1.0 - 0.42 * exp(-2.7 * reveal.x)) * (1.0 - 0.72 * underRoof);
            reflectedLight.directDiffuse *= 1.0 - 0.48 * underRoof;
        `);
    };
}
