import {
    CubeCamera, CubeDepthTexture, HalfFloatType, LinearMipmapLinearFilter, UnsignedByteType, Vector2,
    Vector3, WebGLCubeRenderTarget, type CubeTexture, type MeshStandardMaterial, type PerspectiveCamera, type Scene,
    type WebGLProgramParametersWithUniforms, type WebGLRenderer,
} from 'three';
import type { Conditions } from '../drive/conditions.ts';
import type { signalPhase } from './traffic.ts';
import { reflectionLayer } from './layers.ts';
import beads from '../car/beads.glsl?raw';
import projection from './streetReflection.glsl?raw';

export type ReflectionType = typeof HalfFloatType | typeof UnsignedByteType;

export interface ReflectedLight {
    conditions: Conditions;
    beams: boolean;
    brakes: boolean;
    phase?: ReturnType<typeof signalPhase>;
}

export function lampsChanged(last: ReflectedLight | undefined, state: ReflectedLight) {
    return last?.beams !== state.beams || last.brakes !== state.brakes
        || last.phase?.fourth !== state.phase?.fourth || last.phase?.roger !== state.phase?.roger;
}

function buffer(type: ReflectionType) {
    const size = 256;
    const depth = new CubeDepthTexture(size);
    const target = new WebGLCubeRenderTarget(size, {
        type, generateMipmaps: true, minFilter: LinearMipmapLinearFilter,
        // @ts-expect-error Three r187 supports cube depth attachments but its types only declare 2D depth.
        depthTexture: depth,
    });
    return { target, depth };
}

export function streetReflection(scene: Scene, renderer: WebGLRenderer) {
    const hdr = renderer.extensions.has('EXT_color_buffer_float') || renderer.extensions.has('EXT_color_buffer_half_float');
    const type: ReflectionType = hdr ? HalfFloatType : UnsignedByteType;
    const clip = new Vector2(0.15, 85);
    let front = buffer(type), back = buffer(type);
    const origin = new Vector3();
    const probe = new CubeCamera(clip.x, clip.y, back.target);
    probe.layers.enable(reflectionLayer);
    const moisture = { value: 0 };
    let face = 0;
    let previous: ReflectedLight | undefined;
    const streetColour: { value: CubeTexture | null } = { value: null };
    const streetDepth: { value: CubeDepthTexture | null } = { value: null };
    function project(shader: WebGLProgramParametersWithUniforms) {
        Object.assign(shader.uniforms, {
            streetColour, streetDepth, streetOrigin: { value: origin }, streetClip: { value: clip },
        });
        shader.fragmentShader = projection + '\n' + shader.fragmentShader;
    }
    function capture(point: Vector3, state: ReflectedLight) {
        const displacement = point.distanceTo(origin);
        const { conditions } = state;
        moisture.value = conditions.wetness;
        const last = previous?.conditions;
        const sun = conditions.sun;
        const alignment = last ? sun.x * last.sun.x + sun.y * last.sun.y + sun.z * last.sun.z : 0;
        const immediate = last?.time !== conditions.time || last.weather !== conditions.weather
            || alignment < 0.994 || displacement > 29;
        // A light can change even when parked. Start the new panorama when
        // the beams actually reach the asphalt, after the housings roll up.
        const lights = lampsChanged(previous, state);
        if (lights) face = 0;
        if (!face && !immediate && !lights && alignment > 0.99995 && displacement < 10) return false;
        if (!face || immediate) previous = state;

        // Keep sampling the last complete panorama while filling the
        // other buffer, one face per driving frame. At launch or after
        // jumping across the map, capture the new street immediately.
        const auto = renderer.shadowMap.autoUpdate;
        renderer.shadowMap.autoUpdate = false;
        try {
            if (immediate) {
                // Allocate both pairs of GPU attachments before driving.
                // Delaying one until the first bend stalls that frame.
                if (!streetColour.value) renderer.initRenderTarget(front.target);
                probe.position.copy(point);
                probe.renderTarget = back.target;
                back.target.texture.mipmapsAutoUpdate = true;
                probe.update(renderer, scene);
            } else {
                if (face === 0) {
                    probe.position.copy(point);
                    probe.updateMatrixWorld();
                }
                // CubeCamera established the face order and orientations
                // during the first full capture.
                back.target.texture.mipmapsAutoUpdate = face === 5;
                renderer.setRenderTarget(back.target, face);
                renderer.render(scene, probe.children[face] as PerspectiveCamera);
                if (++face < 6) return true;
                back.target.texture.needsPMREMUpdate = true;
            }
        } finally {
            renderer.setRenderTarget(null);
            renderer.shadowMap.autoUpdate = auto;
        }
        face = 0;
        [front, back] = [back, front];
        origin.copy(probe.position);
        streetDepth.value = front.depth;
        streetColour.value = front.target.texture;
        // Three prefilters scene.environment into a half-float texture.
        // Byte-only devices can still sample the street cube directly.
        if (hdr) {
            scene.environment = streetColour.value;
            scene.environmentIntensity = 1.04;
        }
        return false;
    }

    function finish(material: MeshStandardMaterial) {
        material.onBeforeCompile = shader => {
            project(shader);
            shader.uniforms.moisture = moisture;
            const varyings = 'varying vec3 coatPoint, coatAxis;\n';
            shader.vertexShader = varyings + shader.vertexShader.replace('#include <begin_vertex>', `
                #include <begin_vertex>
                coatPoint = position;
                coatAxis = mat3(modelMatrix)[2];`);
            shader.fragmentShader = varyings + 'uniform float moisture;\n' + beads + shader.fragmentShader;
            // Keep the broad metallic highlight in the lacquer and use
            // the local view for its clear coat. Bare chrome and polished
            // wheels instead reflect the street directly in the metal.
            shader.fragmentShader = shader.fragmentShader.replace('#include <opaque_fragment>', `
                vec3 eye = inverseTransformDirection(normalize(vViewPosition), viewMatrix);
                vec3 reflectance = material.specularColorBlended * material.dfg.x + material.specularF90 * material.dfg.y;
                #ifdef USE_CLEARCOAT
                    vec3 face = droplets(inverseTransformDirection(geometryClearcoatNormal, viewMatrix));
                    vec3 street = streetLight(eye, face, length(vViewPosition), 0.38 + 9.0 * clearcoatRoughness);
                    outgoingLight += 0.79 * material.clearcoat * (street * Fcc - clearcoatSpecularIndirect);
                    #ifndef USE_ENVMAP
                        // Approximate diffuse light and the broad metallic reflection
                        // using the blurred levels of the byte cube.
                        vec3 sky = textureLod(streetColour, face, 5.8).rgb;
                        vec3 metal = textureLod(streetColour, reflect(-eye, face), 1.6 + 7.0 * material.roughness).rgb;
                        outgoingLight += 0.82 * (sky * material.diffuseContribution + metal * reflectance);
                    #endif
                #else
                    vec3 face = inverseTransformDirection(normal, viewMatrix);
                    vec3 street = streetLight(eye, face, length(vViewPosition), 0.26 + 6.1 * material.roughness);
                    outgoingLight += 0.81 * (street * reflectance - reflectedLight.indirectSpecular);
                #endif
                #include <opaque_fragment>
            `);
        };
    }
    return { type, project, capture, finish };
}

export type StreetReflection = ReturnType<typeof streetReflection>;
