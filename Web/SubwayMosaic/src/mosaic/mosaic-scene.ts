import * as THREE from 'three';
import { capture } from '../rendering/capture.ts';
import type { Design } from './design.ts';
import type { Photograph } from '../rendering/paint.worker.ts';
import { lampHeight, lampOffset } from './walls/vintage-catalog.ts';
import { reliefReach, type LightPool } from './walls/geometry.ts';

// Work in the full relief texture, including when capture renders a large
// export in sections. The wall coordinates stay fixed across crop changes.
const ceramic = `
    vec2 size = vec2(textureSize(bumpMap, 0));
    vec2 uv = vBumpMapUv;
    float row = wallTop + (1. - uv.y) * size.y / pitch;
    vec2 reach = max(1., (row < 0. ? ${reliefReach} : .18) * pitch) / size;
    float level = texture2D(bumpMap, uv).r;
    // Raised neighbors block ambient light in a joint or beside the frame.
    vec4 neighbors = vec4(
        texture2D(bumpMap, uv + vec2(reach.x, 0.)).r,
        texture2D(bumpMap, uv - vec2(reach.x, 0.)).r,
        texture2D(bumpMap, uv + vec2(0., reach.y)).r,
        texture2D(bumpMap, uv - vec2(0., reach.y)).r
    );
    float shadow = dot(max(neighbors - level, vec4(0.)), vec4(.14));
    vec3 enamel = station
        ? mix(diffuseColor.rgb, totalDiffuse * vec3(.915, .94, .98), .55)
        : totalDiffuse;

    // Keep directional glints but reject the room's broad gray reflection.
    float glaze = 1. - smoothstep(.36, .78, roughnessFactor);
    vec3 shine = max(vec3(0.), totalSpecular - vec3(.045)) * .85;
    // Reflect the strip across the slope of the tile face. Sample across
    // the same span as the joint shadows so a tiny pore cannot bend a tube.
    float stripRow = row + stripHeight;
    float stripExposure = stripPower;
    if (bandExtent.y > 0.) {
        float along = uv.x * size.x / pitch - bandExtent.x;
        stripRow -= along * bandExtent.z;
        float end = along / bandExtent.y;
        // The color map resolves most of the band reflection
        // already. Keep the long, softer streak over the tile crowns.
        stripExposure *= .46 * max(0., 1. - .48 * end * end);
    }
    if (abs(stripRow) < 1.8 && stripExposure > 0.) {
        float slope = (neighbors.z - neighbors.w) * bumpScale / (2. * reach.y * size.y);
        vec2 ray = reflect(vec2(0., -1.), normalize(vec2(-slope, 1.)));
        // In mosaic tile widths the tube is 96 out from the wall.
        float distanceToTube = abs(stripRow - 96. * ray.x / max(ray.y, .5));
        float blur = roughnessFactor * .95;
        float band = 1. - smoothstep(.58 - blur, .58 + blur, distanceToTube);
        shine += vec3(.96, 1., 1.) * stripExposure * band * (1. - smoothstep(.27, .51, roughnessFactor));
    }
    if (keyRegion.z > 0.) {
        // Diffuse color receives the pooled light in linear space.
        // The reflection comes from the tube itself, even in shadow.
        vec2 at = vec2(uv.x, 1. - uv.y) * size / pitch;
        vec2 key = (at - keyRegion.xy) / keyRegion.zw;
        vec2 fill = (at - fillRegion.xy) / fillRegion.zw;
        vec3 light = wallAmbient + keyTint * exp(-.5 * dot(key, key)) + fillTint * exp(-.5 * dot(fill, fill));
        if (bounceRegion.z > 0.) {
            vec2 bounce = (at - bounceRegion.xy) / bounceRegion.zw;
            light += bounceTint * exp(-.5 * dot(bounce, bounce));
        }
        enamel *= light;
    }
    outgoingLight = enamel * (1. - shadow) + shine * glaze;
    #ifdef USE_EMISSIVEMAP
        // A reflected panel replaces part of the view of the enamel.
        // The lamp adds light. On lamp-only walls an R8 map reads
        // zero in green, so all three cases share the same program.
        outgoingLight = mix(outgoingLight, panelColor, emissiveColor.g * glaze);
        outgoingLight += reflectionTint * emissiveColor.r * glaze;
    #endif
    if (tubes.y > 0.) {
        // Measure to the nearest finite tube so each socket interrupts
        // the light. The four dimensions are in the wall's coordinates.
        float x = uv.x * size.x / pitch - fixtureCenter;
        float drop = row + tubes.x;
        float joint = abs(mod(x + .5 * tubes.y, tubes.y) - .5 * tubes.y);
        float end = max(0., .5 * tubes.z - joint);
        // A pair shares a socket and runs parallel on either side
        // of the rail. With zero separation this is a single tube.
        float dy = abs(abs(drop) - halfSeparation);
        float radius = tubes.w;
        // A broad diffuser rolls off at both ends. Narrow tubes
        // still resolve down to the edge of the ceramic socket.
        float roll = max(0., radius - 1.4);
        float penumbra = max(.08, .62 / pitch) + .56 * roll;
        float core = smoothstep(.5 * tubes.z - penumbra, .5 * tubes.z + penumbra, joint)
            * (1. - smoothstep(radius - penumbra, radius + penumbra, dy));
        if (roll > 0.) {
            vec2 tip = max(vec2(0.), vec2(.5 * tubes.z - joint, dy - radius) + roll);
            core = 1. - smoothstep(roll - penumbra, roll + penumbra, length(tip));
        }
        // In a close view the separate cylinders roll into shadow
        // at the edges facing the channel between them.
        if (halfSeparation > 0.) core *= 1. - .72 * smoothstep(.24, 1.04, dy / radius);
        float d2 = end * end + dy * dy;
        float spread = d2 / max(1., radius * radius * .75);
        float halo = .15 * exp(-spread / 5.) + .025 * exp(-spread / 42.);
        float spill = smoothstep(3., 12., drop) * 20. / (80. + d2);
        // The posts stand in front of the lamp. Their projected
        // flanges hide the emitter and most of its halo.
        if (tubeMask.z > 0.) {
            float fromCenter = abs(x + tubeMask.x);
            float clear = max(tubeMask.y - fromCenter, fromCenter - tubeMask.z);
            float visible = smoothstep(-.52, .52, clear * pitch);
            core *= visible;
            halo *= .07 + .93 * visible;
        }
        // The housing shades the first course of white tile.
        outgoingLight *= .88 + .12 * smoothstep(3., 10., drop);
        outgoingLight += vec3(1., .963, .884) * lampPower * (core + halo + spill * diffuseColor.rgb);
    } else if (lampPower > 0.) {
        // Both shades are fixed to the post, not to the camera. The bulb
        // scatters a little light in the lens, but only the near hardware
        // and enamel receive the downward beam. Leave the skyline alone.
        float x = uv.x * size.x / pitch - fixtureCenter;
        float drop = row + ${lampHeight}.;
        for (int side = -1; side <= 1; side += 2) {
            float dx = x - float(side) * ${lampOffset}.;
            float d2 = dx * dx + drop * drop;
            float halo = .65 * exp(-d2 / 14.) + .065 * exp(-d2 / 110.);
            float shade = smoothstep(-3., 0., drop) * exp(-dx * dx / 63. - drop * drop / 9.);
            float spread = 9. + .45 * max(0., drop);
            float beam = exp(-dx * dx / (spread * spread)) * 620. / (360. + d2);
            beam *= smoothstep(0., 8., drop) * smoothstep(.34, .47, level);
            vec3 warm = lampPower * vec3(1., .61, .26);
            outgoingLight += warm * (halo + .26 * shade + beam * (diffuseColor.rgb + .045 * glaze));
        }
    }
    #include <opaque_fragment>
`;

