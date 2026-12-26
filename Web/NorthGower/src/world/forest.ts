import {
    Color, DoubleSide, Group, InstancedMesh, MeshDepthMaterial, MeshLambertMaterial, Object3D, RGBADepthPacking,
    Vector3, type PerspectiveCamera, type Texture, type WebGLProgramParametersWithUniforms,
} from 'three';
import { bough } from './bough.ts';
import { localCanopies } from './canopies.ts';
import type { Elevation } from './elevation.ts';
import type { Seasons } from './seasons.ts';
import { Faces, updateInstances } from './geometry.ts';
import { randomAt } from './random.ts';
import { trees } from './neighbourhood.ts';
import { distance, type Point } from './roads.ts';
import type { Textures } from './textures.ts';
import { treeRange } from './woodland.ts';

function treeModel(evergreen: boolean, seed: number, far: boolean) {
    const random = randomAt({ x: seed + 9, z: 16 });
    const wood = new Faces(), leaves = new Faces();
    const bark = new Color(0.87, 1.12, 1.65);
    const lean = (random() - 0.5) * (evergreen ? 0.044 : 0.105);
    const axis = (y: number) => new Vector3(lean * y, y, 0);
    const branch = (a: number, r: number, h: number) => new Vector3(Math.cos(a) * r, h, Math.sin(a) * r);
    if (evergreen) {
        wood.beam(axis(-0.01), axis(0.96), 0.017, 0.003, bark, far ? 4 : 8, 5);
        const skirt = 0.057 + random() * 0.092;
        const count = far ? 40 : 96;
        for (let i = 0; i < count; i++) {
            const t = i / count;
            const h = skirt + (0.964 - skirt) * t + (random() - 0.5) * 0.049;
            const radius = (0.66 + random() * 0.62) * (0.187 - 0.152 * t ** 1.3);
            const a = i * 2.4 + random() * 0.7;
            const root = axis(h);
            const tip = root.clone().add(branch(a, radius, -0.074 + 0.128 * t + random() * 0.065));
            if (!far && i % 2 === 0) wood.beam(root, root.clone().lerp(tip, 0.76), 0.004, 0.0006, bark, 3);
            const tint = new Color().multiplyScalar(0.69 + t * 0.53 + random() * 0.68);
            bough(leaves, root, tip, radius * (far ? 1.58 : 1.14), tint, random() * Math.PI);
        }
    } else {
        const fork = axis(0.099 + random() * 0.18);
        wood.beam(axis(-0.01), axis(0.048), 0.03, 0.019, bark, far ? 5 : 9, 0.39);
        wood.beam(axis(0.048), fork, 0.019, 0.014, bark, far ? 5 : 9, 2);
        wood.beam(fork, axis(0.8), 0.016, 0.004, bark, far ? 4 : 7, 3);
        const count = far ? 9 : 15;
        for (let i = 0; i < count; i++) {
            const t = i / count;
            const a = i * 2.4 + random() * 0.6;
            const start = axis(fork.y + 0.43 * t);
            const r = (0.11 + random() * 0.233) * (1 - t ** 3 * 0.64);
            const elbow = start.clone().add(branch(a, r * 0.58, 0.06 + random() * 0.076));
            const end = start.clone().add(branch(a + random() * 0.46, r, 0.10 + random() * 0.138));
            wood.beam(start, elbow, 0.012 * (1 - t * 0.6), 0.007, bark, far ? 3 : 5);
            wood.beam(elbow, end, 0.007, 0.004, bark, far ? 3 : 4);
            for (let j = 0; j < (far ? 3 : 7); j++) {
                const angle = a + j * 2.4;
                const twig = end.clone().add(branch(angle, random() * 0.094, random() * 0.105 - 0.042));
                if (!far) wood.beam(elbow, twig, 0.0038, 0.0016, bark, 3);
                const size = (far ? 0.278 : 0.157) * (0.73 + random() * 0.56);
                const tint = new Color().multiplyScalar(0.51 + t * 0.38 + random() * 0.68);
                const tip = twig.clone().add(branch(angle, size * 0.76, size * (random() * 1.04 - 0.23)));
                bough(leaves, twig.clone().lerp(elbow, 0.45), tip, size * 1.09, tint, random() * Math.PI);
                if (!far) {
                    const tuft = end.clone().add(branch(angle, 0.092, 0.079 + random() * 0.113));
                    bough(leaves, end, tuft, size * 0.98, tint, random() * Math.PI);
                }
            }
        }
    }
    if (!far) {
        // Low forks and a flared collar break up the outline where a
        // circular trunk would otherwise meet the bank in a hard line.
        const scale = evergreen ? 0.66 : 1;
        for (let i = 0; i < 7; i++) {
            const radius = scale * (0.045 + 0.033 * random());
            const root = branch(2.4 * i, radius, -0.009);
            wood.beam(axis(0.034), root, scale * 0.016, 0.002, bark, 4, 0.28);
        }
    }
    const foliage = leaves.geometry();
    const pos = foliage.getAttribute('position'), normal = foliage.getAttribute('normal');
    // Normals radiate from the crown. Using card normals makes each crossing
    // sheet flash light and dark as the player passes the same branch.
    const n = new Vector3();
    for (let i = 0; i < pos.count; i++) {
        const height = pos.getY(i);
        const angle = evergreen ? 0.089 : height - 0.43;
        n.set(pos.getX(i) - lean * height, angle, pos.getZ(i)).normalize();
        normal.setXYZ(i, n.x, n.y, n.z);
    }
    return { wood: wood.geometry(), foliage };
}

