import * as THREE from 'three';
import { wormPath, type BaySign } from './bay-art.ts';
import { random } from '../../rendering/geometry.ts';
import { box, place, texture } from '../../rendering/scene-parts.ts';
import { windshieldReflection } from '../bart/bart-display-surface.ts';
import { frontProfile } from '../muni/lrv-front.ts';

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
    } else {
        ctx.scale(1280 / 445, 624 / 218);
        ctx.fillStyle = '#e52e20';
        ctx.fill(new Path2D(wormPath));
    }
    const film = new THREE.MeshStandardMaterial({ map: texture(canvas), alphaTest: .5 });
    place(scene, new THREE.PlaneGeometry(width, width * canvas.height / canvas.width), film, [x, y, z]);
}

// Map the editable elevation onto the curved shell in sign coordinates.
// The Breda's corner windows angle away from the front. The Boeing carries
// its markers in the broad, nearly flat glass below a rolled ivory roof.
function front(scene: THREE.Scene, sign: BaySign, w: number, h: number, skin: HTMLCanvasElement) {
    const boeing = sign.style === 'boeing';
    const { edge, roof, shoulder, bottom, floor } = frontProfile(w * 100, boeing);
    const span = w + shoulder / 50;
    const height = (floor - roof) / 100;
    const surface = new THREE.PlaneGeometry(span, height, 192, 96);
    const vertices = surface.getAttribute('position');
    const uv = surface.getAttribute('uv');
    for (let i = 0; i < vertices.count; i++) {
        const side = Math.abs(vertices.getX(i)) - w / 2;
        // Spend more mesh rows on the rolled brow than the flat lower glass.
        const fromTop = (1 - uv.getY(i)) ** 2;
        const down = height * fromTop;
        uv.setY(i, 1 - fromTop);
        vertices.setY(i, height / 2 - down);
        const turn = boeing ? Math.max(0, side - 1.1) ** 2 : Math.max(0, side - .7) * .92;
        const roll = boeing ? -(Math.max(0, .35 - down) ** 2)
            : side < .21 && down < .48 ? .16 * Math.sin(Math.PI * down / .48) : 0;
        vertices.setZ(i, -.08 - turn + roll);
    }
    surface.computeVertexNormals();
    const map = texture(skin);
    const material = new THREE.MeshPhysicalMaterial({
        map, metalness: .015, specularIntensity: .19, roughness: .54, alphaTest: .5, envMapIntensity: .08,
        emissiveMap: map, emissive: 0xffffff, emissiveIntensity: sign.lighting === 'night' ? .03 : .24,
    });
    place(scene, surface, material, [0, h / 2 - roof / 100 - height / 2, 0]);

    const metal = enamel(0x6b7278, .56, .34);
    const seal = enamel(0x101216, .18, .69);
    const face = w + edge / 50;
    if (boeing) {
        for (const end of [-1, 1]) {
            const x = end * (w / 2 + .61);
            for (const y of [-.3, .3]) {
                place(scene, new THREE.TorusGeometry(.168, .018, 8, 32), seal, [x, y, -.055]);
                const lens = new THREE.MeshPhysicalMaterial({
                    color: y < 0 ? 0x546e63 : 0x6a3434, transparent: true, opacity: .3,
                    roughness: .18, clearcoat: .85,
                });
                place(scene, new THREE.SphereGeometry(.15, 20, 12), lens, [x, y, -.038]).scale.z = .31;
            }
        }
    } else {
        const top = h / 2;
        const hood = enamel(0x545960, .24, .74);
        box(scene, hood, [w + .33, .98, 1.7], [0, top + .91, -1.81], .21);
        for (const end of [-1, 1]) {
            for (let i = 0; i < 4; i++) {
                box(scene, seal, [1.12, .045, .12], [end * (w / 2 - .62), top + .86 + i * .085, -.95], .012);
            }
        }
        for (let i = -2; i <= 2; i++) {
            const x = face * i / 6;
            place(scene, new THREE.TorusGeometry(.038, .006, 6, 16), metal, [x, top + .35, .087]);
            const screw = new THREE.CylinderGeometry(.034, .036, .01, 12);
            place(scene, screw, seal, [x, top + .35, .087]).rotation.x = Math.PI / 2;
        }
        for (const end of [-1, 1]) {
            box(scene, seal, [.036, bottom / 100, .088], [end * (w / 2 + .076), top - bottom / 200, -.02], .017);
        }
    }
    // A single pane covers the destination and the view into the cab.
    // Leave the physical lamps visible through the glass.
    const paneWidth = face - (boeing ? .25 : .31);
    const paneHeight = bottom / 100;
    const glass = new THREE.PlaneGeometry(paneWidth, paneHeight, 32, 1);
    const points = glass.getAttribute('position');
    for (let i = 0; i < points.count; i++) points.setZ(i, .042 * (1 - (points.getX(i) * 2 / paneWidth) ** 2));
    glass.computeVertexNormals();
    const coating = pane(sign, true);
    coating.opacity *= .49;
    place(scene, glass, coating, [0, h / 2 + .105 - paneHeight / 2, .07]);
}

