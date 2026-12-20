import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { random } from './geometry.ts';
import type { BaySign } from './bay-art.ts';

const settings = {
    station:  { sky: 0xb8ced9, sun: 0xffcfad, lamps: 0xffe3c7, ambient: 0.14, key: 0.36, power: 23 },
    daylight: { sky: 0xc3dfff, sun: 0xfff6db, lamps: 0xf1f7ff, ambient: 0.38, key: 1.02, power: 14 },
    sunset:   { sky: 0xc2b2c9, sun: 0xff9c54, lamps: 0xffddac, ambient: 0.21, key: 1.65, power: 17 },
    night:    { sky: 0x7c9cd7, sun: 0xc8dfff, lamps: 0xe6ebff, ambient: 0.06, key: 0.11, power: 8 },
    studio:   { sky: 0xf2f6ff, sun: 0xffffff, lamps: 0xffffff, ambient: 0.49, key: 0.94, power: 18 },
};

type Point = [number, number, number];

function place<G extends THREE.BufferGeometry, M extends THREE.Material>(scene: THREE.Scene, geometry: G, material: M, x: number, y: number, z: number) {
    const mesh = new THREE.Mesh(geometry, material);
    mesh.position.set(x, y, z);
    scene.add(mesh);
    return mesh;
}

function box(scene: THREE.Scene, material: THREE.Material, size: Point, center: Point, radius = 0) {
    const shape = radius ? new RoundedBoxGeometry(...size, 2, radius) : new THREE.BoxGeometry(...size);
    return place(scene, shape, material, ...center);
}

// Keep the slats, grilles and rows of clamps to one draw call per row.
function row(scene: THREE.Scene, material: THREE.Material, size: Point, start: Point, pitch: number, count: number) {
    const mesh = new THREE.InstancedMesh(new THREE.BoxGeometry(...size), material, count);
    const [x, y, z] = start;
    const matrix = new THREE.Matrix4();
    for (let i = 0; i < count; i++) mesh.setMatrixAt(i, matrix.makeTranslation(x + i * pitch, y, z));
    scene.add(mesh);
}

