import * as THREE from 'three';
import { random } from '../../rendering/geometry.ts';
import { coating, contactShadow } from './mta-surface.ts';
import { box, place, texture, type ScenePlate } from '../../rendering/scene-parts.ts';
import type { TransitSign } from '../signs.ts';

// The façades across the street and the tree line beyond the tracks are
// out of focus. Repeat the block horizontally beyond the camera's usual crop.
function distance(scene: THREE.Scene, sign: TransitSign, ground: number, thumbnail: boolean) {
    const roll = random(657);
    const park = sign.kind === 'station';
    const night = sign.lighting === 'night';
    const warm = sign.lighting === 'sunset';
    const sky = night ? '#14192b' : warm ? '#ffcb92' : '#d9e7f3';
    const tint = warm ? 0xffc686 : sign.lighting === 'daylight' ? 0xffffff : 0xd5d5cf;
    scene.background = new THREE.Color(sky).multiply(new THREE.Color(tint));
    const canvas = document.createElement('canvas');
    canvas.width = 2048;
    canvas.height = 1024;
    const ctx = canvas.getContext('2d')!;
    const horizon = ctx.createLinearGradient(0, 140, 0, 845);
    horizon.addColorStop(0, sky);
    horizon.addColorStop(1, night ? '#494452' : warm ? '#fc9359' : '#fff6ea');
    ctx.fillStyle = horizon;
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    for (let x = 0; x < 2048; x += 256) {
        const y = Math.floor(park ? 64 + roll() * 480 : 636 + roll() * 185);
        ctx.fillStyle = night ? '#232129' : ['#bdb19e', '#7f6f57', '#827265', '#aca599'][Math.floor(roll() * 4)];
        ctx.fillRect(x, y, 256, 1024 - y);
        for (let row = y; row < 1024; row += 92) {
            ctx.fillStyle = '#1d191660';
            ctx.fillRect(x, row, 256, 8);
            for (let i = 0; i < 4; i++) {
                const left = x + 64 * i + 13;
                ctx.fillStyle = night ? roll() < .27 ? '#f6c36e' : '#141417' : roll() < .5 ? '#445159' : '#242c30';
                ctx.fillRect(left, row + 21, 36, 57);
                ctx.fillStyle = '#f6edde5e';
                ctx.fillRect(left, row + 49, 36, 4);
                ctx.fillRect(left - 5, row + 78, 46, 4);
            }
        }
    }
    const leaf = park ? ['#1c3518', '#33411d', '#697637', '#a2a237'] : ['#432319', '#7b4523', '#884523', '#c48b34'];
    for (let i = 0; i < 14; i++) {
        const x = 64 + roll() * 1920;
        const y = 295 + roll() * 615;
        const radius = i < 6 ? 178 : 123;
        ctx.fillStyle = night ? '#13141b' : '#463428';
        ctx.fillRect(x - 9, y, 18, 1024 - y);
        for (let branch = 0; branch < 11; branch++) {
            ctx.beginPath();
            ctx.moveTo(x, y + radius);
            ctx.lineTo(x + (roll() - .5) * 1.8 * radius, y - roll() * radius);
            ctx.strokeStyle = night ? '#100f12' : '#322116';
            ctx.lineWidth = 4 + roll() * 5;
            ctx.stroke();
        }
        for (let j = 0; j < 96; j++) {
            const angle = roll() * 2 * Math.PI;
            const offset = radius * roll() ** .6;
            const u = x + Math.cos(angle) * offset, v = y + Math.sin(angle) * offset;
            const color = Math.min(3, Math.floor(roll() * 2 + 1 - Math.sin(angle)));
            ctx.fillStyle = night ? '#0e141c' : leaf[color];
            ctx.beginPath();
            ctx.arc(u, v, 6 + roll() * 21, 0, Math.PI * 2);
            ctx.fill();
            for (let k = 0; k < 22; k++) {
                ctx.fillStyle = night ? '#11151b' : leaf[roll() < .6 ? color : Math.floor(roll() * 4)];
                ctx.fillRect(u + (roll() - .5) * 63, v + (roll() - .5) * 63, roll() * 14, 5 + roll() * 11);
            }
        }
    }
    // Some WebKit versions ignore the canvas blur filter. Downsample in
    // powers of two and let the GPU interpolate between the softened texels.
    const lens = document.createElement('canvas');
    lens.width = thumbnail ? 256 : 512;
    lens.height = lens.width / 2;
    for (let width = canvas.width / 2; width >= lens.width; width /= 2) {
        ctx.drawImage(canvas, 0, 0, 2 * width, width, 0, 0, width, width / 2);
    }
    const soft = lens.getContext('2d')!;
    soft.drawImage(canvas, 0, 0);
    let samples = 1;
    for (const x of [-.75, .75]) for (const y of [-.75, .75]) {
        soft.globalAlpha = 1 / ++samples;
        soft.drawImage(canvas, 0, 0, lens.width, lens.height, x, y, lens.width, lens.height);
    }
    const map = texture(lens);
    map.wrapS = THREE.RepeatWrapping;
    map.repeat.x = 9;
    place(scene, new THREE.PlaneGeometry(432, 24), new THREE.MeshBasicMaterial({ map, color: tint }), [0, ground + 12, -19]);
}