function windscreen(
    scene: THREE.Scene, sign: BaySign, w: number, top: number, black: THREE.Material, steel: THREE.Material,
) {
    const pcc = sign.style === 'pcc';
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
    box(scene, black, [w * .6, .48, .09], [-.10 * w, y - depth / 2 + .25, .15], .035);
    if (!pcc) {
        const visor = box(scene, black, [w * .33, depth * .14, .061], [-.19 * w, top - depth * .093, .19]);
        visor.rotation.z = -.16;
        place(scene, new THREE.CylinderGeometry(.047, .047, depth, 12), steel, [w * .054, y, .14]);
    }
    const window = new THREE.PlaneGeometry(w - .035, depth, 32, 1);
    const vertices = window.getAttribute('position');
    for (let i = 0; i < vertices.count; i++) vertices.setZ(i, .14 * (1 - (vertices.getX(i) * 2 / w) ** 2));
    window.computeVertexNormals();
    place(scene, window, pane(sign, false), [0, y, .24]);
    if (pcc) box(scene, enamel(0x185737), [.12, depth + .1, .14], [0, y, .4], .05);
    const blade = box(scene, black, [.051, depth * .75, .045], [w * .26, y - depth * .06, .426], .014);
    blade.rotation.z = -.17;
    const arm = box(scene, steel, [.034, depth * .62, .057], [w * .16, y - depth * .23, .45]);
    arm.rotation.z = -.33 * w / depth;
    return top - depth;
}

// Reflections on the right-hand D car window run across the display
// and into the windshield. Project them once, in the sign's coordinates.
function bartGlass(scene: THREE.Scene, sign: BaySign, w: number, h: number, width: number, bottom: number) {
    const top = h / 2 + .37;
    const height = top - bottom;
    const canvas = document.createElement('canvas');
    canvas.width = Math.round(width * 100);
    canvas.height = Math.round(height * 100);
    const ctx = canvas.getContext('2d')!;
    ctx.beginPath();
    ctx.roundRect(0, 0, canvas.width, canvas.height, [30, 30, 6, 6]);
    ctx.clip();
    ctx.translate((width - w) * 50, (top - h / 2) * 100);
    windshieldReflection(ctx, sign.lighting ?? 'station');
    const coating = new THREE.MeshBasicMaterial({ map: texture(canvas), transparent: true, opacity: .72, depthWrite: false });
    place(scene, new THREE.PlaneGeometry(width, height), coating, [0, top - height / 2, .39]);
}

export function cab(scene: THREE.Scene, sign: BaySign, w: number, h: number, skin?: HTMLCanvasElement) {
    if (skin) return front(scene, sign, w, h, skin);
    const brushed = finish();
    const steel = enamel(0x84878a, .72, .41, brushed);
    const black = enamel(0x080c0f, .29, .64, brushed);

    const pcc = sign.style === 'pcc';
    const siemens = sign.style === 'siemens';
    const bart = sign.style === 'bart-vehicle';
    const paintColor = pcc ? 0x115b37 : 0xe2e5ea;
    const paint = enamel(paintColor, .31, pcc ? .24 : .41, brushed);
    const stripe = enamel(bart ? 0x1676ae : pcc ? 0xffedbf : 0xe52b20);
    const span = w * (siemens ? 1.69 : pcc ? 1.52 : 1.44);
    const top = h / 2;
    const center = bart ? -1.26 * w : 0;
    const body = bart ? w * 4.2 : span;
    const roof = top + (bart ? 1.13 : pcc ? .54 : .43);
    const shell = new THREE.Group();
    // The BART destination is over one cab window beside the central
    // door. Offset the body so the display stays centered in the image.
    shell.position.x = center;
    scene.add(shell);
    crown(shell, paint, body, roof, -w * 1.62, pcc ? .48 : .36, -.47, .27);
    if (siemens || bart) {
        crown(scene, stripe, w + (siemens ? 1.54 : 1.27), top + (siemens ? .085 : .525), -w * 1.08, .35, -.19, siemens ? .19 : .078);
    }
    if (bart) {
        box(scene, black, [w * 1.18, w * 2, .12], [-w * 1.15, -w + top + .65, -.14], .035);
        box(scene, enamel(0x152633), [w * 1.09, w * 2, .06], [-w * 1.15, -w + top + .57, -.042]);
    }
    const width = w + (siemens ? .78 : pcc ? 1.62 : 1.12);
    if (siemens || bart) black.envMapIntensity = .06;
    if (!pcc) crown(scene, black, width, top + (bart ? .48 : .09), -w * 1.21, .27, -.078, .063);
    if (pcc) decal(scene, 0, top + .29, -.44, 2.72, '1051');
    const bottom = windscreen(scene, sign, width - .18, -h / 2 - .18, black, steel);
    if (bart) {
        if (sign.lighting !== 'studio') bartGlass(scene, sign, w, h, width - .3, bottom);
    } else {
        box(scene, pcc ? stripe : black, [pcc ? span : width, 2, .3], [0, bottom - 1.05, -.027], .075);
        box(scene, stripe, [span, .5, .2], [0, bottom - 2.23, -.3], .067);
        if (!pcc) decal(scene, 0, bottom - .96, .135, 1.22);
        const lamp = new THREE.MeshBasicMaterial({ color: 0xfff8d7 });
        for (const end of pcc ? [0] : [-1, 1]) {
            const x = end * (w * .4);
            const y = bottom - 1.2;
            place(scene, new THREE.TorusGeometry(.195, .049, 10, 22), steel, [x, y, .16]);
            place(scene, new THREE.CircleGeometry(.18, 24), lamp, [x, y, .183]);
        }
        place(scene, new THREE.PlaneGeometry(w - (pcc ? .4 : .02), h - (pcc ? .36 : .02)), pane(sign, true), [0, 0, .08]);
    }
}