// Share the branch displacement with the sun's depth pass. Otherwise a
// moving leaf can slip in and out of its own stationary shadow.
function sway(shader: WebGLProgramParametersWithUniforms, seconds: { value: number }) {
    shader.uniforms.seconds = seconds;
    shader.vertexShader = 'uniform float seconds;\n' + shader.vertexShader.replace('#include <begin_vertex>', `
        #include <begin_vertex>
        float branch = position.y * 8.0 + position.x * 4.0;
        float gust = 2.13 * seconds + dot(instanceMatrix[3].xz, vec2(0.13, 0.16));
        transformed.x += uv.y * 0.0034 * (sin(gust + branch) + 0.54 * sin(gust * 2.13 - branch));
        transformed.z += uv.y * 0.0021 * sin(gust * 1.51 + 2.47 * branch);
    `);
}

function treeMaterial(texture: Texture, focus: { value: Vector3 }, breeze?: { value: number }) {
    const mat = new MeshLambertMaterial({
        map: texture, vertexColors: true, side: DoubleSide, alphaTest: breeze ? 0.38 : 0, alphaToCoverage: !!breeze,
    });
    mat.onBeforeCompile = shader => {
        // Only clear the sight line to the vehicle. The R68's high chase
        // camera can see roadside trees well behind the train's midpoint.
        shader.uniforms.focus = focus;
        shader.fragmentShader = 'uniform vec3 focus;\n' + shader.fragmentShader.replace('#include <map_fragment>', `
            #include <map_fragment>
            vec3 target = -(viewMatrix * vec4(focus, 1.0)).xyz;
            if (vViewPosition.z < target.z - 0.54) {
                vec2 gap = vViewPosition.xy - target.xy * (vViewPosition.z / target.z);
                #ifdef USE_ALPHATEST
                    // Inside a crown, a hard circle cuts leaves in half. Let the
                    // unlit leaf pattern break up the edge as the camera moves.
                    float edge = mix(2.5, 2.1, smoothstep(0.09, 0.29, diffuseColor.g));
                    diffuseColor.a *= smoothstep(edge, edge + 0.2, length(gap));
                #else
                    if (dot(gap, gap) < 2.4 * 2.4) discard;
                #endif
            }
        `);
        if (breeze) {
            sway(shader, breeze);
            shader.fragmentShader = shader.fragmentShader.replace('#include <normal_fragment_begin>',
                `#include <normal_fragment_begin>
                normal = normalize(normal * faceDirection + viewMatrix[1].xyz * 0.27);`).replace('#include <aomap_fragment>', `
                #if NUM_SUN_LIGHTS > 0
                    // Backlit foliage passes a little warm sunlight through
                    // the thin edges even when its crown faces away.
                    vec3 sun = directLight.direction;
                    float through = pow(max(0.0, -dot(sun, normalize(vViewPosition))), 5.0);
                    float rim = max(0.0, -dot(normal, sun));
                    vec3 scatter = diffuseColor.rgb * vec3(1.13, 1.0, 0.67);
                    reflectedLight.indirectDiffuse += scatter * (0.073 + 0.064 * through) *
                        min(vec3(1.0), sunLights[0].color * 0.29);
                    reflectedLight.directDiffuse += scatter * directLight.color * RECIPROCAL_PI *
                        (0.076 + 0.24 * rim + through * (0.23 + 0.59 * rim));
                #endif
            `);
        }
    };
    return mat;
}

// Each entry uses the same measured crown diameter. Different fork
// heights and branch lengths let the sky show through in different places.
const broadleafModels = 5;
const variants = broadleafModels + 2;

