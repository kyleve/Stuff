import {
    Color, Group, InstancedMesh, Matrix4, Quaternion, Vector3, type BufferGeometry, type MeshDepthMaterial, type MeshLambertMaterial,
} from 'three';
import { bough } from './bough.ts';
import outlines from './data/limbs.json' with { type: 'json' };
import type { Elevation } from './elevation.ts';
import { Faces } from './geometry.ts';
import { trees } from './neighbourhood.ts';
import { spatialBlocks } from './tiles.ts';
import { randomAt } from './random.ts';
import { distance, type Point } from './roads.ts';

type Tree = typeof trees[number];
const vertical = new Vector3(0, 1, 0);
const origin = new Vector3();
const unit = 0.16;

// A leaf cluster forks in two directions. The third local axis follows
// the twig, so a single mesh can fan out along each measured branch.
const outward = new Vector3(0, 0, 1);
function sprays(evergreen: boolean) {
    const leaves = new Faces();
    const tip = new Vector3(0.037, 0.006, unit);
    const fork = new Vector3(-0.041, evergreen ? -0.036 : 0.046, 0.138);
    bough(leaves, origin, tip, 0.133, new Color(0xffffff), 0.16);
    bough(leaves, origin, fork, 0.128, new Color(0xeaeae6), 2.14);
    const geometry = leaves.geometry();
    const pos = geometry.getAttribute('position'), n = geometry.getAttribute('normal');
    const normal = new Vector3();
    for (let i = 0; i < n.count; i++) {
        normal.fromBufferAttribute(pos, i);
        normal.z = 0.16;
        normal.normalize();
        n.setXYZ(i, normal.x, normal.y, normal.z);
    }
    return geometry;
}

// The same instance transforms that align the leaf sprays with the
// measured crown also locate the exposed branchlets after leaf fall.
function twigs() {
    const wood = new Faces();
    const bark = new Color(2.72, 2.36, 1.36);
    const random = randomAt({ x: 0, z: 61 });
    function fork(start: Vector3, direction: Vector3, width: number, depth: number) {
        const end = start.clone().add(direction);
        wood.beam(start, end, width, width * 0.55, bark, 3);
        if (!depth) return;
        for (const side of [-1, 1]) {
            const lean = new Vector3(side * (0.52 + random() * 0.19), random() - 0.5, 0.14);
            lean.applyAxisAngle(outward, depth * 1.79).multiplyScalar(direction.length());
            const next = direction.clone().add(lean).multiplyScalar(0.58);
            fork(end, next, width * 0.55, depth - 1);
        }
    }
    fork(origin, new Vector3(0.006, -0.008, unit * 0.43), 0.0028, 3);
    return wood.geometry();
}

function stem(trunk: boolean) {
    const faces = new Faces();
    faces.beam(origin, vertical, 1, trunk ? 0.69 : 0.37, new Color(), trunk ? 9 : 4, trunk ? 3.6 : 2);
    return faces.geometry();
}

class Instances {
    readonly locations: { placement: Matrix4; colour: Color }[] = [];

    add(location: Vector3, turn: Quaternion, size: Vector3, colour: Color) {
        const placement = new Matrix4().compose(location, turn, size);
        this.locations.push({ placement, colour });
    }

    draw(group: Group, geometry: BufferGeometry, material: MeshLambertMaterial, shadow?: MeshDepthMaterial) {
        if (!this.locations.length) return;
        const mesh = new InstancedMesh(geometry, material, this.locations.length);
        this.locations.forEach(({ placement, colour }, i) => {
            mesh.setMatrixAt(i, placement);
            mesh.setColorAt(i, colour);
        });
        mesh.castShadow = mesh.receiveShadow = true;
        if (shadow) mesh.customDepthMaterial = shadow;
        group.add(mesh);
        return mesh;
    }
}

function branches() {
    return {
        trunks: new Instances(), limbs: new Instances(),
        needles: new Instances(), leaves: new Instances(),
    };
}

// Centres and half extents are stored in decimetres, from lowest to highest.
function clusters(row: number[]) {
    const result = [];
    for (let i = 3; i < row.length; i += 5) {
        result.push({
            x: row[i] / 10, y: row[i + 1] / 10, z: row[i + 2] / 10,
            radius: row[i + 3] / 10, halfHeight: row[i + 4] / 10,
        });
    }
    return result;
}

