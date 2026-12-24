import {
    CubeCamera, CubeDepthTexture, HalfFloatType, LinearMipmapLinearFilter, Vector2, WebGLCubeRenderTarget,
    Vector3, type CubeTexture, type MeshPhysicalMaterial, type PerspectiveCamera, type Scene,
    type WebGLProgramParametersWithUniforms, type WebGLRenderer,
} from 'three';
import projection from './streetReflection.glsl?raw';

function buffer() {
    const size = 256;
    const depth = new CubeDepthTexture(size);
    const target = new WebGLCubeRenderTarget(size, {
        generateMipmaps: true, minFilter: LinearMipmapLinearFilter,
        // @ts-expect-error Three r187 supports cube depth attachments but its types only declare 2D depth.
        depthTexture: depth,
    });
    return { target, depth };
}

export function streetReflection(scene: Scene) {
    const clip = new Vector2(0.15, 85);
    let front = buffer(), back = buffer();
    const origin = new Vector3();
    const probe = new CubeCamera(clip.x, clip.y, back.target);
    let face = 0;
    const streetColour: { value: CubeTexture | null } = { value: null };
    const streetDepth: { value: CubeDepthTexture | null } = { value: null };
    function project(shader: WebGLProgramParametersWithUniforms) {
        Object.assign(shader.uniforms, {
            streetColour, streetDepth, streetOrigin: { value: origin }, streetClip: { value: clip },
        });
        shader.fragmentShader = projection + '\n' + shader.fragmentShader;
    }
    function capture(renderer: WebGLRenderer, point: Vector3) {
        const displacement = point.distanceTo(origin);
        const immediate = !streetColour.value || displacement > 29;
        if (face === 0 && !immediate && displacement < 10) return;

        // Keep sampling the last complete panorama while filling the
        // other buffer, one face per driving frame. At launch or after
        // jumping across the map, capture the new street immediately.
        const auto = renderer.shadowMap.autoUpdate;
        renderer.shadowMap.autoUpdate = false;
        try {
            if (immediate) {
                // Allocate both pairs of GPU attachments before driving.
                // Delaying one until the first bend stalls that frame.
                if (!streetColour.value) {
                    if (renderer.extensions.has('EXT_color_buffer_float')) {
                        front.target.texture.type = back.target.texture.type = HalfFloatType;
                    }
                    renderer.initRenderTarget(front.target);
                }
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
                if (++face < 6) return;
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
        scene.environment = streetColour.value = front.target.texture;
        scene.environmentIntensity = 1.04;
    }

    function clearcoat(material: MeshPhysicalMaterial) {
        material.onBeforeCompile = shader => {
            project(shader);
            // Keep the broad image-based metallic highlight. Only the
            // clear coat reflects the fine detail of the local scene.
            shader.fragmentShader = shader.fragmentShader.replace('#include <opaque_fragment>', `
                vec3 eye = inverseTransformDirection(normalize(vViewPosition), viewMatrix);
                vec3 face = inverseTransformDirection(geometryClearcoatNormal, viewMatrix);
                vec3 street = streetLight(eye, face, length(vViewPosition), 0.38 + 9.0 * clearcoatRoughness);
                outgoingLight += 0.79 * material.clearcoat * (street * Fcc - clearcoatSpecularIndirect);
                #include <opaque_fragment>
            `);
        };
    }
    return { project, capture, clearcoat };
}

export type StreetReflection = ReturnType<typeof streetReflection>;