// A repeating bay of the Powell platform. Bake small contact shadows and
// mottling into the color map so long strips don't need a large shadow map.
function surface(kind: 'wall' | 'floor' | 'ceiling' | 'column' | 'beam') {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 512;
    const ctx = canvas.getContext('2d')!;
    const roll = random(1972);
    function shade(vertical: boolean, stops: [number, string][]) {
        const ramp = ctx.createLinearGradient(0, 0, vertical ? 0 : 512, vertical ? 512 : 0);
        for (const [offset, color] of stops) ramp.addColorStop(offset, color);
        ctx.fillStyle = ramp;
        ctx.fillRect(0, 0, 512, 512);
    }
    if (kind === 'column') {
        const reflections = ['#444650', '#d8c29f', '#867352', '#362722', '#b0cad2', '#494340',
            '#e7ccc2', '#6c6465', '#302b2a', '#856f5b', '#eff3ee', '#3b332b', '#444650'];
        shade(false, reflections.map((c, i) => [i / (reflections.length - 1), c]));
        shade(true, [[0, '#0e0d0ec9'], [0.1, '#28150a00'], [0.48, '#c7844826'], [0.99, '#30222287'], [1, '#070405c0']]);
    } else if (kind === 'ceiling') {
        shade(false, [[0, '#433a31'], [0.06, '#a38b72'], [0.23, '#cabbab'],
            [0.78, '#cec2ad'], [0.94, '#a88f72'], [1, '#433a31']]);
        for (let y = 0; y < 512; y += 128) {
            ctx.fillStyle = '#211f1b9d';
            ctx.fillRect(0, y, 512, 1.1);
            ctx.fillStyle = '#fffbe95a';
            ctx.fillRect(0, y + 1, 512, 0.7);
        }
    } else if (kind === 'beam') {
        shade(false, [[0, '#88684b'], [0.03, '#b89573'], [0.09, '#dac4a7'], [0.9, '#e6cdba'], [1, '#88684b']]);
    } else if (kind === 'wall') {
        ctx.fillStyle = '#c6bda2';
        ctx.fillRect(0, 0, 512, 512);
        ctx.fillStyle = '#c14116';
        ctx.fillRect(0, 0, 512, 126);
        for (const y of [0, 126, 226, 466]) {
            ctx.fillStyle = '#1b130c77';
            ctx.fillRect(0, y, 512, 1.5);
            ctx.fillStyle = '#fff7df6b';
            ctx.fillRect(0, y + 1.5, 512, 1);
        }
        for (const x of [0, 256]) {
            ctx.fillStyle = '#2b170f88';
            ctx.fillRect(x, 0, 1.6, 512);
            ctx.fillStyle = '#fffad961';
            ctx.fillRect(x + 1.6, 0, 1.1, 512);
        }
        for (const y of [0, 24, 100, 126]) {
            const shadow = ctx.createLinearGradient(0, y, 0, y + (y === 0 ? 20 : 14));
            shadow.addColorStop(0, '#180d05c0');
            shadow.addColorStop(1, '#25100100');
            ctx.fillStyle = shadow;
            ctx.fillRect(0, y, 512, 20);
        }
        for (let i = 0; i < 480; i++) {
            ctx.fillStyle = '#3a2f1b0a';
            ctx.fillRect(roll() * 512, i % 2 ? 32 : 106, roll() * 3, 5 + roll() ** 4 * 36);
        }
        const dirt = ctx.createLinearGradient(0, 278, 0, 466);
        dirt.addColorStop(0, '#38220d00');
        dirt.addColorStop(1, '#38220d84');
        ctx.fillStyle = dirt;
        ctx.fillRect(0, 278, 512, 188);
        ctx.fillStyle = '#0f0b0b';
        ctx.fillRect(0, 466, 512, 46);
    } else {
        ctx.fillStyle = '#4c332b';
        ctx.fillRect(0, 0, 512, 512);
        for (let y = 0; y < 16; y++) {
            for (let x = 0; x < 8; x++) {
                ctx.fillStyle = new THREE.Color('#ad623e').multiplyScalar(0.72 + roll() * 0.38).getStyle();
                const left = x * 64 + (y % 2) * 32;
                ctx.fillRect(left, y * 32, 62, 30);
                if (left + 62 > 512) ctx.fillRect(left - 512, y * 32, 62, 30);
            }
        }
    }
    if (kind !== 'floor') {
        for (let i = 0; i < 8000; i++) {
            ctx.fillStyle = i % 2 ? '#e2d6c005' : '#2e23230b';
            ctx.fillRect(roll() * 512, roll() * 512, 1 + roll() ** 3 * 11, 0.4 + roll() ** 2 * 12);
        }
    }
    const pixels = ctx.getImageData(0, 0, 512, 512);
    for (let i = 0; i < pixels.data.length; i += 4) {
        const grain = (roll() + roll() - 1) * 14;
        for (let channel = i; channel < i + 3; channel++) pixels.data[channel] += grain;
    }
    ctx.putImageData(pixels, 0, 0);
    const texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
    if (kind === 'ceiling') texture.repeat.set(44, 2.5);
    if (kind === 'beam') texture.repeat.set(44, 0.3);
    if (kind === 'wall') texture.repeat.set(48, 1);
    if (kind === 'floor') texture.repeat.set(21, 5);
    texture.anisotropy = 4;
    return texture;
}

// Repeat the edited station name on the wall without baking it into the lighting.
function wallLabel(lines: string[], width: number, height: number, stripe: boolean) {
    const canvas = document.createElement('canvas');
    canvas.width = 768;
    canvas.height = Math.round(768 * height / width);
    const ctx = canvas.getContext('2d')!;
    if (stripe) {
        ctx.fillStyle = '#bf421e';
        ctx.fillRect(0, 0, canvas.width, canvas.height);
    }
    const step = canvas.height / lines.length;
    ctx.fillStyle = stripe ? '#fffdf4' : '#26201f';
    ctx.textAlign = stripe ? 'center' : 'left';
    ctx.font = '700 ' + step * .86 + 'px Frutiger, Helvetica, Arial, sans-serif';
    lines.forEach((line, i) => ctx.fillText(line, stripe ? 384 : 18, (i + .8) * step, 726));
    const map = new THREE.CanvasTexture(canvas);
    map.colorSpace = THREE.SRGBColorSpace;
    map.anisotropy = 4;
    return new THREE.MeshStandardMaterial({ map, roughness: .6, transparent: !stripe });
}