function entrance(scene: THREE.Scene, span: number, top: number, wear: number, night: boolean) {
    const iron = coating(0x296965, 5, 1, .25);
    const trim = new THREE.MeshStandardMaterial({ color: 0x143932, roughness: .5, metalness: .46 });
    const dark = new THREE.MeshStandardMaterial({ color: 0x141817, roughness: .47 });
    const rail = Math.max(7.6, span + 1.85);
    const matrix = new THREE.Matrix4();
    const count = Math.floor(rail / .374);
    const bars = new THREE.InstancedMesh(new THREE.BoxGeometry(.079, top * 2, .087), iron, count);
    for (let i = 0; i < count; i++) bars.setMatrixAt(i, matrix.makeTranslation(rail * ((i + .5) / count - .5), 0, -.117));
    scene.add(bars);
    const spikes = new THREE.InstancedMesh(new THREE.ConeGeometry(.031, .058, 4), trim, count * 4);
    for (let i = 0; i < spikes.count; i++) spikes.setMatrixAt(i, matrix.makeTranslation(
        rail * ((i + .5) / spikes.count - .5), top + .215, -.061,
    ));
    scene.add(spikes);
    const roll = random(621);
    const rust = new THREE.MeshStandardMaterial({ color: 0x9a4631, metalness: .22, roughness: .7 });
    const chips = new THREE.InstancedMesh(new THREE.PlaneGeometry(.03, .015), rust, Math.ceil(wear * 175 * rail));
    for (let i = 0; i < chips.count; i++) {
        const x = (roll() - .5) * rail;
        const y = (i % 2 ? -1 : 1) * (top + .12 + .046 * roll() ** 3);
        chips.setMatrixAt(i, matrix.makeScale(roll() * 2, roll() * 1.5, 1).setPosition(x, y, .082));
    }
    scene.add(chips);
    const globe = new THREE.SphereGeometry(.216, 32, 16);
    const green = new THREE.MeshStandardMaterial({ color: 0x05a65a, emissive: night ? 0x008445 : 0x002107, roughness: .2 });
    const glass = new THREE.MeshStandardMaterial({ color: 0xedefdd, emissive: night ? 0xffe694 : 0x35260d, roughness: .33 });
    for (const side of [-1, 1]) {
        box(scene, iron, [.063, 2 * top, .146], [(span / 2 + .03) * side, 0, -.031], .009);
        box(scene, iron, [rail, .178, .227], [0, side * (top + .09), -.05], .012);
        box(scene, trim, [rail, .044, .244], [0, side * (top + .044), -.05], .008);
        box(scene, iron, [rail, .065, .26], [0, side * (top + .14), -.05], .01);
        const x = side * rail / 2;
        box(scene, iron, [.23, top * 2 + 1.4, .25], [x, .18, -.058], .02);
        for (const y of [top + .861, top + .675, -top - .35]) box(scene, trim, [.316, .077, .32], [x, y, -.056], .014);
        place(scene, globe, glass, [x, top + 1.13, -.056]);
        const hemisphere = new THREE.SphereGeometry(.219, 32, 10, 0, Math.PI * 2, 0, Math.PI / 2);
        place(scene, hemisphere, green, [x, top + 1.13, -.056]);
    }
    box(scene, iron, [rail, .34, .156], [0, -top - .285, -.052]);
    box(scene, dark, [rail + .45, .212, .53], [0, -top - .532, -.06], .012);
}

// A glazed stair enclosure, like the one behind the New Rochelle sign.
// Leave the suburban tree line visible through the smoked upper panes.
function footbridge(scene: THREE.Scene, ground: number, night: boolean) {
    const posts = coating(0x214440, 1, 6, .21);
    const metal = new THREE.MeshStandardMaterial({ color: 0xabadac, metalness: .68, roughness: .31 });
    const glass = new THREE.MeshStandardMaterial({
        color: 0x79a5bd, transparent: true, depthWrite: false, opacity: .29, roughness: .15,
    });
    const stair = new THREE.MeshStandardMaterial({ color: 0x474641, metalness: .23, roughness: .68 });
    const stairs = new THREE.InstancedMesh(new THREE.BoxGeometry(.55, .22, 4.2), stair, 28);
    const move = new THREE.Matrix4();
    for (let i = 0; i < stairs.count; i++) {
        stairs.setMatrixAt(i, move.makeTranslation(7.06 - i * .52, ground + .11 + i * .36, -6.76));
    }
    scene.add(stairs);
    for (let i = 0; i < 2; i++) {
        const z = -4.24 - 4.75 * i;
        for (const dy of [0, 2.3]) {
            box(scene, dy ? metal : posts, [18, dy ? .087 : .36, .21], [0, ground + 5.04 + dy, z - .19]).rotation.z = -.606;
        }
        box(scene, posts, [16, .48, .32], [0, ground + 14.22, z]);
        for (let x = -7.9; x < 8; x += 1.98) {
            box(scene, posts, [.13, 14, .17], [x, ground + 7, z], .011);
        }
        place(scene, new THREE.PlaneGeometry(15.9, 14), glass, [0, ground + 7, z]);
    }
    box(scene, posts, [16.8, .22, 5.4], [0, ground + 14.5, -6.66]);
    const ceiling = new THREE.MeshBasicMaterial({ color: 0xfff0dc });
    for (const x of [-5.85, -1.9, 2.05]) {
        box(scene, ceiling, [2.87, .09, .28], [x, ground + 14.26, -5.34]);
        const light = new THREE.PointLight(0xfff2e1, night ? 21 : 9, 12);
        light.position.set(x, ground + 13.95, -5.31);
        scene.add(light);
    }
}

