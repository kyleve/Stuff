import * as THREE from 'three';
import { wormPath, type BaySign } from './bay-art.ts';
import { random } from './geometry.ts';
import { box, place, texture } from './scene-parts.ts';
import { fontFamily } from './sign-layout.ts';

function enamel(color: number, metalness = .28, roughness = .46, map?: THREE.Texture) {
    return new THREE.MeshStandardMaterial({ color, roughness, metalness, map: map ?? null });
}

// Extruded crowns use local XY coordinates as UVs. Streaks in the finish
// keep their physical scale as longer destinations widen the housing.
function finish() {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 512;
    const ctx = canvas.getContext('2d')!;
    const roll = random(347);
    ctx.fillStyle = '#d9d9d9';
    ctx.fillRect(0, 0, 512, 512);
    for (let i = 0; i < 23000; i++) {
        ctx.fillStyle = i % 2 ? '#0a0d1112' : '#ffffff58';
        ctx.fillRect(roll() * 512, roll() * 512, .7 + roll() ** 8 * 54, .9);
    }
    const map = texture(canvas);
    map.wrapS = map.wrapT = THREE.RepeatWrapping;
    map.repeat.set(.43, .43);
    return map;
}

// A reflection of the fixtures crosses the crown and the windshield. The
// paint underneath is lit independently of the dirt on the outside pane.
function pane(sign: BaySign, face: boolean) {
    const canvas = document.createElement('canvas');
    canvas.width = 1280;
    canvas.height = face ? 280 : 780;
    const { width, height } = canvas;
    const ctx = canvas.getContext('2d')!;
    const roll = random(face ? 683 : 412);
    const light = sign.lighting;
    const gradient = ctx.createLinearGradient(0, 0, 160, height);
    gradient.addColorStop(0, '#050812');
    gradient.addColorStop(.16, '#445465');
    gradient.addColorStop(.39, light === 'sunset' ? '#987355' : '#354653');
    gradient.addColorStop(.83, '#112131');
    gradient.addColorStop(1, '#060a10');
    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, width, height);
    ctx.save();
    ctx.transform(1, -.055, -.12, 1, 0, 0);
    for (let i = 0; i < 16; i++) {
        const x = i * 137 + roll() * 60;
        ctx.fillStyle = i % 3 ? '#0b111735' : '#74929d27';
        ctx.fillRect(x, 0, 72 + roll() * 80, height + 100);
        ctx.fillStyle = '#ffffff22';
        ctx.fillRect(x, 0, 2, height + 100);
    }
    if (light !== 'studio') {
        ctx.fillStyle = light === 'daylight' ? '#d8f5ff70' : '#fff6c03d';
        for (let i = 0; i < 7; i++) {
            ctx.fillRect(130 + i * 206, height * .31, 195, 9);
            ctx.fillRect(130 + i * 206, height * .31 + 14, 195, 2);
        }
    }
    ctx.restore();
    if (!face) {
        // Short shadows from the roof and the two rubber seals darken the
        // corners of the glass while allowing a view into the cab.
        const shade = ctx.createLinearGradient(0, 0, 0, height);
        shade.addColorStop(0, '#020304ff');
        shade.addColorStop(.14, '#08070866');
        shade.addColorStop(.39, '#05060600');
        shade.addColorStop(1, '#000206ce');
        ctx.fillStyle = shade;
        ctx.fillRect(0, 0, width, height);
        ctx.strokeStyle = '#a6b8c449';
        ctx.lineWidth = 2;
        for (let i = 0; i < 4; i++) {
            ctx.beginPath();
            ctx.moveTo(0, 8 + 140 * i);
            ctx.quadraticCurveTo(540, 55 + 131 * i, width, 13 + 126 * i);
            ctx.stroke();
        }
    }
    for (let i = 0; i < 5200; i++) {
        ctx.fillStyle = i % 3 ? '#f8eee133' : '#07111155';
        ctx.fillRect(roll() * width, roll() * height, roll() * 2, 1 + roll() ** 5 * 17 * sign.wear);
    }
    const map = texture(canvas);
    const intensity = light === 'night' ? .5 : light === 'daylight' ? 1.6 : 1;
    return new THREE.MeshStandardMaterial({
        map, metalness: .27, roughness: .24, emissiveMap: map, emissive: 0xffffff, emissiveIntensity: .42,
        transparent: true, opacity: face ? intensity * .135 : .52 + .18 * intensity, depthWrite: false,
    });
}