function stationDetails(scene: THREE.Scene, sign: BaySign, black: THREE.Material, steel: THREE.Material) {
    const name = sign.name.trim();
    const width = Math.min(6.4, Math.max(2.44, name.length * .34));
    const plaque = wallLabel([name], width, .65, true);
    const words = name === 'Powell' ? ['Powell', 'Street'] : name.split(/\s+/);
    const lines = words.length <= 3 ? words : [name];
    const eye = wallLabel([...lines, 'Station'], 2.35, 1.46, false);
    for (const x of [-19.8, -3.8, 12.2, 28.2]) {
        box(scene, black, [width + .05, .68, .04], [x, .53, -9.46]);
        place(scene, new THREE.PlaneGeometry(width, .65), plaque, x, .53, -9.43);
        place(scene, new THREE.PlaneGeometry(2.35, 1.46), eye, x + 9.65, -2.74, -9.47);
    }
    for (const x of [-5.3, 5.2, 14.2]) {
        place(scene, new THREE.CylinderGeometry(.18, .18, .26, 28), steel, x, 1.196, -1.46);
        place(scene, new THREE.SphereGeometry(.169, 18, 12), black, x, 1.075, -1.46);
    }
    row(scene, black, [.8, .025, .58], [-35, -5.485, -2.554], 3.8, 21);
    const light = sign.lighting ?? 'station';
    const intensity = settings[light].power;
    const fixtures = [
        [-4.6, 1.12, .7, 0xffbd8c, .44], [8.85, .48, -1.8, 0x9affd6, .52],
        [16.5, .81, -4, 0xffead0, .8], [-2, -2.5, .85, 0xff924d, .27],
        [5, -2.4, .21, 0xf4ffce, .23], [11, -2.55, 1.5, 0x82ffd6, .46],
    ];
    for (const [x, y, z, color, strength] of fixtures) {
        const lamp = new THREE.PointLight(light === 'station' ? color : settings[light].lamps, intensity * strength, 12);
        lamp.position.set(x, y, z);
        scene.add(lamp);
    }
}

