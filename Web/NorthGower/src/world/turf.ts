import {
    DoubleSide, DynamicDrawUsage, Float32BufferAttribute, Frustum, Group, InstancedBufferAttribute,
    InstancedBufferGeometry, Matrix4, Mesh, MeshLambertMaterial, Sphere,
    type PerspectiveCamera, type Texture, type Vector2,
} from 'three';
import { crossingAt } from './bridges.ts';
import type { Elevation } from './elevation.ts';
import { updateInstances } from './geometry.ts';
import type { Seasons } from './seasons.ts';
import { viewLayer } from './layers.ts';
import { randomAt } from './random.ts';
import { nearPavement, type Point } from './roads.ts';
import type { Textures } from './textures.ts';
import roots from './turf.glsl?raw';
import { openWater } from './waterways.ts';

// The three passes add finer blades to the same patch. Each blade sinks
// into the turf before its square leaves the corresponding draw list.
const bands = [
    { radius: 23, shoots: 15 },
    { radius: 14, shoots: 38 },
    { radius: 7, shoots: 92 },
];

function blades(radius: number, shoots: number) {
    const grid = new InstancedBufferGeometry();
    const random = randomAt({ x: radius, z: shoots });
    const positions: number[] = [], normals: number[] = [], seed: number[] = [], indices: number[] = [];
    const curved = radius < 10;
    for (let i = 0; i < shoots; i++) {
        const x = random(), z = random();
        const angle = random() * Math.PI * 2;
        const range = (radius - 0.9) * (0.76 + 0.24 * random());
        for (let j = 0; j < 4; j++) {
            const turn = angle + j * 2.39;
            const u = Math.cos(turn), v = Math.sin(turn);
            const span = (0.0032 + 0.0038 * random()) * (0.72 + radius * 0.036);
            const height = 0.42 + 0.94 * random();
            const lean = 0.16 + 0.71 * random();
            const drift = random() * 0.045;
            const shade = random();
            // Bend the close blades at the knee. From farther back a
            // blade spans just a few pixels and a single triangle suffices.
            const vertex = (t: number, side: number) => {
                positions.push(-v * side * span, t, u * side * span);
                normals.push(u * lean, height, v * lean);
                seed.push(x + drift * u, z + drift * v, range, shade);
            };
            let base = positions.length / 3;
            vertex(0, -1);
            vertex(0, 1);
            if (curved) {
                vertex(0.61, -0.56);
                vertex(0.61, 0.56);
                indices.push(base, base + 2, base + 1, base + 1, base + 2, base + 3);
                base += 2;
            }
            vertex(1, 0);
            indices.push(base, base + 2, base + 1);
        }
    }
    grid.setIndex(indices);
    grid.setAttribute('position', new Float32BufferAttribute(positions, 3));
    grid.setAttribute('normal', new Float32BufferAttribute(normals, 3));
    grid.setAttribute('seed', new Float32BufferAttribute(seed, 4));
    // Each square metre uses a different offset into the blade pattern.
    // Its four terrain samples anchor every root in this instance.
    const capacity = (2 * radius + 2) ** 2;
    const attribute = () => new InstancedBufferAttribute(new Float32Array(capacity * 4), 4)
        .setUsage(DynamicDrawUsage);
    const tile = attribute(), heights = attribute();
    grid.setAttribute('tile', tile);
    grid.setAttribute('heights', heights);
    return { grid, tile, heights, radius };
}

// Only the view and wind change as we drive. Keep a sliding square of
// root samples, including the empty patches on pavement and open water.
function rootGrid(ground: Elevation, radius: number) {
    function sample(x: number, z: number) {
        const centre = { x: x + 0.5, z: z + 0.5 };
        // The shader still clips individual blades where a road cuts a cell.
        if (nearPavement(centre, -1) || crossingAt(centre) || openWater(centre)) return;
        const random = randomAt(centre);
        return {
            y: ground(centre), u: random(), v: random(),
            nw: ground({ x, z }), ne: ground({ x: x + 1, z }),
            sw: ground({ x, z: z + 1 }), se: ground({ x: x + 1, z: z + 1 }),
        };
    }
    const size = 2 * radius + 1;
    const wrap = (n: number) => (n % size + size) % size;
    const cells = new Array<Point & { roots: ReturnType<typeof sample> }>(size * size);
    return (x: number, z: number) => {
        const index = wrap(z) * size + wrap(x);
        let cell = cells[index];
        if (!cell || cell.x !== x || cell.z !== z) {
            cell = { x, z, roots: sample(x, z) };
            cells[index] = cell;
        }
        return cell.roots;
    };
}

interface Cover {
    texture: Texture;
    centre: Vector2;
    span: number;
}

export function turf(textures: Textures, ground: Elevation, near: Cover, fields: Texture, span: number, year: Seasons) {
    const group = new Group();
    const clock = { value: 0 };
    const material = new MeshLambertMaterial({ side: DoubleSide });
    material.onBeforeCompile = shader => {
        const { lawn, yards, patches, daylight } = textures;
        for (const [key, value] of Object.entries({
            lawn, yards, patches, daylight, fields, span, cover: near.texture, centre: near.centre, width: near.span,
        })) shader.uniforms[key] = { value };
        shader.uniforms.seconds = clock;
        Object.assign(shader.uniforms, year.uniforms);
        shader.vertexShader = roots + shader.vertexShader.replace('#include <begin_vertex>',
            'vec3 transformed = shoot();');
        shader.fragmentShader = 'varying vec4 blade;\n' + shader.fragmentShader
            .replace('#include <map_fragment>', 'diffuseColor.rgb = blade.rgb;')
            .replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\nnormal *= faceDirection;')
            .replace('#include <aomap_fragment>', 'reflectedLight.indirectDiffuse *= blade.a;');
    };

    const patches = bands.map(({ radius, shoots }) => {
        const patch = blades(radius, shoots);
        const mesh = new Mesh(patch.grid, material);
        mesh.receiveShadow = true;
        mesh.frustumCulled = false;
        mesh.layers.set(viewLayer);
        group.add(mesh);
        return patch;
    });
    const clip = new Frustum(), matrix = new Matrix4(), bound = new Sphere();
    const range = bands[0].radius;
    const rootsAt = rootGrid(ground, range);
    bound.radius = 1.12;
    return {
        group,
        follow(_p: Point, camera: PerspectiveCamera, seconds: number) {
            clock.value = seconds;
            camera.updateMatrixWorld();
            clip.setFromProjectionMatrix(matrix.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse));
            const eye = camera.position;
            for (const { grid } of patches) grid.instanceCount = 0;
            for (let x = Math.floor(eye.x) - range; x <= eye.x + range; x++) {
                for (let z = Math.floor(eye.z) - range; z <= eye.z + range; z++) {
                    const r = (x + 0.5 - eye.x) ** 2 + (z + 0.5 - eye.z) ** 2;
                    if (r > range ** 2) continue;
                    const roots = rootsAt(x, z);
                    if (!roots) continue;
                    bound.center.set(x + 0.5, roots.y + 0.09, z + 0.5);
                    if (!clip.intersectsSphere(bound)) continue;
                    const { u, v, nw, ne, sw, se } = roots;
                    for (const { grid, tile, heights, radius } of patches) {
                        if (r > radius ** 2) break;
                        const i = grid.instanceCount++;
                        tile.setXYZW(i, x, z, u, v);
                        heights.setXYZW(i, nw, ne, sw, se);
                    }
                }
            }
            for (const { tile, heights, grid } of patches) {
                updateInstances(tile, grid.instanceCount);
                updateInstances(heights, grid.instanceCount);
            }
        },
    };
}