// Model the crown in front elevation and bevel the perimeter so the
// fluorescent tubes catch the rolled edge, particularly on the Siemens.
function crown(
    scene: THREE.Object3D, material: THREE.Material, w: number, top: number, bottom: number,
    lift: number, z: number, bevel: number,
) {
    const half = w / 2;
    const corner = Math.min(.48, w * .055);
    const shape = new THREE.Shape();
    shape.moveTo(-half, bottom);
    shape.lineTo(-half, top - corner);
    shape.quadraticCurveTo(-half, top, -half + corner, top + lift * .2);
    shape.quadraticCurveTo(0, top + lift * 1.8, half - corner, top + lift * .2);
    shape.quadraticCurveTo(half, top, half, top - corner);
    shape.lineTo(half, bottom);
    shape.closePath();
    const skin = new THREE.ExtrudeGeometry(shape, {
        depth: .16, bevelThickness: bevel, bevelSize: bevel, bevelSegments: 5, curveSegments: 16,
    });
    place(scene, skin, material, [0, 0, z - bevel - .16]);
}

function decal(scene: THREE.Scene, x: number, y: number, z: number, width: number, label?: string) {
    const canvas = document.createElement('canvas');
    canvas.width = 1280;
    canvas.height = label ? 88 : 624;
    const ctx = canvas.getContext('2d')!;
    if (label === '1051') {
        ctx.fillStyle = '#efdca6';
        ctx.font = 'italic 800 91px Georgia, serif';
        ctx.textAlign = 'center';
        ctx.fillText(label, 640, 75);
        ctx.fillRect(90, 37, 364, 8);
        ctx.fillRect(826, 37, 364, 8);
    } else if (label) {
        ctx.fillStyle = '#f6e7c6';
        ctx.fillRect(0, 0, canvas.width, canvas.height);
        ctx.fillStyle = '#090d11';
        ctx.font = '800 49px ' + fontFamily;
        ctx.textAlign = 'center';
        ctx.fillText(label, 640, 61, 1160);
    } else {
        ctx.scale(1280 / 445, 624 / 218);
        ctx.fillStyle = '#e52e20';
        ctx.fill(new Path2D(wormPath));
    }
    const film = new THREE.MeshStandardMaterial({ map: texture(canvas), alphaTest: .5 });
    place(scene, new THREE.PlaneGeometry(width, width * canvas.height / canvas.width), film, [x, y, z]);
}

function saloon(scene: THREE.Scene, sign: BaySign, w: number, h: number, black: THREE.Material, steel: THREE.Material) {
    const beige = enamel(0xb8a695, .09, .67);
    const chrome = enamel(0xdeddd4, .85, .15);
    const width = 12 * w;
    box(scene, beige, [width, 5 * w, .66], [0, 0, -.69]);
    for (const side of [-1, 1]) {
        box(scene, black, [width, .45, .26], [0, side * (h / 2 + .235), -.096], .045);
        box(scene, steel, [width, .031, .05], [0, side * (h / 2 + .42), .04], .009);
        for (const end of [-1, 1]) {
            const bolt = new THREE.CylinderGeometry(.034, .038, .024, 12);
            place(scene, bolt, steel, [end * (w / 2 - .29), side * (h / 2 + .25), .043]).rotation.x = Math.PI / 2;
        }
        const tube = new THREE.CylinderGeometry(.093, .093, 7 * w, 28);
        place(scene, tube, chrome, [side * (w / 2 + .53), 0, .19]);
    }
    box(scene, black, [width, 8, .18], [0, -h / 2 - 4.45, -.29]);
    const rail = new THREE.CylinderGeometry(.058, .058, width, 32);
    place(scene, rail, chrome, [0, -h / 2 - .72, -.014]).rotation.z = Math.PI / 2;
    decal(scene, 0, h / 2 + .69, -.35, Math.min(w * .66, 7), 'PLEASE HOLD ON   SUDDEN STOPS NECESSARY');
    place(scene, new THREE.PlaneGeometry(w, h), pane(sign, true), [0, 0, .09]);
}