// The track wall sits well behind the lightbox. The ceiling beams, column
// and slats move at different speeds relative to it as the camera turns.
function platform(scene: THREE.Scene, sign: BaySign, bake?: THREE.Texture) {
    const lighting = sign.lighting ?? 'station';
    const detailed = sign.view !== '3d';
    const across = sign.view === 'across';
    const preset = settings[lighting];
    const black = new THREE.MeshStandardMaterial({ color: 0x17100e, roughness: 0.61 });
    const concrete = new THREE.MeshStandardMaterial({ color: 0xe8c4a8, map: surface('beam'), roughness: 0.92 });
    const steel = new THREE.MeshStandardMaterial({ color: 0xbdbab1, roughness: 0.33, metalness: 0.89 });
    const conduit = new THREE.MeshStandardMaterial({ color: 0x39302c, metalness: 0.7, roughness: 0.37 });
    const wall = new THREE.MeshStandardMaterial({
        map: surface('wall'), roughness: detailed ? .53 : .43, envMapIntensity: .36,
        lightMap: bake ?? null, lightMapIntensity: lighting === 'night' ? .43 : lighting === 'studio' ? .85 : 2.1,
    });
    const brick = surface('floor');
    const floor = new THREE.MeshStandardMaterial({
        map: brick, bumpMap: brick, bumpScale: 0.02, roughness: 0.24, envMapIntensity: 0.86, metalness: 0.17,
    });
    if (detailed) {
        brick.repeat.set(25, across ? 3.25 : 5.85);
        floor.color.set(0xc1a78d);
        floor.bumpScale = .064;
        floor.metalness = .03;
    }
    scene.background = new THREE.Color(0x131110);
    // At 12:1 with the full margin the rightmost ray travels almost
    // parallel to the track wall. Continue the platform to its intersection.
    const span = 384;
    place(scene, new THREE.PlaneGeometry(span, 8), wall, 0, -2.5, -9.5);
    for (const y of [1.125, -0.063]) {
        const pipe = new THREE.CylinderGeometry(0.064, 0.064, span, 12);
        place(scene, pipe, conduit, 0, y, -9.41).rotation.z = Math.PI / 2;
        row(scene, black, [0.085, 0.2, 0.19], [-190.5, y, -9.4], 3, 128);
    }
    box(scene, black, [span, 0.25, 6.8], [0, 1.83, -6.3]);
    const slats = new THREE.MeshStandardMaterial({ color: 0x735039, metalness: 0.32, roughness: 0.88 });
    row(scene, slats, [0.166, 0.18, 6.65], [-span / 2, 1.59, -6.23], 0.209, Math.ceil(span / 0.209));
    const ceiling = new THREE.MeshStandardMaterial({ map: surface('ceiling'), roughness: 0.92 });
    box(scene, ceiling, [396, 0.3, 22.5], [0, 2.15, 8.25]);
    box(scene, concrete, [span, 0.68, 1.68], [0, 1.68, -2.19]);
    const tie = new THREE.MeshStandardMaterial({ color: 0x87684b, roughness: 0.93 });
    row(scene, tie, [0.72, 0.69, 22], [-184.5, 1.66, 8], 9, 43);
    const cableDuct = new THREE.CylinderGeometry(0.018, 0.018, span, 8);
    place(scene, cableDuct, conduit, 0, 1.964, -0.75).rotation.z = Math.PI / 2;
    row(scene, steel, [0.06, 0.07, 0.095], [-190, 1.96, -0.75], 1.5, 255);
    const bulbs = new THREE.MeshBasicMaterial({ color: 0xfffcf8 });
    for (const x of [-4.9, 2.1, 9.1]) {
        const tube = new THREE.PointLight(preset.lamps, preset.power * (bake ? .32 : 1), 9);
        tube.position.set(x, 1.16, -6.65);
        scene.add(tube);
    }
    for (const side of [-1, 1]) {
        const mixed = detailed && lighting === 'station';
        const tint = mixed ? (side > 0 ? 0xb0ffed : 0xffbc90) : (side > 0 ? preset.sky : preset.lamps);
        const lamp = new THREE.PointLight(tint, preset.power * (mixed && side < 0 ? .74 : .42), 18.5);
        const x = side > 0 ? 5.71 : -2.99;
        lamp.position.set(x, 1.5, -0.75);
        place(scene, new THREE.CylinderGeometry(0.04, 0.04, 0.16, 10), conduit, x, 1.92, -0.75);
        place(scene, new THREE.CylinderGeometry(0.065, 0.18, 0.12, 20), steel, x, 1.81, -0.75);
        place(scene, new THREE.SphereGeometry(0.16, 20, 8, 0, 2 * Math.PI, Math.PI / 2, Math.PI / 2), bulbs, x, 1.755, -0.75);
        scene.add(lamp);
    }
    const depth = across ? 8 : 23;
    const platformFloor = place(scene, new THREE.PlaneGeometry(96, depth), floor, 0, -5.52, depth / 2 - 2.85);
    platformFloor.rotation.x = -Math.PI / 2;
    // A feathered contact shadow still reads on a phone wallpaper, where
    // a conventional shadow map would have to cover a much larger area.
    const ring = new THREE.RingGeometry(0.46, 1.16, 36);
    const colors = new THREE.BufferAttribute(new Float32Array(ring.getAttribute('position').count * 4), 4);
    for (let i = 0; i < colors.count; i++) colors.setW(i, i < colors.count / 2 ? 0.66 : 0);
    ring.setAttribute('color', colors);
    const sleeve = new THREE.MeshStandardMaterial({
        map: surface('column'), roughness: detailed ? .39 : .29, metalness: detailed ? .58 : .42,
    });
    const shadow = new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, depthWrite: false });
    const columns = detailed ? [-16.51, -7.51, 1.49, 10.49, 19.49, 28.49, 37.49] : [1.49];
    for (const x of columns) {
        place(scene, new THREE.CylinderGeometry(.49, .49, 6.85, 48), sleeve, x, -2.1, -1.94);
        place(scene, new THREE.CylinderGeometry(.52, .52, .056, 48), black, x, 1.31, -1.94);
        place(scene, ring, shadow, x, -5.496, -1.94).rotation.x = -Math.PI / 2;
    }
    const curb = new THREE.MeshStandardMaterial({ color: 0xffbc2a, emissive: 0x704100, roughness: 0.67 });
    box(scene, curb, [96, 0.09, 0.59], [0, -5.55, -2.555]);
    box(scene, black, [96, 0.95, 0.16], [0, -6.04, -2.81]);
    box(scene, black, [96, 0.22, 7], [0, -6.57, -6.15]);
    for (const z of [-8.1, -4.8]) box(scene, steel, [96, 0.16, 0.15], [0, -6.41, z]);
    if (detailed) {
        stationDetails(scene, sign, black, steel);
        box(scene, black, [span, .23, .02], [0, 1.6, -9.52]);
        // At panoramic aspect ratios the edge rays can point back along
        // the platform. Close the concourse where the floor and ceiling end.
        const map = surface('wall');
        map.repeat.x = 7;
        const end = new THREE.MeshStandardMaterial({ map, color: 0x907966, roughness: .88 });
        for (const side of [-1, 1]) {
            place(scene, new THREE.PlaneGeometry(29, 8.7), end, side * 46, -2.28, 4.95).rotation.y = -side * Math.PI / 2;
        }
        place(scene, new THREE.PlaneGeometry(92, 8.7), end, 0, -2.28, 19.42).rotation.y = Math.PI;
    }
    if (across) {
        box(scene, curb, [96, .09, .59], [0, -5.55, 4.85]);
        box(scene, black, [96, .95, .16], [0, -6.04, 5.11]);
        box(scene, black, [96, .22, 7], [0, -6.57, 8.65]);
        for (const z of [7.1, 10.1]) box(scene, steel, [96, .16, .15], [0, -6.41, z]);
        row(scene, conduit, [.46, .14, 4.8], [-48, -6.48, 8.6], 1.24, 78);
        box(scene, concrete, [96, .6, 8], [0, -5.82, 16]);
    }
    return platformFloor;
}