function railPosts(scene: THREE.Scene, span: number, top: number, plates: ScenePlate[], ground: number) {
    const silver = coating(0xfff8ea, 1, 3, .48);
    const shadow = contactShadow();
    const join = new THREE.MeshStandardMaterial({ color: 0x514f47, roughness: .56, metalness: .52 });
    for (const side of [-1, 1]) {
        const x = (span / 2 + .28) * side;
        box(scene, silver, [.19, top - ground + .04, .23], [x, (top + ground) / 2, -.139], .012);
        box(scene, join, [.19, .051, .23], [x, top - .016, -.139]);
        box(scene, silver, [.212, .052, .244], [x, top + .014, -.139], .011);
        box(scene, join, [.41, .072, .41], [x, ground + .033, -.14], .021);
        place(scene, new THREE.PlaneGeometry(1.56, 1.56), shadow, [x, ground + .01, -.14]).rotation.x = -Math.PI / 2;
    }
    for (const plate of plates) for (const inset of [.15, plate.height / 100 - .15]) {
        const y = top - plate.y / 100 - inset;
        box(scene, silver, [span + .46, .145, .1], [0, y, -.151], .009);
        for (const side of [-1, 1]) {
            const x = (span / 2 + .28) * side;
            place(scene, new THREE.CylinderGeometry(.027, .031, .034, 6), join, [x, y, -.014]).rotation.x = Math.PI / 2;
        }
    }
}

export function outdoor(scene: THREE.Scene, sign: TransitSign, plates: ScenePlate[], span: number, height: number, thumbnail: boolean) {
    const street = sign.kind === 'station';
    const ground = street ? -height / 2 - .634 : height / 2 - 7.4;
    distance(scene, sign, ground, thumbnail);
    const paving = coating(street ? 0x898580 : 0x6f6b63, 145, 42, 0);
    box(scene, paving, [360, .3, 72], [0, ground - .15, -5]);
    if (street) {
        entrance(scene, span, height / 2, sign.wear, sign.lighting === 'night');
        const stripe = new THREE.MeshStandardMaterial({ color: 0xe4dcc0, roughness: .8 });
        for (const z of [-6, -6.3, -13.7]) box(scene, stripe, [300, .02, .14], [0, ground, z]);
        const joint = new THREE.MeshStandardMaterial({ color: 0x3d3b37, roughness: .84 });
        for (let i = 0; i < 11; i++) {
            box(scene, joint, [.016, .012, 29], [(i - 5.3) * 3, ground, 12.1]);
            box(scene, joint, [120, .012, .016], [0, ground, i * 3 - 2.4]);
        }
    } else {
        railPosts(scene, span, height / 2, plates, ground);
        if (sign.kind === 'north') {
            footbridge(scene, ground, sign.lighting === 'night');
            return;
        }
        const steel = new THREE.MeshStandardMaterial({ color: 0x645546, roughness: .72, metalness: .42 });
        const ties = new THREE.InstancedMesh(new THREE.BoxGeometry(.37, .14, 4.35), steel, 150);
        const at = new THREE.Matrix4();
        for (let i = 0; i < ties.count; i++) ties.setMatrixAt(i, at.makeTranslation((i - 75) * 1.03, ground + .045, -6));
        scene.add(ties);
        for (const z of [-4.7, -7.4]) box(scene, steel, [300, .27, .16], [0, ground + .12, z]);
        const rail = new THREE.MeshStandardMaterial({ color: 0xcec3b2, roughness: .33, metalness: .65 });
        for (const z of [-4.7, -7.4]) box(scene, rail, [300, .048, .22], [0, ground + .26, z]);
        for (const x of [-5.5, 11]) {
            box(scene, steel, [.13, 16, .15], [x, ground + 8, -10.1]);
            box(scene, steel, [3, .12, .14], [x, ground + 15.4, -10.1]);
        }
        for (const z of [-11.25, -9.13]) box(scene, steel, [300, .047, .05], [0, ground + 15.48, z]);
    }
}
