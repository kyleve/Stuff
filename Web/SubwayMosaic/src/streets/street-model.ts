import * as THREE from 'three';
import type { View } from '../mosaic/layout.ts';
import { capture } from '../rendering/capture.ts';
import type { Lighting } from '../rendering/lighting.ts';
import { box, place, texture } from '../rendering/scene-parts.ts';
import type { Plate } from './plates.ts';
import type { StreetSign } from './street.ts';
import { clamp, newYorkBlank, post } from './new-york/hardware.ts';

export interface PlateTexture extends Plate {
    color: HTMLCanvasElement;
    relief: HTMLCanvasElement;
}

function illuminate(scene: THREE.Scene, lighting: Lighting = 'station') {
    const night = lighting === 'night', sunset = lighting === 'sunset';
    const day = lighting === 'daylight', studio = lighting === 'studio';
    scene.environmentIntensity = night ? .08 : .15;
    const sky = new THREE.HemisphereLight(
        night ? 0x8dadff : studio ? 0xffffff : 0xd3e6ff,
        night ? 0x675d58 : studio ? 0xedeae6 : 0xc5b9aa,
        night ? .85 : studio ? 1.15 : day ? 1.08 : .96,
    );
    const sun = new THREE.DirectionalLight(
        night ? 0xc3d4ff : sunset ? 0xffac63 : day ? 0xe6efff : studio ? 0xffffff : 0xfff1dc,
        night ? 1.16 : sunset ? 4.36 : studio ? .99 : day ? 3.02 : 2.65,
    );
    sun.position.set(sunset ? 1.6 : -.8, sunset ? .5 : 1.1, studio ? 1.6 : day || sunset ? .68 : .8);
    scene.add(sky, sun);
    return sun.position;
}

// Take the slope across a fixed width of the die, independent of zoom.
// The plate faces the camera, so the two texture axes are also the view axes.
const pressedSteel = `
    vec2 xy = (vMapUv - .5) * plateSize;
    vec2 slope = vec2(0.);
    float occlusion = 0., shade = 0.;
    if (bumpScale > 0.) {
        vec2 uv = vBumpMapUv;
        vec2 span = vec2(.052) / plateSize;
        float h = textureLod(bumpMap, uv, bevelLevel).r;
        vec4 rim = vec4(
            textureLod(bumpMap, uv + vec2(span.x, 0.), bevelLevel).r,
            textureLod(bumpMap, uv - vec2(span.x, 0.), bevelLevel).r,
            textureLod(bumpMap, uv + vec2(0., span.y), bevelLevel).r,
            textureLod(bumpMap, uv - vec2(0., span.y), bevelLevel).r
        );
        // The diagonal samples keep the glints smooth on rounded letters.
        vec4 diagonal = vec4(
            textureLod(bumpMap, uv + span, bevelLevel).r,
            textureLod(bumpMap, uv - span, bevelLevel).r,
            textureLod(bumpMap, uv + vec2(span.x, -span.y), bevelLevel).r,
            textureLod(bumpMap, uv + vec2(-span.x, span.y), bevelLevel).r
        );
        slope = 2. * (rim.xz - rim.yw) + (diagonal.x - diagonal.y) + (diagonal.zw - diagonal.wz);
        slope *= bumpScale / (4. * .104);
        occlusion = dot(max(rim - h, vec4(0.)), vec4(.22));

        // Trace from the surface toward the lamp. Above one stamp height
        // the ray has cleared every letter and the rolled border.
        vec2 reach = lamp.xy / lamp.z * bumpScale / plateSize;
        for (int i = 0; i < 4; ++i) {
            float rise = .12 + .25 * float(i);
            float blocker = textureLod(bumpMap, uv + rise * reach, bevelLevel).r;
            shade = max(shade, smoothstep(-.04, .18, blocker - h - rise));
        }
    }
    // A slight bow in the steel bends the sky reflection across the lettering.
    slope += .017 * sin(xy * vec2(.86, 1.12) + .23 * xy.yx);
    normal = normalize(normal - vec3(slope, 0.));
`;

