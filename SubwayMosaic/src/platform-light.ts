import * as THREE from 'three';
import lightURL from './powell-light.webp?url';

let lighting: Promise<THREE.Texture | undefined> | undefined;

// The Cycles bake covers x = -10 … 30 on the 384-unit wall. Mirror the
// ends for panoramas. Missing artwork can still use the real-time lamps.
export function platformLight() {
    lighting ??= new THREE.TextureLoader().loadAsync(lightURL).then(texture => {
        texture.colorSpace = THREE.SRGBColorSpace;
        texture.wrapS = THREE.MirroredRepeatWrapping;
        texture.repeat.x = 384 / 40;
        texture.offset.x = (10 - 192) / 40;
        return texture;
    }).catch(() => undefined);
    return lighting;
}

export function reflections(
    renderer: THREE.WebGLRenderer, scene: THREE.Scene, camera: THREE.PerspectiveCamera,
    floor: THREE.Mesh<THREE.PlaneGeometry, THREE.MeshStandardMaterial>, buffers: THREE.WebGLRenderTarget[],
) {
    // Keep the ordinary room environment on devices without floating-point
    // render targets. The baked track wall needs only an ordinary texture.
    if (renderer.extensions.has('EXT_color_buffer_float')) {
        const generator = new THREE.PMREMGenerator(renderer);
        try {
            const local = generator.fromScene(scene, 0, .06, 160, {
                position: new THREE.Vector3(.36, -1.25, -1.25),
            });
            buffers.push(local);
            scene.environment = local.texture;
            scene.environmentIntensity = .82;
        } finally {
            generator.dispose();
        }
    }

    // A tight crop high on the sign cannot see the platform floor.
    camera.updateMatrixWorld();
    const frustum = new THREE.Frustum().setFromProjectionMatrix(
        new THREE.Matrix4().multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse),
    );
    if (!frustum.intersectsBox(new THREE.Box3().setFromObject(floor))) return;

    // One reflected camera for the entire frame, even on tiled 8K exports.
    // Mip filtering softens the reflection and the brick normals break it
    // up at the joints. The mirror does not need full output resolution.
    const height = Math.min(768, Math.round(1024 / camera.aspect));
    const mirror = new THREE.WebGLRenderTarget(Math.round(height * camera.aspect), height, {
        generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter,
    });
    buffers.push(mirror);
    const below = camera.clone();
    const direction = camera.getWorldDirection(new THREE.Vector3());
    direction.y *= -1;
    below.position.y = 2 * floor.position.y - camera.position.y;
    below.up.set(0, -1, 0);
    below.lookAt(direction.add(below.position));
    const hidden = scene.children.filter(mesh => mesh.position.y <= floor.position.y);
    for (const mesh of hidden) mesh.visible = false;
    renderer.setRenderTarget(mirror);
    renderer.render(scene, below);
    renderer.setRenderTarget(null);
    for (const mesh of hidden) mesh.visible = true;

    const projection = new THREE.Matrix4().multiplyMatrices(below.projectionMatrix, below.matrixWorldInverse);
    floor.material.onBeforeCompile = shader => {
        shader.uniforms.mirrorProjection = { value: projection };
        shader.uniforms.mirrorMap = { value: mirror.texture };
        shader.vertexShader = 'uniform mat4 mirrorProjection; varying vec4 reflected;\n' + shader.vertexShader.replace(
            '#include <project_vertex>',
            '#include <project_vertex>\n reflected = mirrorProjection * modelMatrix * vec4(transformed, 1.0);',
        );
        shader.fragmentShader = 'uniform sampler2D mirrorMap; varying vec4 reflected;\n' + shader.fragmentShader.replace(
            '#include <opaque_fragment>',
            `vec2 mirrorUV = reflected.xy / reflected.w * 0.5 + 0.5;
            vec3 bounce = textureLod(mirrorMap, mirrorUV + normal.xy * 0.018, 3.4).rgb;
            outgoingLight += bounce * clamp((diffuseColor.r - 0.03) * 2.75, 0.0, 0.40);
            #include <opaque_fragment>`,
        );
    };
    floor.material.needsUpdate = true;
}