function windscreen(
    scene: THREE.Scene, sign: BaySign, w: number, top: number, black: THREE.Material, steel: THREE.Material,
) {
    const pcc = sign.style === 'pcc';
    const side = sign.option === 'Side';
    const depth = w * (pcc ? .53 : sign.style === 'bart-vehicle' ? 1.43 : .73);
    const y = top - depth / 2;
    box(scene, black, [w, depth + .14, .14], [0, y, -.024], .07);
    box(scene, enamel(0x575047), [w - .14, depth - .06, .045], [0, y, .059]);
    const light = new THREE.MeshBasicMaterial({ color: 0xf6ebc2 });
    for (let i = 0; i < 7; i++) {
        const x = w * (i / 7 - .42);
        box(scene, i % 3 ? steel : black, [.052, depth, .035], [x, y, .091]);
        if (i % 3 !== 0) {
            box(scene, light, [w * .089, .054, .015], [x - .23, top - .33, .098]).rotation.z = .13;
            box(scene, light, [w * .078, .029, .012], [x - .14, top - .42, .098]).rotation.z = .13;
        }
        if (i % 3 === 0) box(scene, black, [.72, depth * .6, .09], [x, y - depth * .2, .13], .045);
    }
    box(scene, black, [w - .08, .19, .075], [0, top - .098, .135], .026);
    box(scene, black, [w * .6, .48, .09], [side ? 0 : -.10 * w, y - depth / 2 + .25, .15], .035);
    if (!pcc && !side) {
        const visor = box(scene, black, [w * .33, depth * .14, .061], [-.19 * w, top - depth * .093, .19]);
        visor.rotation.z = -.16;
        place(scene, new THREE.CylinderGeometry(.047, .047, depth, 12), steel, [w * .054, y, .14]);
    }
    const window = new THREE.PlaneGeometry(w - .035, depth, 32, 1);
    const vertices = window.getAttribute('position');
    for (let i = 0; i < vertices.count; i++) vertices.setZ(i, .14 * (1 - (vertices.getX(i) * 2 / w) ** 2));
    window.computeVertexNormals();
    place(scene, window, pane(sign, false), [0, y, .24]);
    if (pcc || side) box(scene, pcc ? enamel(0x185737) : black, [.12, depth + .1, .14], [0, y, .4], .05);
    if (!side) {
        const blade = box(scene, black, [.051, depth * .75, .045], [w * .26, y - depth * .06, .426], .014);
        blade.rotation.z = -.17;
        const arm = box(scene, steel, [.034, depth * .62, .057], [w * .16, y - depth * .23, .45]);
        arm.rotation.z = -.33 * w / depth;
    }
    return top - depth;
}