export function forest(textures: Textures, elevation: Elevation, year: Seasons) {
    const group = new Group();
    const focus = { value: new Vector3() };
    const breeze = { value: 0 };
    const bark = treeMaterial(textures.bark, focus);
    bark.normalMap = textures.barkNormal;
    bark.normalScale.setScalar(0.66);
    function leaves(map: Texture) {
        const material = treeMaterial(map, focus, breeze);
        const depth = new MeshDepthMaterial({ depthPacking: RGBADepthPacking });
        depth.onBeforeCompile = shader => sway(shader, breeze);
        return { material, depth };
    }
    const maple = leaves(textures.maple), fir = leaves(textures.spruce);
    year.decorate(maple.material, 'maple');
    year.decorate(fir.material, 'fir');
    const canopy = localCanopies(elevation, bark, maple, fir);
    const placements = trees.map(tree => {
        const random = randomAt(tree);
        const pose = new Object3D();
        pose.position.set(tree.x, elevation(tree), tree.z);
        pose.rotation.y = random() * Math.PI * 2;
        // A tall, narrow tree by a field should leave the road just as
        // open as its measured crown. The two models use different spans.
        const w = tree.radius / (tree.evergreen ? 0.193 : 0.396);
        pose.scale.set(w, tree.height, w * (0.82 + random() * 0.35));
        pose.updateMatrix();
        const color = new Color();
        if (tree.evergreen) color.setRGB(0.56, 0.70, 0.73).multiplyScalar(0.52 + random() * 0.65);
        else if (random() < 0.027) color.setRGB(0.75, 0.17, 0.39);
        else {
            const warmth = random();
            color.setRGB(0.21 + warmth * 0.19, 0.46 + warmth * 0.14, 0.79 + random() * 0.68)
                .multiplyScalar(0.56 + random() * 0.60);
        }
        const seed = tree.evergreen ? broadleafModels + Math.floor(random() * 2) : Math.floor(random() * broadleafModels);
        return { tree, matrix: pose.matrix, color, seed };
    });
    const models = [false, true].flatMap(far => Array.from({ length: variants }, (_, seed) => {
        const evergreen = seed >= broadleafModels;
        const { wood, foliage } = treeModel(evergreen, seed, far);
        const count = placements.filter(p => p.seed === seed).length;
        const trunk = new InstancedMesh(wood, bark, count);
        const leaf = evergreen ? fir : maple;
        const crown = new InstancedMesh(foliage, leaf.material, count);
        crown.customDepthMaterial = leaf.depth;
        for (const mesh of [trunk, crown]) {
            mesh.castShadow = !far;
            mesh.receiveShadow = true;
            mesh.frustumCulled = false;
            group.add(mesh);
        }
        return { trunk, crown };
    }));
    group.add(canopy.group);
    let last = { x: Infinity, z: Infinity };
    const facing = new Vector3();
    const direction = new Vector3();
    let lastAspect = 0, bare = false;
    return {
        group, models, placements, canopy,
        follow(p: Point, camera: PerspectiveCamera, seconds: number) {
            const winter = year.uniforms.winter.value;
            breeze.value = seconds;
            focus.value.set(p.x, elevation(p) + 0.61, p.z);
            camera.getWorldDirection(direction);
            direction.y = 0;
            direction.normalize();
            if (distance(last, p) < 12 && facing.dot(direction) > 0.988 && lastAspect === camera.aspect && bare === winter) return;
            bare = winter;
            maple.material.visible = maple.depth.visible = !winter;
            last = { x: p.x, z: p.z };
            facing.copy(direction);
            lastAspect = camera.aspect;
            const halfAngle = Math.atan(Math.tan(camera.fov * Math.PI / 360) * camera.aspect);
            const cut = Math.cos(halfAngle + 0.52);
            for (const { trunk, crown } of models) trunk.count = crown.count = 0;
            canopy.follow(p, winter);
            for (const { tree, matrix, color, seed } of placements) {
                const x = tree.x - p.x, z = tree.z - p.z;
                const d = x * x + z * z;
                if (d > treeRange ** 2 || canopy.covers(tree)) continue;
                // Keep every nearby tree for shadows and 360° reflections.
                // Distant rows behind the camera need no instances this frame.
                if (d > 102 ** 2 && x * facing.x + z * facing.z < Math.sqrt(d) * cut) continue;
                const { trunk, crown } = models[seed + (d < 93 ** 2 ? 0 : variants)];
                const i = trunk.count++;
                trunk.setMatrixAt(i, matrix);
                crown.setMatrixAt(i, matrix);
                crown.setColorAt(i, color);
                crown.count++;
            }
            for (const { trunk, crown } of models) {
                updateInstances(trunk.instanceMatrix, trunk.count);
                updateInstances(crown.instanceMatrix, crown.count);
                if (crown.instanceColor) updateInstances(crown.instanceColor, crown.count);
            }
        },
    };
}
