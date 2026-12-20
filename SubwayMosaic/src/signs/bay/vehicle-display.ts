import * as THREE from 'three';
import { lampCoverage } from '../bart/bart-display-surface.ts';
import { bartMatrix } from '../bart/bart-displays.ts';
import type { BaySign } from './bay-art.ts';
import { siemensLayout } from '../muni/muni-lrv.ts';
import { box, place, texture, type ScenePlate } from '../../rendering/scene-parts.ts';

function amberGrid(sign: BaySign, plate: ScenePlate) {
    if (sign.style === 'bart-vehicle') {
        const matrix = bartMatrix(sign);
        return { ...matrix, levels: lampCoverage(matrix) };
    }
    const { amber, header, test, inset } = siemensLayout(sign);
    const rows = test ? 36 : 24;
    const pitch = 96 / rows;
    const width = plate.width - amber - inset;
    const columns = Math.round(width / pitch);
    // Siemens fits its destination and emblem to a variable-width matrix.
    // Reject neutral reflections by measuring amber above the blue channel.
    const grid = document.createElement('canvas');
    grid.width = columns;
    grid.height = rows;
    const ctx = grid.getContext('2d')!;
    ctx.imageSmoothingQuality = 'high';
    const { canvas } = plate;
    const scale = canvas.width / plate.width;
    ctx.drawImage(canvas, amber * scale, (header + 9) * scale, width * scale, 96 * scale, 0, 0, columns, rows);
    const dots = ctx.getImageData(0, 0, columns, rows).data;
    const levels = new Float32Array(rows * columns);
    for (let i = 0; i < levels.length; i++) levels[i] = THREE.MathUtils.clamp((dots[i * 4] - dots[i * 4 + 2] - 21) / 67, 0, 1);
    return { x: amber, y: header + 9, columns, rows, pitch: width / columns, route: '', levels };
}

function diodes(scene: THREE.Scene, sign: BaySign, plate: ScenePlate) {
    const { x, y, columns, rows, pitch, route, levels } = amberGrid(sign, plate);
    const lens = new THREE.CircleGeometry(pitch * .00415, 10);
    const points = lens.getAttribute('position');
    points.setZ(0, pitch * .002);
    const colors = new THREE.BufferAttribute(new Float32Array(points.count * 3), 3);
    for (let i = 0; i < points.count; i++) colors.setXYZ(i, 1, i ? .32 : 1, i ? .14 : 1);
    lens.setAttribute('color', colors);
    const lamps = new THREE.InstancedMesh(lens, new THREE.MeshBasicMaterial({ vertexColors: true }), levels.length);
    const at = new THREE.Matrix4();
    const color = new THREE.Color();
    const tile = new THREE.Color(route || '#ffffff').multiplyScalar(2.6);
    let power = 0;
    let center = 0;
    for (let i = 0; i < levels.length; i++) {
        const col = i % columns;
        const px = (x - plate.width / 2 + (col + .5) * pitch) / 100;
        const py = (plate.height / 2 - y - (Math.floor(i / columns) + .5) * (route ? pitch : 96 / rows)) / 100;
        lamps.setMatrixAt(i, at.makeTranslation(px, py, .006));
        const level = levels[i];
        power += level;
        center += px * level;
        color.setRGB(.012 + 3.3 * level, .012 + 1.32 * level, .014 + .33 * level);
        lamps.setColorAt(i, route && col < rows ? tile : color);
    }
    scene.add(lamps);
    const glow = new THREE.PointLight(0xff9422, power * .00033, 2.5);
    glow.position.set(power ? center / power : 0, (plate.height / 2 - y - rows * pitch / 2) / 100, .22);
    scene.add(glow);
    if (route) {
        const badge = new THREE.PointLight(route, .119, 1.8);
        badge.position.set((x + rows * pitch / 2 - plate.width / 2) / 100, 0, .22);
        scene.add(badge);
    }
}