// Trunks stay at their mapped positions. The branches are inferred. Join
// a cluster to a lower fork along its bearing or, for a conifer, to the stem.
function grow(parts: ReturnType<typeof branches>, tree: Tree, elevation: Elevation, crown: number[]) {
    const y = elevation(tree);
    const random = randomAt(tree);
    const { height, evergreen } = tree;
    const foliage = clusters(crown);
    const diameter = crown[2];
    // The inventory and canopy survey can be years apart. At street level
    // a sapling diameter can leave a mature crown hanging on a thread.
    const trunk = diameter ? Math.max(diameter / 200, height * 0.008) : height * (evergreen ? 0.012 : 0.016);
    const colour = evergreen ? new Color(0.65, 0.81, 0.87) :
        new Color(0.29 + random() * 0.27, 0.48 + random() * 0.18, 0.91 + random() * 0.84);
    const wood = new Color(1.05, 1.44, 2.12).multiplyScalar(0.88 + random() * 0.68);
    function limb(a: Vector3, b: Vector3, r: number, main = false) {
        const axis = b.clone().sub(a);
        const length = axis.length();
        if (length < 0.01) return;
        const turn = new Quaternion().setFromUnitVectors(vertical, axis.normalize());
        const piece = main ? parts.trunks : parts.limbs;
        piece.add(a.clone().addScaledVector(axis, -0.29 * r), turn, new Vector3(r, length + 0.51 * r, r), wood);
    }
    const foot = new Vector3(tree.x, y, tree.z);
    const shoulder = foot.clone().addScaledVector(vertical, trunk * 1.52);
    limb(foot.clone().addScaledVector(vertical, -0.19), shoulder, trunk * 1.58, true);
    const roots = randomAt({ x: tree.z, z: tree.x });
    for (let i = 0; i < 7; i++) {
        const a = i * 2.4 + 0.61 * roots();
        const root = new Vector3(Math.cos(a), 0, Math.sin(a))
            .multiplyScalar(trunk * (1.44 + 2.61 * roots())).add(foot);
        root.y = elevation(root) - 0.48 * trunk;
        limb(shoulder, root, trunk * (0.27 + 0.48 * roots()));
    }
    const peak = foliage[foliage.length - 1];
    const axis = new Vector3(peak.x, 0, peak.z)
        .multiplyScalar(0.86 / height).clampLength(0, evergreen ? 0.066 : 0.144);
    const shaft = (h: number) => new Vector3(axis.x * h, h, axis.z * h).add(foot);
    const fork = Math.max(1.38, Math.min(foliage[0].y * 0.63, height * 0.26));
    const knee = shaft(fork * 0.56);
    knee.x += trunk * (roots() - 0.5) * 0.89;
    knee.z += trunk * (roots() - 0.5) * 0.89;
    limb(shoulder, knee, trunk * 1.19, true);
    limb(knee, shaft(fork), trunk, true);
    // Estimated height includes the foliage. End the wood at the last
    // attached branch so an offset crown never leaves a bare spike.
    function leader(top: number) {
        const middle = shaft(Math.min(height * 0.53, top));
        limb(shaft(fork), middle, trunk * 0.82, true);
        limb(middle, shaft(top), trunk * 0.56);
    }

    function spray(from: Vector3, to: Vector3, width: number, light: number) {
        const d = to.clone().sub(from);
        const size = new Vector3(width, width, d.length()).multiplyScalar(1 / unit);
        const turn = new Quaternion().setFromUnitVectors(outward, d.normalize());
        turn.multiply(new Quaternion().setFromAxisAngle(outward, random() * Math.PI * 2));
        const tint = colour.clone().multiplyScalar(light * (0.68 + 0.55 * random()));
        (evergreen ? parts.needles : parts.leaves).add(from, turn, size, tint);
    }

    if (evergreen) {
        // Branches on conifers attach along the full height of the leader.
        // Sample the returns first, then fill the gaps around the stem.
        for (const { x, y, z, radius: reach, halfHeight: lift } of foliage) {
            const heading = Math.atan2(z, x);
            for (let j = 0; j < 5; j++) {
                const yaw = heading + j * 2.4;
                const h = (j - 2 + 0.97 * random()) * 0.4;
                const radius = reach * (0.69 + random() * 0.39);
                const rise = Math.min(height, y + lift * h);
                const t = rise / height;
                const taper = 1.03 - 0.39 * t ** 6;
                const tip = new Vector3(x + radius * Math.cos(yaw), rise, z + radius * Math.sin(yaw)).add(foot);
                tip.lerp(shaft(rise), 1 - taper);
                const start = shaft(Math.min(height * 0.96, rise + reach * (0.86 - t)));
                const width = taper * Math.max(reach, lift) * (1.08 + random() * 0.57);
                spray(start, tip, width, 0.63 + 0.46 * t);
                if (j === 0) limb(start, tip.clone().lerp(start, 0.21), trunk * 0.18);
            }
        }
        const skirt = Math.max(0.76, Math.min(foliage[0].y - 0.91, height * 0.16));
        const whorls = 47;
        leader(height - (height - skirt) / whorls);
        for (let i = 0; i < whorls; i++) {
            const t = i / whorls, a = i * 2.4;
            const start = shaft(skirt + (height - skirt) * t);
            const radius = tree.radius * (0.71 + 0.41 * random()) * (1 - t * t * 0.91);
            const tip = new Vector3(radius * Math.cos(a), height * (t * 0.114 - 0.074),
                radius * Math.sin(a)).add(start);
            spray(start, tip, radius * 1.39, 0.64 + 0.62 * t);
        }
        return;
    }

    let top = fork;
    const forks: Vector3[] = [];
    for (const { x, y: rise, z, radius: half, halfHeight: tall } of foliage) {
        const centre = new Vector3(x, rise, z).add(foot);
        const horizontal = Math.hypot(x, z);
        const branchHeight = Math.max(fork, rise * (0.54 + 0.22 * random()));
        const junction = shaft(branchHeight);
        let parent = junction;
        for (const joint of forks) {
            if (joint.y < centre.y && joint.distanceToSquared(centre) < parent.distanceToSquared(centre)) parent = joint;
        }
        if (parent === junction) top = Math.max(top, branchHeight);
        const elbow = parent.clone().lerp(centre, 0.48 + 0.21 * random());
        elbow.y -= 0.17 * horizontal * random();
        const radius = trunk * (0.49 + 0.37 * random()) * (1 - 0.54 * rise / height);
        elbow.x += radius * 2.7 * (roots() - 0.5);
        elbow.z += radius * 2.7 * (roots() - 0.5);
        limb(parent, elbow, radius);
        limb(elbow, centre, radius * 0.55);
        forks.push(elbow);

        const phase = random() * Math.PI * 2;
        const depth = 0.47 + 0.54 * rise / height;
        for (let j = 0; j < 7; j++) {
            const a = phase + j * 2.4;
            const h = (j - 3.29 + random() * 0.93) / 3.8;
            const span = half * (0.67 + random() * 0.68) * Math.sqrt(1 - h * h);
            const target = centre.clone().add(new Vector3(Math.cos(a) * span, tall * h, Math.sin(a) * span));
            const start = elbow.clone().lerp(centre, (j === 0 ? 0 : 0.69) * random());
            const twig = start.clone().lerp(target, 0.22);
            if (j % 3 === 0) limb(start, twig, radius * 0.23);
            const width = (0.84 + 0.46 * random()) * (j % 3 ? 1 : 0.71) * Math.max(half, tall);
            spray(j % 3 === 0 ? twig : start, target, width, depth + h * 0.21);
        }
    }
    leader(top);
}