const enamel = `
    // Reflect the sky above the roofline on the glossier enamel faces.
    vec3 ray = reflect(-normalize(vViewPosition), normal);
    float sky = smoothstep(-.06, .07, ray.y + .12 * ray.x);
    float glaze = 1. - smoothstep(.28, .5, roughnessFactor);
    float reflection = smoothstep(-.014, .01, ray.y + .16 * ray.x - .018);
    reflectedLight.indirectSpecular += skyTint * (.65 * sky + .58 * reflection) * glaze;
    float falloff = .78 + .22 * smoothstep(-.48, .48, xy.y / plateSize.y);
    reflectedLight.directDiffuse *= falloff;
    // The lower rolled edge catches the sky along a very narrow strip.
    if (inset == 0. && plateSize.y == 9.) {
        float ridge = smoothstep(.07, .25, normal.y);
        reflectedLight.indirectSpecular += skyTint * 1.78 * ridge;
    }
    float washer = 0.;
    if (inset > 0.) {
        vec2 bolt = vec2((xy.x < 0. ? -1. : 1.) * (plateSize.x * .5 - inset), 0.);
        vec2 contact = xy - bolt;
        vec2 shadow = contact + .105 * lamp.xy / lamp.z;
        washer = 1. - smoothstep(inset * .53, inset * .85, length(shadow));
        occlusion += .56 * (1. - smoothstep(inset * .6, inset, length(contact)));
    } else if (bracket > 0.) {
        float edge = xy.x + .5 * plateSize.x;
        occlusion += .52 * (1. - smoothstep(.8, 1.42, edge));
        washer = 1. - smoothstep(.85, 1.14, edge + .37 * lamp.x / lamp.z);
        // Soft patches from the tree canopy. Only the direct component
        // falls in shade, leaving the plate lit by the surrounding sky.
        vec2 p = xy + vec2(1.58 * sin(xy.y), .72 * sin(xy.x * .95));
        float canopy = sin(p.y * 1.7 + p.x * .83) + sin(p.x * 1.56) + .5 * cos(p.y * 4.1);
        float side = abs(vMapUv.x * 2. - 1.);
        float shadeMask = smoothstep(-.53, 1.32, canopy) * smoothstep(.05, .87, side);
        reflectedLight.directDiffuse *= 1. - canopyStrength * shadeMask;
    }
    float blocked = max(shade, washer);
    reflectedLight.directDiffuse *= 1. - blocked;
    reflectedLight.directSpecular *= 1. - blocked;
    reflectedLight.indirectDiffuse *= max(0., 1. - occlusion);
    reflectedLight.indirectSpecular *= max(0., 1. - occlusion);
    if (night > 0.) {
        // A headlamp near the viewer returns light from the pale sheeting.
        // Ink, bolts and the rolled metal edge stay dark.
        float white = smoothstep(.09, .63, diffuseColor.g);
        float beam = exp(-3.6 * pow(abs(xy.x / plateSize.x + .15), 2.));
        float vinyl = step(nonReflectiveHeader, .5 * plateSize.y - xy.y);
        float sheet = retro * vinyl * white * (.46 + .54 * beam) * (1. - washer);
        reflectedLight.directDiffuse += vec3(1., .97, .85) * sheet * diffuseColor.rgb;
        // Earlier enamel carries a stretched reflection of the sodium
        // streetlights. The stamped shoulders bend it around each letter.
        vec2 offset = (ray.xy - vec2(-.018, .027)) * vec2(17., 62.);
        float streak = exp(-dot(offset, offset));
        reflectedLight.indirectSpecular += vec3(.18, .083, .027) * streak * glaze;
    }
`;

