import { BufferAttribute, type Texture, type WebGLProgramParametersWithUniforms } from 'three';
import type { FacadeAtlas } from './facadeAtlas.ts';
import type { Faces } from './geometry.ts';
import indirect from './indirect.glsl?raw';
import glass from './glass.glsl?raw';
import type { Lighting } from './daylight.ts';
import { canvas, canvasMap } from './textures.ts';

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
    const window = windowGlass(), shop = canvasMap(pane);
    window.name = 'window';
    shop.name = 'shop';
    return { window, shop };
}

type Surface = ReturnType<Faces['mesh']>;

export function glazing(shader: WebGLProgramParametersWithUniforms, sky: Lighting) {
    sky.reflection.project(shader);
    shader.uniforms.lamps = sky.lamps;
    // A room occupies four consecutive vertices in the façade batch.
    // Vary the blinds per opening and keep both triangles in agreement.
    shader.vertexShader = 'flat out float room;\n' + shader.vertexShader.replace(
        '#include <begin_vertex>', '#include <begin_vertex>\nroom = fract(float(gl_VertexID / 4) * 0.618034);');
    shader.fragmentShader = 'flat in float room; uniform float lamps;\n' + shader.fragmentShader.replace(
        '#include <envmap_fragment>', glass);
}

export function wallLight(atlas: FacadeAtlas, texture: Texture) {
    function project(mesh: Surface) {
        const uv = atlas(mesh.geometry.getAttribute('position').array);
        mesh.geometry.setAttribute('patchUV', new BufferAttribute(uv, 2, true));
    }
    function shade(shader: WebGLProgramParametersWithUniforms) {
        shader.uniforms.radianceMap = { value: texture };
        shader.vertexShader = 'attribute vec2 patchUV; varying vec2 sunlightUV;\n' + shader.vertexShader.replace(
            '#include <begin_vertex>', '#include <begin_vertex>\nsunlightUV = patchUV;');
        shader.fragmentShader = 'uniform sampler2D radianceMap; varying vec2 sunlightUV;\n' +
            shader.fragmentShader.replace('#include <aomap_fragment>', `
                if (sunlightUV.x > 0.0) {
                    vec3 light = texture2D(radianceMap, sunlightUV).rgb;
                    ${indirect}
                }`);
    }
    return { project, shade };
}
