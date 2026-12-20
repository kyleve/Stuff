import * as THREE from 'three';
import { lampCoverage } from './bart-display-surface.ts';
import { bartMatrix } from './bart-displays.ts';
import type { BaySign } from '../bay/bay-art.ts';
import { random } from '../../rendering/geometry.ts';

// Point lights cause one lighting calculation per pixel per lamp, even on
// the opposite end of the platform. Keep each visible diode but group the
// power that reaches the canopy into six horizontal banks.
export function lampBanks(mask: Float32Array, columns: number) {
    const banks = Array.from({ length: 6 }, () => ({ power: 0, x: 0, y: 0 }));
    for (let i = 0; i < mask.length; i++) {
        const x = i % columns;
        const bank = banks[Math.floor(x * banks.length / columns)];
        const power = mask[i];
        bank.power += power;
        bank.x += (x + .5) * power;
        bank.y += (Math.floor(i / columns) + .5) * power;
    }
    // A changing light count recompiles the shaders as the user types.
    // Keep empty banks at zero intensity and avoid dividing by zero.
    for (const bank of banks) {
        if (!bank.power) continue;
        bank.x /= bank.power;
        bank.y /= bank.power;
    }
    return banks;
}

function bloom() {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 128;
    const ctx = canvas.getContext('2d')!;
    const gradient = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
    gradient.addColorStop(0, '#ff6d57');
    gradient.addColorStop(.1, '#ff111745');
    gradient.addColorStop(.25, '#ff01191a');
    gradient.addColorStop(.57, '#f5001707');
    gradient.addColorStop(1, '#d0000e00');
    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, 128, 128);
    const map = new THREE.CanvasTexture(canvas);
    map.colorSpace = THREE.SRGBColorSpace;
    return new THREE.MeshBasicMaterial({
        map, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    });
}

export function arrivalLamps(scene: THREE.Scene, sign: BaySign) {
    const matrix = bartMatrix(sign);
    const mask = lampCoverage(matrix);
    // One artwork unit equals .01 scene units. Keep coordinates on the
    // same grid as the 2D export and the editable SVG.
    const pitch = matrix.pitch / 100;
    const left = (matrix.x - 250) / 100, top = (91 - matrix.y) / 100;
    const at = new THREE.Matrix4();
    const lens = new THREE.CircleGeometry(.43 * pitch, 10);
    // Raise the center of each lens and shade the rim with tinted epoxy.
    const vertices = lens.getAttribute('position');
    vertices.setZ(0, pitch * .25);
    const colors = new THREE.BufferAttribute(new Float32Array(vertices.count * 3), 3);
    for (let i = 0; i < vertices.count; i++) colors.setXYZ(i, 1, i ? .024 : 1, i ? .018 : .82);
    lens.setAttribute('color', colors);
    const diodes = new THREE.InstancedMesh(lens, new THREE.MeshBasicMaterial({ vertexColors: true }), mask.length);
    // Neighboring halos add together. Limit their reach to three LED spacings
    // so the gaps in small letters stay dark even at night.
    const haloDiameter = pitch * 6;
    const halos = new THREE.InstancedMesh(new THREE.PlaneGeometry(haloDiameter, haloDiameter), bloom(), mask.length);
    const brightness = sign.lighting === 'night' ? 1.25 : sign.lighting === 'daylight' ? .65 : 1;
    const color = new THREE.Color();
    const roll = random(832);
    let lit = 0;
    for (let i = 0; i < mask.length; i++) {
        const x = left + (i % matrix.columns + .5) * pitch;
        const y = top - (Math.floor(i / matrix.columns) + .5) * pitch;
        const amount = mask[i] * (.85 + roll() * .15);
        diodes.setMatrixAt(i, at.makeTranslation(x, y, -.005));
        diodes.setColorAt(i, color.setRGB(.044 + amount * 3, .006 + amount * .74, .012 + amount * .39));
        if (!amount) continue;
        halos.setMatrixAt(lit, at.makeTranslation(x, y, .006));
        halos.setColorAt(lit++, color.setScalar(amount * brightness));
    }
    halos.count = lit;
    scene.add(diodes, halos);
    for (const bank of lampBanks(mask, matrix.columns)) {
        const lamp = new THREE.PointLight(0xff1121, bank.power * .0052 * brightness, 3.2);
        lamp.position.set(left + bank.x * pitch, top - bank.y * pitch, .21);
        scene.add(lamp);
    }
}
