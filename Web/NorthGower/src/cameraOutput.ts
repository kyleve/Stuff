import {
    DepthTexture, HalfFloatType, NearestFilter, RGFormat, ShaderMaterial, Vector2, WebGLRenderTarget,
    type PerspectiveCamera, type Scene, type WebGLRenderer,
} from 'three';
import { FullScreenQuad } from 'three/addons/postprocessing/Pass.js';
import type { Lighting } from './world/daylight.ts';
import type { Air } from './world/weather.ts';
import mist from './mist.glsl?raw';
import occlusion from './occlusion.glsl?raw';
import glare from './glare.glsl?raw';
import display from './display.glsl?raw';

const vertexShader = `
    varying vec2 coord;
    void main() {
        coord = uv;
        gl_Position = vec4(position.xy, 0.0, 1.0);
    }`;

// A device can expose floating-point textures but have no multisampled
// renderbuffer for them. In that case retain the canvas antialiasing.
function samplesForFrame(renderer: WebGLRenderer) {
    const gl = renderer.getContext();
    if (!(gl instanceof WebGL2RenderingContext) || !renderer.extensions.has('EXT_color_buffer_float')) return 0;
    const supported: unknown = gl.getInternalformatParameter(gl.RENDERBUFFER, gl.RGBA16F, gl.SAMPLES);
    if (!(supported instanceof Int32Array)) return 0;
    if (devicePixelRatio > 1 && supported.includes(2)) return 2;
    return supported.includes(4) ? 4 : 0;
}

// The width of the glow scales with the size of the viewport. Downsample
// the highlights twice to capture both nearby and more diffuse glare.
function scatter(source: WebGLRenderTarget, highlights: boolean, light: Lighting) {
    const target = new WebGLRenderTarget(1, 1, { type: HalfFloatType, depthBuffer: false });
    const pass = new FullScreenQuad(new ShaderMaterial({
        vertexShader, fragmentShader: glare, depthTest: false, depthWrite: false,
        uniforms: { twilight: light.twilight, source: { value: source.texture }, highlights: { value: highlights } },
    }));
    return { target, pass };
}

// Only apply contact shadows and lens effects to the driver's view.
// Reflections and the car's environment probe need the unprocessed light.
export function cameraOutput(
    renderer: WebGLRenderer, scene: Scene, camera: PerspectiveCamera, light: Lighting, air: Air,
) {
    const samples = samplesForFrame(renderer);
    if (!samples) {
        return { resize() {}, draw() { renderer.render(scene, camera); return Infinity; } };
    }
    const depth = new DepthTexture(1, 1);
    const frame = new WebGLRenderTarget(1, 1, { type: HalfFloatType, depthTexture: depth, samples });
    const shade = new WebGLRenderTarget(1, 1, {
        type: HalfFloatType, format: RGFormat, depthBuffer: false,
        minFilter: NearestFilter, magFilter: NearestFilter,
    });
    const glow = scatter(frame, true, light);
    const halo = scatter(glow.target, false, light);
    const common = {
        projection: { value: camera.projectionMatrix },
        depth: { value: depth }, clipPlanes: { value: new Vector2(camera.near, camera.far) },
    };
    const shadows = new FullScreenQuad(new ShaderMaterial({
        vertexShader, fragmentShader: occlusion, depthTest: false, depthWrite: false,
        uniforms: common,
    }));
    const output = new FullScreenQuad(new ShaderMaterial({
        vertexShader, fragmentShader: display.replace('#include <mist>', mist), depthTest: false, depthWrite: false,
        uniforms: {
            ...common, ...air, sun: { value: light.sun }, twilight: light.twilight,
            horizon: { value: light.fog.color }, viewToWorld: { value: camera.matrixWorld },
            radiance: { value: frame.texture }, shade: { value: shade.texture },
            glow: { value: glow.target.texture }, halo: { value: halo.target.texture },
        },
    }));
    return {
        resize() {
            const { width, height } = renderer.domElement;
            frame.setSize(width, height);
            shade.setSize(Math.ceil(width / 2), Math.ceil(height / 2));
            glow.target.setSize(Math.ceil(width / 4), Math.ceil(height / 4));
            halo.target.setSize(Math.ceil(width / 16), Math.ceil(height / 16));
        },
        draw() {
            renderer.setRenderTarget(frame);
            renderer.render(scene, camera);
            renderer.setRenderTarget(shade);
            shadows.render(renderer);
            renderer.setRenderTarget(glow.target);
            glow.pass.render(renderer);
            renderer.setRenderTarget(halo.target);
            halo.pass.render(renderer);
            renderer.setRenderTarget(null);
            output.render(renderer);
            return air.mist.value > 0 ? 0.12 : Infinity;
        },
    };
}
