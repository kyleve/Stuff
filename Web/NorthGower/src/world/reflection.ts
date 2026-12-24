import {
    CubeCamera, CubeDepthTexture, LinearMipmapLinearFilter, Vector2, WebGLCubeRenderTarget,
    type CubeTexture, type MeshPhysicalMaterial, type Scene, type Vector3,
    type WebGLProgramParametersWithUniforms, type WebGLRenderer,
} from 'three';
import projection from './streetReflection.glsl?raw';

export function streetReflection(scene: Scene) {
    const size = 256;
    const depth = new CubeDepthTexture(size);
    const target = new WebGLCubeRenderTarget(size, {
        generateMipmaps: true, minFilter: LinearMipmapLinearFilter,
        // @ts-expect-error Three r187 supports cube depth attachments but its types only declare 2D depth.
        depthTexture: depth,
    });
    const clip = new Vector2(0.15, 85);
    const probe = new CubeCamera(clip.x, clip.y, target);
    const streetColour: { value: CubeTexture | null } = { value: null };
    const streetDepth: { value: CubeDepthTexture | null } = { value: null };
    function project(shader: WebGLProgramParametersWithUniforms) {
        Object.assign(shader.uniforms, {
            streetColour, streetDepth, streetOrigin: { value: probe.position }, streetClip: { value: clip },
        });
        shader.fragmentShader = projection + '\n' + shader.fragmentShader;
    }
    function capture(renderer: WebGLRenderer, point: Vector3) {
        probe.position.copy(point);
        // The windows sample both cube attachments. Unbind both before
        // writing to them, including Three's lighting environment.
        scene.environment = streetColour.value = streetDepth.value = null;
        renderer.shadowMap.autoUpdate = false;
        probe.update(renderer, scene);
        renderer.shadowMap.autoUpdate = true;
        streetDepth.value = depth;
        scene.environment = streetColour.value = target.texture;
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
