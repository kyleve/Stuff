import {
    DepthTexture, HalfFloatType, NearestFilter, RGFormat, ShaderMaterial, Vector2, WebGLRenderTarget,
    type PerspectiveCamera, type Scene, type WebGLRenderer,
} from 'three';
import { FullScreenQuad } from 'three/addons/postprocessing/Pass.js';
import occlusion from './occlusion.glsl?raw';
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

// Apply contact shadows and tone mapping only to the driver's view.
// Reflections and the car's environment probe need the unprocessed light.
export function cameraOutput(renderer: WebGLRenderer, scene: Scene, camera: PerspectiveCamera) {
    const samples = samplesForFrame(renderer);
    if (!samples) {
        return { resize() {}, draw: () => renderer.render(scene, camera) };
    }
    const depth = new DepthTexture(1, 1);
    const frame = new WebGLRenderTarget(1, 1, { type: HalfFloatType, depthTexture: depth, samples });
    const shade = new WebGLRenderTarget(1, 1, {
        type: HalfFloatType, format: RGFormat, depthBuffer: false,
        minFilter: NearestFilter, magFilter: NearestFilter,
    });
    const common = {
        depth: { value: depth }, clipPlanes: { value: new Vector2(camera.near, camera.far) },
    };
    const shadows = new FullScreenQuad(new ShaderMaterial({
        vertexShader, fragmentShader: occlusion, depthTest: false, depthWrite: false,
        uniforms: { ...common, projection: { value: camera.projectionMatrix } },
    }));
    const output = new FullScreenQuad(new ShaderMaterial({
        vertexShader, fragmentShader: display, depthTest: false, depthWrite: false,
        uniforms: { ...common, radiance: { value: frame.texture }, shade: { value: shade.texture } },
    }));
    return {
        resize() {
            const { width, height } = renderer.domElement;
            frame.setSize(width, height);
            shade.setSize(Math.ceil(width / 2), Math.ceil(height / 2));
        },
        draw() {
            renderer.setRenderTarget(frame);
            renderer.render(scene, camera);
            renderer.setRenderTarget(shade);
            shadows.render(renderer);
            renderer.setRenderTarget(null);
            output.render(renderer);
        },
    };
}