export function cab(scene: THREE.Scene, sign: BaySign, w: number, h: number) {
    const brushed = finish();
    const steel = enamel(0x84878a, .72, .41, brushed);
    const black = enamel(0x080c0f, .29, .64, brushed);
    if (sign.option === 'Inside') return saloon(scene, sign, w, h, black, steel);

    const pcc = sign.style === 'pcc';
    const boeing = sign.style === 'boeing';
    const siemens = sign.style === 'siemens';
    const breda = sign.style.startsWith('breda');
    const bart = sign.style === 'bart-vehicle';
    const side = sign.option === 'Side';
    const paintColor = pcc ? 0x115b37 : breda ? 0xbec2c4 : siemens || bart ? 0xe2e5ea : 0xfff6dc;
    const paint = enamel(paintColor, breda ? .53 : .31, pcc ? .24 : .41, brushed);
    const stripe = enamel(bart ? 0x1676ae : pcc ? 0xffedbf : boeing ? 0xd47624 : 0xe52b20);
    const span = w * (side ? 12 : siemens ? 1.69 : breda ? 1.79 : pcc ? 1.52 : 1.44);
    const top = h / 2;
    if (side) {
        box(scene, paint, [span, w * 1.5, .51], [0, -w * .5, -.41]);
        for (let i = 0; i < 6; i++) box(scene, steel, [span, .028, .065], [0, top + .35 + i * .065, -.12]);
        for (const end of [-1, 1]) {
            box(scene, black, [w, w, .13], [end * (w + 1.16), -w * .5 + top, -.086], .065);
        }
    } else {
        const center = bart ? -1.26 * w : 0;
        const width = bart ? w * 4.2 : span;
        const roof = top + (bart ? 1.13 : pcc ? .54 : siemens ? .43 : .31);
        const shell = new THREE.Group();
        // The BART destination is over one cab window beside the central
        // door. Offset the body so the display stays centered in the image.
        shell.position.x = center;
        scene.add(shell);
        crown(shell, paint, width, roof, -w * 1.62, pcc ? .48 : .36, -.47, .27);
        if (siemens || bart) {
            crown(scene, stripe, w + (siemens ? 1.54 : 1.27), top + (siemens ? .085 : .525), -w * 1.08, .35, -.19, siemens ? .19 : .078);
        }
        if (bart) {
            box(scene, black, [w * 1.18, w * 2, .12], [-w * 1.15, -w + top + .65, -.14], .035);
            box(scene, enamel(0x152633), [w * 1.09, w * 2, .06], [-w * 1.15, -w + top + .57, -.042]);
        }
        if (breda) {
            box(scene, steel, [w + .4, .49, .71], [0, top + .14, -.31], .088);
            for (let i = -5; i <= 5; i++) {
                place(scene, new THREE.SphereGeometry(.022, 8, 6), black, [w * i / 11, top + .21, .04]);
            }
        }
    }
    const width = w + (siemens ? .9 : pcc ? 1.62 : bart ? 1.12 : side ? .6 : breda ? .19 : 1.43);
    if (!pcc) crown(scene, black, width, top + (bart ? .48 : .09), -w * 1.21, siemens || bart ? .27 : side ? .01 : .17, -.078, .063);
    if (boeing) {
        for (const end of [-1, 1]) {
            const x = end * (w / 2 + .265);
            box(scene, black, [.404, .95, .13], [x, 0, -.022], .063);
            for (const y of [-.21, .21]) {
                const glass = enamel(y < 0 ? 0x31544c : 0x603336, .31, .18);
                place(scene, new THREE.TorusGeometry(.132, .02, 8, 18), steel, [x, y, .054]);
                place(scene, new THREE.SphereGeometry(.119, 16, 12), glass, [x, y, .067]).scale.z = .48;
            }
        }
    }
    if (pcc) decal(scene, 0, top + .29, -.44, 2.72, '1051');
    const bottom = windscreen(scene, sign, width - .18, -h / 2 - (breda ? .29 : .18), black, steel);
    if (!side && !bart) {
        box(scene, pcc || boeing ? stripe : black, [pcc || boeing ? span : width, 2, .3], [0, bottom - 1.05, -.027], .075);
        box(scene, stripe, [span, .5, .2], [0, bottom - 2.23, -.3], .067);
        if (!pcc) decal(scene, 0, bottom - .96, .135, 1.22);
        const lamp = new THREE.MeshBasicMaterial({ color: 0xfff8d7 });
        for (const end of pcc ? [0] : [-1, 1]) {
            const x = end * (w * .4);
            const y = bottom - 1.2;
            place(scene, new THREE.TorusGeometry(.195, .049, 10, 22), steel, [x, y, .16]);
            place(scene, new THREE.CircleGeometry(.18, 24), lamp, [x, y, .183]);
        }
    }
    place(scene, new THREE.PlaneGeometry(w - (pcc ? .4 : .02), h - (pcc ? .36 : .02)), pane(sign, true), [0, 0, .08]);
}
