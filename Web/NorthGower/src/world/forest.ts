import {
    Color, DoubleSide, Group, InstancedMesh, MeshLambertMaterial, Object3D, Vector3, type PerspectiveCamera, type Texture,
} from 'three';
import type { Elevation } from './elevation.ts';
import { Faces } from './geometry.ts';
import { randomAt } from './random.ts';
import { trees } from './neighbourhood.ts';
import { distance, type Point } from './roads.ts';
import type { Textures } from './textures.ts';

const up = new Vector3(0, 1, 0);

// A bough is two crossing sprays running from its branch to its tip. Real
// forks underneath keep both the canopy and its shadow volumetric from the road.
function bough(leaves: Faces, from: Vector3, to: Vector3, width: number, tint: Color, roll: number) {
    const axis = to.clone().sub(from).normalize();
    const side = axis.clone().cross(up).normalize().multiplyScalar(width / 2);
    for (const angle of [roll, roll + 1.37]) {
        const d = side.clone().applyAxisAngle(axis, angle);
        leaves.quad(from.clone().sub(d), from.clone().add(d), to.clone().add(d), to.clone().sub(d), tint, 1, 1, 0.61);
    }
}

function treeModel(evergreen: boolean, seed: number, far: boolean) {
    const random = randomAt({ x: seed + 9, z: 16 });
    const wood = new Faces(), leaves = new Faces();
    const bark = new Color(0xaca8a3);
    const lean = (random() - 0.5) * (evergreen ? 0.025 : 0.09);
    const axis = (y: number) => new Vector3(lean * y, y, 0);
    const branch = (a: number, r: number, h: number) => new Vector3(Math.cos(a) * r, h, Math.sin(a) * r);
    if (evergreen) {
        wood.beam(axis(-0.01), axis(0.96), 0.017, 0.003, bark, far ? 4 : 8, 5);
        const count = far ? 36 : 92;
        for (let i = 0; i < count; i++) {
            const t = i / count;
            const h = 0.142 + 0.791 * t + (random() - 0.5) * 0.058;
            const radius = (0.81 + random() * 0.34) * (0.187 - 0.155 * t);
            const a = i * 2.4 + random() * 0.7;
            const root = axis(h);
            const tip = root.clone().add(branch(a, radius, -0.084 + 0.13 * t + random() * 0.073));
            if (!far && i % 2 === 0) wood.beam(root, root.clone().lerp(tip, 0.76), 0.004, 0.0006, bark, 3);
            const tint = new Color().multiplyScalar(0.51 + t * 0.55 + random() * 0.48);
            bough(leaves, root, tip, radius * (far ? 1.58 : 1.14), tint, random() * Math.PI);
        }
    } else {
        const fork = axis(0.182 + random() * 0.136);
        wood.beam(axis(-0.01), axis(0.048), 0.03, 0.019, bark, far ? 5 : 9, 0.39);
        wood.beam(axis(0.048), fork, 0.019, 0.014, bark, far ? 5 : 9, 2);
        wood.beam(fork, axis(0.8), 0.016, 0.004, bark, far ? 4 : 7, 3);
        const count = far ? 8 : 14;
        for (let i = 0; i < count; i++) {
            const t = i / count;
            const a = i * 2.4 + random() * 0.6;
            const start = axis(fork.y + 0.43 * t);
            const r = (0.172 + random() * 0.122) * (1 - t ** 3 * 0.74);
            const elbow = start.clone().add(branch(a, r * 0.58, 0.06 + random() * 0.076));
            const end = start.clone().add(branch(a + random() * 0.4, r, 0.128 + random() * 0.073));
            wood.beam(start, elbow, 0.012 * (1 - t * 0.6), 0.007, bark, far ? 3 : 5);
            wood.beam(elbow, end, 0.007, 0.004, bark, far ? 3 : 4);
            for (let j = 0; j < (far ? 3 : 6); j++) {
                const angle = a + j * 2.4;
                const twig = end.clone().add(branch(angle, random() * 0.083, random() * 0.073 - 0.035));
                if (!far) wood.beam(elbow, twig, 0.0038, 0.0016, bark, 3);
                const size = (far ? 0.33 : 0.19) * (0.8 + random() * 0.38);
                const tint = new Color().multiplyScalar(0.62 + t * 0.48 + random() * 0.46);
                const tip = twig.clone().add(branch(angle, size * 0.76, size * (random() * 1.04 - 0.23)));
                bough(leaves, twig.clone().lerp(elbow, 0.45), tip, size * 1.27, tint, random() * Math.PI);
                if (!far) {
                    const tuft = end.clone().add(branch(angle, 0.069, 0.103 + random() * 0.081));
                    bough(leaves, end, tuft, size * 0.98, tint, random() * Math.PI);
                }
            }
        }
    }
    const foliage = leaves.geometry();
    const pos = foliage.getAttribute('position'), normal = foliage.getAttribute('normal');
    // Normals radiate from the crown. Using card normals makes each crossing
    // sheet flash light and dark as the player passes the same branch.
    const n = new Vector3();
    for (let i = 0; i < pos.count; i++) {
        n.set(pos.getX(i), evergreen ? 0.11 : pos.getY(i) - 0.429, pos.getZ(i)).normalize();
        normal.setXYZ(i, n.x, n.y, n.z);
    }
    return { wood: wood.geometry(), foliage };
}