export function buildLightbox(scene: THREE.Scene, face: THREE.Texture, sign: BaySign, wall: boolean, bake?: THREE.Texture) {
    const lighting = sign.lighting ?? 'station';
    const preset = settings[lighting];
    scene.environmentIntensity = preset.ambient;
    const sky = new THREE.HemisphereLight(preset.sky, 0xb7987f, preset.ambient);
    const key = new THREE.DirectionalLight(preset.sun, bake && lighting === 'station' ? .12 : preset.key);
    key.position.set(-5, lighting === 'sunset' ? 0.7 : 4, 3);
    scene.add(sky, key);

    // All options share a 656 × 108 plate. The physical rim overlaps the
    // existing printed border only, leaving the four exit symbols intact.
    const powder = new THREE.MeshStandardMaterial({ color: 0x222327, roughness: 0.47, metalness: 0.51 });
    const joint = new THREE.MeshStandardMaterial({ color: 0x0a0a0c, roughness: 0.79 });
    const chrome = new THREE.MeshStandardMaterial({ color: 0x838384, roughness: 0.35, metalness: 0.91 });
    box(scene, powder, [6.6, 1.12, 0.35], [0, 0, -0.205], 0.023);
    box(scene, joint, [6.59, 1.11, 0.04], [0, 0, -0.026], 0.012);
    const diffuser = new THREE.MeshStandardMaterial({
        color: 0x515156, map: face, emissive: 0xf3f8ff, emissiveMap: face,
        emissiveIntensity: lighting === 'daylight' ? 0.73 : sign.view === '3d' ? .94 : 1.06, roughness: 0.38, envMapIntensity: 0.29,
    });
    place(scene, new THREE.PlaneGeometry(6.56, 1.08), diffuser, 0, 0, 0);
    for (const side of [-1, 1]) {
        box(scene, powder, [6.6, 0.076, 0.09], [0, side * 0.522, -0.02], 0.006);
        box(scene, powder, [0.068, 0.984, 0.09], [side * 3.266, 0, -0.02], 0.006);
        row(scene, joint, [0.018, 0.009, 0.15], [side * 2.7 - 0.32, -0.56, -0.21], 0.038, 18);
        for (const y of [-0.52, 0.52]) {
            const screw = new THREE.CylinderGeometry(0.011, 0.011, 0.008, 6);
            place(scene, screw, chrome, side * 3.23, y, 0.025).rotation.x = Math.PI / 2;
        }
    }
    if (!wall) return;
    const floor = platform(scene, sign, bake);
    for (const side of [-1, 1]) {
        const x = side * 1.78;
        box(scene, powder, [0.26, 0.095, 0.22], [x, 0.603, -0.18], 0.013);
        box(scene, powder, [0.25, 0.2, 0.26], [x, 1.92, -0.18], 0.016);
        place(scene, new THREE.CylinderGeometry(0.03, 0.03, 1.24, 12), powder, x, 1.23, -0.18);
        const cable = new THREE.CatmullRomCurve3([
            new THREE.Vector3(x + side * 0.135, 0.55, -0.19), new THREE.Vector3(x + side * 0.1, 0.78, -0.19),
            new THREE.Vector3(x, 0.86, -0.19), new THREE.Vector3(x, 1.31, -0.19),
        ]);
        place(scene, new THREE.TubeGeometry(cable, 12, 0.019, 7, false), joint, 0, 0, 0);
    }
    return floor;
}