function finish(plate: PlateTexture, design: StreetSign, depth: number, inset: number, lamp: THREE.Vector3, wall: boolean) {
    const relief = new THREE.CanvasTexture(plate.relief);
    const porcelain = design.era === 'blue' || design.era === 'humpback' || depth > 0;
    const material = new THREE.MeshStandardMaterial({
        map: texture(plate.color), roughness: (porcelain ? .24 : .47) + design.wear * .18,
        displacementMap: relief, displacementScale: depth, bumpMap: relief, bumpScale: depth,
    });
    // The mip filter rounds the stamp at its shoulders without blurring the ink.
    material.onBeforeCompile = shader => {
        shader.uniforms.bevelLevel = { value: Math.max(0, Math.log2(.059 * plate.relief.width / plate.width)) };
        shader.uniforms.plateSize = { value: new THREE.Vector2(plate.width, plate.height) };
        shader.uniforms.nonReflectiveHeader = { value: plate.nonReflectiveHeader ?? 0 };
        shader.uniforms.inset = { value: inset };
        shader.uniforms.bracket = { value: wall && design.city === 'nyc' ? 1 : 0 };
        shader.uniforms.canopyStrength = { value: design.lighting === 'daylight' ? .56 : design.lighting === 'sunset' ? .39 : !design.lighting ? .33 : 0 };
        shader.uniforms.lamp = { value: lamp };
        shader.uniforms.night = { value: design.lighting === 'night' ? 1 : 0 };
        const sheeting = design.era === 'modern' ? .7 : design.era === 'aluminum' ? .28 : 0;
        shader.uniforms.retro = { value: sheeting * (1 - .62 * design.wear) };
        const tint = design.lighting === 'sunset' ? 0xffba84 : design.lighting === 'studio' ? 0xffffff : 0xa4cdff;
        shader.uniforms.skyTint = { value: new THREE.Color(tint).multiplyScalar(design.lighting === 'night' ? .009 : .032) };
        shader.vertexShader = 'uniform float bevelLevel;\n' + shader.vertexShader.replace(
            '#include <displacementmap_vertex>',
            'transformed.z += displacementScale * textureLod(displacementMap, vDisplacementMapUv, bevelLevel).r;',
        );
        shader.fragmentShader = `
            uniform float bevelLevel, inset, night, retro, bracket, canopyStrength, nonReflectiveHeader;
            uniform vec2 plateSize;
            uniform vec3 lamp, skyTint;
        ` + shader.fragmentShader.replace('#include <normal_fragment_maps>', pressedSteel)
            .replace('#include <lights_fragment_end>', '#include <lights_fragment_end>\n' + enamel);
    };
    return material;
}

function blank(scene: THREE.Scene, plate: PlateTexture, embossed: boolean) {
    const { width, height } = plate;
    // Let the enamel overlap the steel slightly. The bevel and the face
    // sample their arcs at different positions around a rounded corner.
    const lip = embossed ? .067 : .036;
    const bevel = lip + .015;
    const radius = Math.max(plate.radius, bevel + .001);
    const x = width / 2 - radius, y = height / 2 - radius;
    const shape = new THREE.Shape();
    const r = radius - bevel, turn = Math.PI / 2;
    shape.absarc(x, y, r, 0, turn);
    shape.absarc(-x, y, r, turn, 2 * turn);
    shape.absarc(-x, -y, r, 2 * turn, 3 * turn);
    shape.absarc(x, -y, r, 3 * turn, 4 * turn);
    const steel = new THREE.MeshStandardMaterial({ color: 0x87837c, metalness: .64, roughness: .36 });
    const body = new THREE.ExtrudeGeometry(shape, { depth: .065, bevelSize: bevel, bevelThickness: .039, bevelSegments: 5 });
    // The enamel grid replaces the extrusion's front cap. A metal face
    // beneath it can poke through the slopes of a stamp when multisampled.
    const edge = body.groups[1];
    body.setDrawRange(edge.start, edge.count);
    place(scene, body, steel, [plate.x + width / 2, -plate.y - height / 2, -.105]);

    // Collapse the grid corners onto the arc. Keep the art in inches right
    // up to the steel edge so the black border does not stretch around it.
    const pitch = embossed ? 16 : 8;
    const faceRadius = radius - lip;
    const face = new THREE.PlaneGeometry(width - 2 * lip, height - 2 * lip, Math.ceil(width * pitch), Math.ceil(height * pitch));
    const { position, uv } = face.attributes;
    for (let i = 0; i < position.count; i++) {
        let u = position.getX(i), v = position.getY(i);
        const dx = Math.max(0, Math.abs(u) - x), dy = Math.max(0, Math.abs(v) - y);
        const distance = Math.hypot(dx, dy);
        if (distance > faceRadius) {
            u = Math.sign(u) * (x + dx * faceRadius / distance);
            v = Math.sign(v) * (y + dy * faceRadius / distance);
            position.setXY(i, u, v);
        }
        uv.setXY(i, .5 + u / width, .5 + v / height);
    }
    return face;
}

