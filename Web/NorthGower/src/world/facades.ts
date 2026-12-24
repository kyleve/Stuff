import { BufferAttribute, RepeatWrapping, type Texture, type WebGLProgramParametersWithUniforms } from 'three';
import type { FacadeAtlas } from './facadeAtlas.ts';
import type { Faces } from './geometry.ts';
import indirect from './indirect.glsl?raw';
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

export function glazing(shader: WebGLProgramParametersWithUniforms, reflection: StreetReflection) {
    reflection.project(shader);
    // A room occupies four consecutive vertices in the façade batch.
    // Vary the blinds per opening and keep both triangles in agreement.
    shader.vertexShader = 'flat out float room;\n' + shader.vertexShader.replace(
        '#include <begin_vertex>', '#include <begin_vertex>\nroom = fract(float(gl_VertexID / 4) * 0.618034);');
    shader.fragmentShader = 'flat in float room;\n' + shader.fragmentShader.replace(
        '#include <envmap_fragment>', glass);
}

export function wallLight(mesh: Surface, atlas: FacadeAtlas, texture: Texture) {
    const uv = atlas(mesh.geometry.getAttribute('position').array);
    mesh.geometry.setAttribute('patchUV', new BufferAttribute(uv, 2, true));
    return (shader: WebGLProgramParametersWithUniforms) => {
        shader.uniforms.radianceMap = { value: texture };
        shader.vertexShader = 'attribute vec2 patchUV; varying vec2 sunlightUV;\n' + shader.vertexShader.replace(
            '#include <begin_vertex>', '#include <begin_vertex>\nsunlightUV = patchUV;');
        shader.fragmentShader = 'uniform sampler2D radianceMap; varying vec2 sunlightUV;\n' +
            shader.fragmentShader.replace('#include <aomap_fragment>', `
                if (sunlightUV.x > 0.0) {
                    vec3 light = texture2D(radianceMap, sunlightUV).rgb;
                    ${indirect}
                }`);
    };
}