export function display(scene: THREE.Scene, sign: BaySign, plate: ScenePlate, thumbnail: boolean, wall: boolean) {
    const w = plate.width / 100;
    const h = plate.height / 100;
    const cloth = sign.style === 'pcc' || sign.style === 'boeing';
    const led = sign.style === 'bart-vehicle' || sign.style === 'siemens';
    const rim = new THREE.MeshStandardMaterial({ color: 0x171a1c, metalness: .39, roughness: .48 });
    const nickel = new THREE.MeshStandardMaterial({ color: 0x817b70, metalness: .87, roughness: .35 });
    // The front display and its lamps share the cab glass. A second
    // chrome rim across that pane looks like an external sign box.
    const behindGlass = wall && (sign.style === 'boeing' || sign.option === 'Front' || sign.option === 'Test car');
    if (sign.style !== 'pcc' && !behindGlass) {
        box(scene, rim, [w + .064, h + .064, .15], [0, 0, -.08], .031);
        for (const side of [-1, 1]) {
            box(scene, rim, [w + .035, .035, .078], [0, side * (h / 2 + .012), .023], .009);
            box(scene, nickel, [w - .03, .009, .011], [0, side * (h / 2 + .018), .062]);
            for (const end of [-1, 1]) {
                const pin = new THREE.CylinderGeometry(.015, .016, .016, 6);
                place(scene, pin, nickel, [end * (w / 2 - .08), side * h / 2, .061]).rotation.x = Math.PI / 2;
            }
        }
    } else if (!behindGlass) {
        const seal = new THREE.Shape();
        const radius = .4;
        const a = w / 2, b = h / 2;
        seal.moveTo(-a, -b + radius);
        seal.quadraticCurveTo(-a, -b, -a + radius, -b);
        seal.lineTo(a - radius, -b);
        seal.quadraticCurveTo(a, -b, a, -b + radius);
        seal.lineTo(a, b - radius);
        seal.quadraticCurveTo(a, b, a - radius, b);
        seal.lineTo(-a + radius, b);
        seal.quadraticCurveTo(-a, b, -a, b - radius);
        seal.closePath();
        const casing = new THREE.ExtrudeGeometry(seal, { depth: .28, bevelThickness: .14, bevelSize: .047, bevelSegments: 4 });
        place(scene, casing, rim, [0, 0, -.429]);
    }

    // The roll follows the curvature of the drums as it disappears under
    // the seal. Preserve the two-dimensional cuts in the front projection.
    const face = new THREE.PlaneGeometry(w, h, 1, cloth ? 32 : 1);
    if (cloth) {
        const points = face.getAttribute('position');
        for (let i = 0; i < points.count; i++) points.setZ(i, .041 * (1 - (2 * points.getY(i) / h) ** 8));
        face.computeVertexNormals();
    }
    const map = texture(plate.canvas);
    const material = new THREE.MeshStandardMaterial({
        map, color: cloth ? 0x80817e : 0x302e2a, roughness: cloth ? .86 : .72, metalness: .17,
        emissiveMap: map, emissive: 0xffffff, emissiveIntensity: cloth ? .88 : led ? .95 : 1.11,
        alphaTest: .48,
    });
    place(scene, face, material, [0, 0, 0]);
    if (led && !thumbnail) diodes(scene, sign, plate);
    if (sign.style.startsWith('breda') && sign.option === 'Front') {
        const hot = !sign.lighting || sign.lighting === 'station' || sign.lighting === 'night';
        const bezel = new THREE.TorusGeometry(.18, .013, 8, 36);
        for (const side of [-1, 1]) {
            const x = side * (w / 2 - .26);
            for (const y of [-.39, .39]) place(scene, bezel, nickel, [x, y, .011]);
            const marker = new THREE.PointLight(0xff1705, hot ? .14 : .018, 1.34);
            marker.position.set(x, .39, .22);
            scene.add(marker);
        }
    }
}