function fasteners(scene: THREE.Scene, plate: PlateTexture, depth: number, inset: number) {
    const radius = inset * .67;
    const metal = new THREE.MeshStandardMaterial({ color: 0xa3a096, roughness: .38, metalness: .76 });
    const recess = new THREE.MeshStandardMaterial({ color: 0x312e26 });
    for (const side of [-1, 1]) {
        const x = plate.x + plate.width / 2 + side * (plate.width / 2 - inset);
        const y = -plate.y - plate.height / 2;
        const washer = new THREE.CylinderGeometry(radius, radius, .04, 24).rotateX(Math.PI / 2);
        place(scene, washer, metal, [x, y, depth + .018]);
        const dome = new THREE.SphereGeometry(radius * .81, 24, 12).scale(1, 1, .52);
        place(scene, dome, metal, [x, y, depth + .037]);
        box(scene, recess, [radius * 1.18, .032, .025], [x, y, depth + .037 + radius * .4]).rotation.z = side * 1.07 + .28;
    }
}

function support(scene: THREE.Scene, plates: PlateTexture[], view: View, modern: boolean) {
    const [blade, number] = plates;
    const x = blade.x + blade.width / 2;
    const top = -(number ?? blade).y, base = -blade.y - blade.height;
    const bottom = -view.y - view.height * 1.1 - 2;
    const iron = new THREE.MeshStandardMaterial({ color: modern ? 0x898a86 : 0x353b39, roughness: .49, metalness: .58 });
    const pole = new THREE.CylinderGeometry(1.35, 1.35, top - bottom, 48);
    place(scene, pole, iron, [x, (top + bottom) / 2, -2]);
    function turning(y: number, profile: [number, number][]) {
        const points = profile.map(([radius, rise]) => new THREE.Vector2(radius, rise));
        place(scene, new THREE.LatheGeometry(points, 48), iron, [x, y, -2]);
    }
    turning(base, [[1.34, -1.1], [1.62, -.96], [1.68, -.83], [1.68, -.54], [1.45, -.47], [1.45, .5]]);
    turning(top, modern ? [[1.4, -.2], [1.44, .12], [1.37, .25], [0, .32]] : [
        [1.36, -.3], [1.39, .12], [1.45, .17], [1.45, .3], [.68, .42], [.61, .82],
        [.87, 1.01], [.87, 1.14], [.31, 1.38], [.2, 2.53], [0, 2.62],
    ]);
    for (const plate of plates) {
        box(scene, iron, [plate.width - .4, .72, .55], [x, -plate.y - plate.height / 2, -.41], .075);
    }
    if (number) {
        for (const side of [-1, 1]) box(scene, iron, [.66, 2.3, .45], [x + side * 3.3, -blade.y, -.41], .055);
    }
}

export function photographStreet(
    target: CanvasRenderingContext2D, design: StreetSign, plates: PlateTexture[], view: View, wall: boolean,
): boolean {
    // The painted plane is z = 0. Use its exact framing, including any
    // wallpaper offset already applied to the street behind the sign.
    const distance = 76;
    const fov = THREE.MathUtils.radToDeg(2 * Math.atan(view.height / (2 * distance)));
    const camera = new THREE.PerspectiveCamera(fov, view.width / view.height, 38, 150);
    camera.position.set(view.x + view.width / 2, -view.y - view.height / 2, distance);
    return capture(target, camera, false, scene => {
        const lamp = illuminate(scene, design.lighting);
        if (design.city === 'nyc') {
            const plate = plates[0];
            if (wall) {
                post(scene, view.height * 3 + plate.height, design.wear, -plate.height / 2);
                clamp(scene, design, plate);
            }
            const face = newYorkBlank(scene, plate, design);
            const material = finish(plate, design, 0, 0, lamp, wall);
            place(scene, face, material, [plate.width / 2, -plate.height / 2, 0]);
            return;
        }
        if (wall) support(scene, plates, view, design.era === 'modern' || design.era === 'aluminum');
        const depth = design.era === 'embossed' || design.era === 'highway' ? .108 : 0;
        for (const plate of plates) {
            const inset = plate === plates[0] ? .32 : .26;
            const face = blank(scene, plate, depth > 0);
            const material = finish(plate, design, depth, inset, lamp, wall);
            place(scene, face, material, [plate.x + plate.width / 2, -plate.y - plate.height / 2, 0]);
            fasteners(scene, plate, depth, inset);
        }
    });
}