interface Leaves {
    material: MeshLambertMaterial;
    depth: MeshDepthMaterial;
}

export function localCanopies(elevation: Elevation, bark: MeshLambertMaterial, maple: Leaves, fir: Leaves) {
    const group = new Group();
    const sites = new Map(outlines.map(row => [row[0] + ',' + row[1], row]));
    const owners = new Map<Tree, Group>();
    const trunk = stem(true), limb = stem(false);
    const conifer = sprays(true), broad = sprays(false), bare = twigs();
    const fitted = trees.flatMap(tree => {
        const { x, z } = tree;
        const outline = sites.get(x + ',' + z);
        return outline ? [{ x, z, tree, outline }] : [];
    });
    const blocks = spatialBlocks(fitted, 68).map(block => {
        const cell = new Group();
        cell.visible = false;
        for (const { tree } of block.items) owners.set(tree, cell);
        let tips: ReturnType<Instances['draw']>;
        return { ...block, cell, tips };
    });

    function assemble(items: typeof fitted) {
        const batch = branches();
        for (const { tree, outline } of items) grow(batch, tree, elevation, outline);
        return batch;
    }

    return {
        group,
        models: { trunk, limb, conifer, broad, bare, bark, maple: maple.material, fir: fir.material },
        *blocks() {
            for (const { x, z, items } of blocks) yield { x, z, items, batch: assemble(items) };
        },
        covers(tree: Tree) { return owners.get(tree)?.visible ?? false; },
        follow(p: Point, winter: boolean) {
            for (const block of blocks) {
                const d = distance(block, p);
                const { cell } = block;
                cell.visible = d < 168;
                if (cell.visible && !cell.parent) {
                    const batch = assemble(block.items);
                    batch.trunks.draw(cell, trunk, bark);
                    batch.limbs.draw(cell, limb, bark);
                    block.tips = batch.leaves.draw(cell, broad, maple.material, maple.depth);
                    batch.needles.draw(cell, conifer, fir.material, fir.depth);
                    group.add(cell);
                }
                const tips = block.tips;
                const geometry = winter ? bare : broad;
                if (tips && tips.geometry !== geometry) {
                    tips.geometry = geometry;
                    tips.boundingSphere = null;
                    tips.material = winter ? bark : maple.material;
                    tips.customDepthMaterial = winter ? undefined : maple.depth;
                }
                // Keep a block across small reversals at the threshold.
                // Only instance buffers belong to this cell. Its bark,
                // leaf geometry and shadow materials are shared by all trees.
                if (cell.parent && d > 236) {
                    for (const mesh of cell.children) if (mesh instanceof InstancedMesh) mesh.dispose();
                    block.tips = undefined;
                    cell.clear();
                    group.remove(cell);
                }
            }
        },
    };
}
