import * as THREE from 'three';
import { lampCoverage } from '../bart/bart-display-surface.ts';
import { bartMatrix } from '../bart/bart-displays.ts';
import { colorBanks, lampBanks } from './lamp-banks.ts';
import type { BaySign } from './bay-art.ts';
import { ledSpill } from './led-spill.ts';
import { blindMaterial } from '../muni/rollsign-light.ts';
import { siemensMatrix } from '../muni/siemens-matrix.ts';
import { box, place, texture, type ScenePlate } from '../../rendering/scene-parts.ts';

function amberGrid(sign: BaySign) {
    if (sign.style === 'bart-vehicle') {
        const matrix = bartMatrix(sign);
        return { ...matrix, levels: lampCoverage(matrix) };
    }
    return siemensMatrix(sign);
}

function diodes(scene: THREE.Scene, sign: BaySign, plate: ScenePlate, thumbnail: boolean) {
    const grid = amberGrid(sign);
    const { x, y, columns, rows, pitch, route, levels } = grid;
    const left = (x - plate.width / 2) / 100;
    const top = (plate.height / 2 - y) / 100;
    const spacing = pitch / 100;
    // On BART the square fills the entire grid height. Let its light
    // reach the surrounding bezel before the windshield catches it.
    const margin = route ? 3 : 0;
    const glass = new THREE.MeshBasicMaterial({
        map: texture(ledSpill(grid, sign.lighting, margin)),
        transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    });
    const width = columns * spacing, height = rows * spacing;
    const border = 2 * margin * spacing;
    place(scene, new THREE.PlaneGeometry(width + border, height + border), glass,
        [left + width / 2, top - height / 2, route ? .018 : .014]);
    if (thumbnail) return;
    const lens = new THREE.CircleGeometry(spacing * .415, 10);
    const points = lens.getAttribute('position');
    points.setZ(0, spacing * .2);
    const colors = new THREE.BufferAttribute(new Float32Array(points.count * 3), 3);
    for (let i = 0; i < points.count; i++) colors.setXYZ(i, 1, i ? .32 : 1, i ? .14 : 1);
    lens.setAttribute('color', colors);
    const lamps = new THREE.InstancedMesh(lens, new THREE.MeshBasicMaterial({ vertexColors: true }), levels.length);
    const at = new THREE.Matrix4();
    const color = new THREE.Color();
    const tile = route ? new THREE.Color(route).multiplyScalar(2).addScalar(sign.lighting === 'daylight' ? .035 : .27) : null;
    for (let i = 0; i < levels.length; i++) {
        const col = i % columns;
        const px = left + (col + .5) * spacing;
        const py = top - (Math.floor(i / columns) + .5) * spacing;
        lamps.setMatrixAt(i, at.makeTranslation(px, py, .006));
        const level = levels[i];
        if (route) color.setRGB(.004 + 3.5 * level, .006 + 1.58 * level, .008 + .57 * level);
        else color.setRGB(.012 + 3.3 * level, .012 + 1.32 * level, .014 + .33 * level);
        lamps.setColorAt(i, tile && col < rows ? tile : color);
    }
    scene.add(lamps);
    // The square has its own light. Only the destination contributes
    // amber light, so the brightest areas follow the words as they move.
    const powerPerLamp = route ? .00074 : .00033;
    for (const bank of lampBanks(levels, columns)) {
        const glow = new THREE.PointLight(0xff9422, bank.power * powerPerLamp, 2.5);
        glow.position.set(left + bank.x * spacing, top - bank.y * spacing, .22);
        scene.add(glow);
    }
    if (route) {
        const badge = new THREE.PointLight(route, .119, 1.8);
        badge.position.set(left + rows * spacing / 2, 0, .22);
        scene.add(badge);
    }
}

// Sample only the illuminated field. Keep the four marker lenses out of
// the estimate because the red markers have their own point lights.
function backlitGlass(scene: THREE.Scene, emission: HTMLCanvasElement, w: number, sign: BaySign) {
    const canvas = document.createElement('canvas');
    // Average a small grid explicitly. A single draw into six pixels can
    // sample just the gaps between letters on browsers without mipmaps.
    const columns = 96, rows = 16;
    canvas.width = columns;
    canvas.height = rows;
    const sample = canvas.getContext('2d')!;
    const inset = sign.option === 'Front' ? .52 : 0;
    const crop = emission.width * inset / w;
    sample.drawImage(emission, crop, 0, emission.width - crop * 2, emission.height, 0, 0, columns, rows);
    const { data } = sample.getImageData(0, 0, columns, rows);
    const inside = sign.option === 'Inside';
    for (const bank of colorBanks(data, columns)) {
        const color = new THREE.Color().setRGB(bank.red, bank.green, bank.blue);
        if (sign.style === 'breda') color.multiply(new THREE.Color(0xffab61));
        const lamp = new THREE.PointLight(color, inside ? .79 : .42, inside ? 3.7 : 2.35);
        lamp.position.set((w - 2 * inset) * (bank.x / columns - .5), inside ? -.38 : 0, inside ? .68 : .52);
        scene.add(lamp);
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
    const behindGlass = wall && (sign.style === 'bart-vehicle' || sign.style === 'boeing'
        || sign.option === 'Front' || sign.option === 'Test car');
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
    let material: THREE.Material;
    if (cloth && plate.emission) {
        material = blindMaterial(sign, map, texture(plate.emission));
    } else if (plate.emission) {
        material = new THREE.MeshLambertMaterial({
            map, color: 0xe0cec2, emissiveMap: texture(plate.emission),
            emissive: sign.option === 'Inside' ? 0xffdf69 : sign.style === 'breda' ? 0xffefc3 : 0xfffaf2,
            emissiveIntensity: 1.07,
        });
        if (!thumbnail) backlitGlass(scene, plate.emission, w, sign);
    } else {
        material = new THREE.MeshStandardMaterial({
            map, color: 0x302e2a, roughness: .72, metalness: .17, alphaTest: .48,
            emissiveMap: map, emissive: 0xffffff, emissiveIntensity: .95,
        });
    }
    place(scene, face, material, [0, 0, 0]);
    if (led) diodes(scene, sign, plate, thumbnail);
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