export function photographTiles(image: Photograph, design: Design) {
    const { width, height, aspect, tileMap } = image;
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const target = canvas.getContext('2d')!;
    for (const part of image.parts) {
        if (!photographPart(target, part, design)) return null;
    }
    const pixels = target.getImageData(0, 0, width, height).data;
    canvas.width = 0;
    return { pixels, width, height, aspect, tileMap };
}

function photographPart(target: CanvasRenderingContext2D, image: Photograph['parts'][number], design: Design) {
    const { width: columns, height: rows, relief: surface, left, top, step } = image;
    const { width, height } = image.target;
    // An orthographic lens keeps the projected cuts on exactly the pixels
    // the worker recorded for the paintbrush, regardless of tile thickness.
    const ratio = width / height;
    const camera = new THREE.OrthographicCamera(-ratio, ratio, 1, -1, .1, 80);
    camera.position.z = 5;
    return capture(target, camera, false, scene => {
        const face = new THREE.DataTexture(new Uint8Array(image.pixels.buffer), columns, rows);
        face.colorSpace = THREE.SRGBColorSpace;
        const relief = new THREE.DataTexture(new Uint8Array(surface.data.buffer), columns, rows, THREE.RGFormat);
        // Removing a material map changes the shader program. A
        // one-pixel black map keeps the warm program when a slider
        // hits zero or the next wall has no opposite platform.
        const lamps = surface.reflection;
        const reflection = lamps
            ? new THREE.DataTexture(new Uint8Array(lamps.data.buffer), columns, rows, lamps.panelColor ? THREE.RGFormat : THREE.RedFormat)
            : new THREE.DataTexture(new Uint8Array(1), 1, 1, THREE.RedFormat);
        for (const map of [face, relief, reflection]) {
            map.flipY = true;
            map.magFilter = map.minFilter = THREE.LinearFilter;
            map.needsUpdate = true;
        }
        // Displace a bounded mesh for the large courses. Use the same
        // full-resolution relief for bevels narrower than the mesh spacing.
        const shape = new THREE.PlaneGeometry(2 * columns / height, 2 * rows / height, columns / step, rows / step);
        const depth = surface.pitch * .08;
        const finish = new THREE.MeshStandardMaterial({
            map: face, emissiveMap: reflection, alphaTest: .5, displacementMap: relief, displacementScale: 2 * depth / height,
            bumpMap: relief, bumpScale: depth, roughnessMap: relief,
        });
        const station = (design.lighting ?? 'station') === 'station';
        const night = design.lighting === 'night';
        // Station light is already painted into the tile colors. Balance
        // the warm fill against that reference in linear space, and let
        // other environments illuminate the surface at their own exposure.
        finish.onBeforeCompile = shader => {
            shader.uniforms.station = { value: station };
            shader.uniforms.pitch = { value: surface.pitch };
            shader.uniforms.wallTop = { value: surface.top };
            const pools = surface.illumination;
            const region = (light?: LightPool) =>
                light ? new THREE.Vector4(light.x, light.y, light.spreadX, light.spreadY) : new THREE.Vector4();
            shader.uniforms.wallAmbient = { value: pools?.ambient ?? 1 };
            for (const name of ['key', 'fill', 'bounce'] as const) {
                const pool = pools?.[name];
                shader.uniforms[name + 'Region'] = { value: region(pool) };
                shader.uniforms[name + 'Tint'] = { value: new THREE.Vector3(...(pool?.color ?? [0, 0, 0])) };
            }
            shader.uniforms.reflectionTint = { value: new THREE.Vector3(...(lamps?.tint ?? [0, 0, 0])) };
            shader.uniforms.panelColor = { value: new THREE.Vector3(...(lamps?.panelColor ?? [0, 0, 0])) };
            const mount = surface.fixture;
            const tubes = mount?.kind === 'tubes' ? mount : undefined;
            shader.uniforms.fixtureCenter = { value: mount?.center ?? 0 };
            shader.uniforms.halfSeparation = { value: (tubes?.separation ?? 0) / 2 };
            const mask = tubes?.mask;
            shader.uniforms.tubeMask = { value: mask
                ? new THREE.Vector3(tubes.offset ?? 0, mask.inner, mask.outer) : new THREE.Vector3() };
            shader.uniforms.tubes = { value: tubes
                ? new THREE.Vector4(tubes.height, tubes.period, tubes.gap, tubes.radius) : new THREE.Vector4() };
            // Gloss affects a reflected strip, never the light source.
            const postPower = night ? 1.52 : sunset ? .54 : 0;
            shader.uniforms.lampPower = { value: tubes ? 1.75 * Math.sqrt(surface.stripPower) :
                mount?.kind === 'post' ? postPower : 0 };
            const band = surface.band;
            shader.uniforms.bandExtent = { value: band
                ? new THREE.Vector3(band.center, band.spread, band.slope) : new THREE.Vector3() };
            shader.uniforms.stripHeight = { value: surface.stripHeight };
            shader.uniforms.stripPower = { value: surface.stripPower * (design.gloss ?? .5) * .54 };
            shader.fragmentShader = `
                uniform bool station;
                uniform vec4 tubes, keyRegion, fillRegion, bounceRegion;
                uniform vec3 keyTint, fillTint, bounceTint, reflectionTint, panelColor, bandExtent, tubeMask;
                uniform float wallAmbient;
                uniform float pitch, wallTop, stripHeight, stripPower, fixtureCenter, lampPower, halfSeparation;
            ` + shader.fragmentShader.replace('#include <opaque_fragment>', ceramic);
        };
        // Align the plane with the cropped camera even when one
        // margin needs an extra pixel to reach the next vertex.
        const tiles = new THREE.Mesh(shape, finish);
        tiles.position.set((columns - width - 2 * left) / height, (height + 2 * top - rows) / height, 0);
        scene.add(tiles);
        const day = design.lighting === 'daylight';
        const sunset = design.lighting === 'sunset';
        const studio = design.lighting === 'studio';
        scene.environmentIntensity = night ? .1 : .22;
        scene.add(new THREE.HemisphereLight(day ? 0xe6f1ff : night ? 0x8ca7df : 0xfffaf5, 0xb8b4ac, night ? .48 : .94));
        const lamp = new THREE.DirectionalLight(sunset ? 0xffb068 : day ? 0xebf4ff : 0xfff6e7, night ? .93 : studio ? 1.36 : 1.94);
        lamp.position.set(sunset ? 2 : -.45, studio ? .24 : .85, 1.22);
        scene.add(lamp);
        // The camera moves with the export crop. A point light beside it
        // would slide a bright spot along the tiles. Keep this warm fill
        // diffuse and let the wall fixtures supply their own reflections.
        if (!studio) scene.add(new THREE.AmbientLight(night ? 0xffcc92 : 0xfff2d5, night ? .10 : .15));
    }, image.target);
}