function treeMaterial(texture: Texture, ground: { value: number }, foliage = false) {
    const mat = new MeshLambertMaterial({
        map: texture, vertexColors: true, side: DoubleSide, alphaTest: foliage ? 0.31 : 0,
    });
    mat.onBeforeCompile = shader => {
        // The overhead camera can pass through a canopy. Cut away the foreground
        // above the road, leaving shadows and branches beyond the car intact.
        shader.uniforms.groundLevel = ground;
        shader.fragmentShader = 'uniform float groundLevel;\n' + shader.fragmentShader.replace('#include <clipping_planes_fragment>', `
            #include <clipping_planes_fragment>
            float height = cameraPosition.y - groundLevel;
            if (height > 3.5 && vViewPosition.z < height * 1.36) discard;
        `);
        if (foliage) {
            shader.fragmentShader = shader.fragmentShader.replace('#include <normal_fragment_begin>',
                '#include <normal_fragment_begin>\nnormal *= faceDirection;');
        }
    };
    return mat;
}

const autumn = [0xffb756, 0xff702b, 0xf45123, 0xffc061, 0xfec447, 0xefa936];

export function forest(textures: Textures, elevation: Elevation) {
    const group = new Group();
    const floor = { value: 0 };
    const bark = treeMaterial(textures.bark, floor);
    const maple = treeMaterial(textures.maple, floor, true), fir = treeMaterial(textures.spruce, floor, true);
    const models = [false, true].flatMap(far => [0, 1, 2].map(seed => {
        const evergreen = seed === 2;
        const { wood, foliage } = treeModel(evergreen, seed, far);
        const count = trees.filter(t => t.evergreen === evergreen).length;
        const trunk = new InstancedMesh(wood, bark, count);
        const crown = new InstancedMesh(foliage, evergreen ? fir : maple, count);
        for (const mesh of [trunk, crown]) {
            mesh.castShadow = !far;
            mesh.receiveShadow = true;
            mesh.frustumCulled = false;
            group.add(mesh);
        }
        return { trunk, crown };
    }));
    const placements = trees.map(tree => {
        const random = randomAt(tree);
        const pose = new Object3D();
        pose.position.set(tree.x, elevation(tree), tree.z);
        pose.rotation.y = random() * Math.PI * 2;
        // A tall, narrow tree by a field should leave the road just as
        // open as its measured crown. The two models use different spans.
        const w = tree.radius / (tree.evergreen ? 0.193 : 0.396);
        pose.scale.set(w, tree.height, w);
        pose.updateMatrix();
        const color = new Color();
        if (tree.evergreen) color.setRGB(0.48, 0.58, 0.51).multiplyScalar(0.52 + random() * 0.66);
        else if (random() < 0.145) {
            color.setHex(autumn[Math.floor(random() * autumn.length)]).multiply(new Color(1.07, 0.92, 0.82));
        } else color.setRGB(0.36 + random() * 0.37, 0.42 + random() * 0.34, 0.64 + random() * 0.46);
        return { tree, matrix: pose.matrix, color, seed: tree.evergreen ? 2 : Math.floor(random() * 2) };
    });
    let last = { x: Infinity, z: Infinity };
    const facing = new Vector3();
    const direction = new Vector3();
    let lastAspect = 0;
    return {
        group,
        follow(p: Point, camera: PerspectiveCamera) {
            floor.value = elevation(p);
            camera.getWorldDirection(direction);
            direction.y = 0;
            direction.normalize();
            if (distance(last, p) < 12 && facing.dot(direction) > 0.988 && lastAspect === camera.aspect) return;
            last = { x: p.x, z: p.z };
            facing.copy(direction);
            lastAspect = camera.aspect;
            const halfAngle = Math.atan(Math.tan(camera.fov * Math.PI / 360) * camera.aspect);
            const cut = Math.cos(halfAngle + 0.52);
            for (const { trunk, crown } of models) trunk.count = crown.count = 0;
            for (const { tree, matrix, color, seed } of placements) {
                const x = tree.x - p.x, z = tree.z - p.z;
                const d = x * x + z * z;
                if (d > 423 ** 2) continue;
                // Keep every nearby tree for shadows and 360° reflections.
                // Distant rows behind the camera need no instances this frame.
                if (d > 102 ** 2 && x * facing.x + z * facing.z < Math.sqrt(d) * cut) continue;
                const { trunk, crown } = models[seed + (d < 103 ** 2 ? 0 : 3)];
                const i = trunk.count++;
                trunk.setMatrixAt(i, matrix);
                crown.setMatrixAt(i, matrix);
                crown.setColorAt(i, color);
                crown.count++;
            }
            for (const { trunk, crown } of models) {
                trunk.instanceMatrix.needsUpdate = crown.instanceMatrix.needsUpdate = true;
                if (crown.instanceColor) crown.instanceColor.needsUpdate = true;
            }
        },
    };
}
