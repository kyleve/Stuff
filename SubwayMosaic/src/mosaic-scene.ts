import * as THREE from 'three';
import { capture } from './capture.ts';
import type { Design } from './design.ts';
import type { Painting } from './paint.worker.ts';

export function photographTiles(image: Painting, heights: Uint8ClampedArray<ArrayBuffer>, design: Design) {
    const { width, height, aspect, pieces } = image;
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const target = canvas.getContext('2d')!;
    // An orthographic lens keeps the projected cuts on exactly the pixels
    // the worker recorded for the paintbrush, regardless of tile thickness.
    const ratio = width / height;
    const camera = new THREE.OrthographicCamera(-ratio, ratio, 1, -1, .1, 80);
    camera.position.z = 5;
    const rendered = capture(target, camera, false, scene => {
        const face = new THREE.DataTexture(new Uint8Array(image.pixels.buffer), width, height);
        face.colorSpace = THREE.SRGBColorSpace;
        const relief = new THREE.DataTexture(new Uint8Array(heights.buffer), width, height, THREE.RedFormat);
        for (const map of [face, relief]) {
            map.flipY = true;
            map.magFilter = map.minFilter = THREE.LinearFilter;
            map.needsUpdate = true;
        }
        // Displace a bounded mesh for the large courses. Use the same
        // full-resolution relief for bevels narrower than the mesh spacing.
        const step = Math.max(2, Math.max(width, height) / 768);
        const shape = new THREE.PlaneGeometry(2 * ratio, 2, Math.ceil(width / step), Math.ceil(height / step));
        const finish = new THREE.MeshStandardMaterial({
            map: face, alphaTest: .5, displacementMap: relief, displacementScale: .008,
            bumpMap: relief, bumpScale: Math.min(2.5, .00155 * height), roughness: .5 - (design.gloss ?? .5) * .32,
        });
        // Station light is already painted into the tile colors. Balance
        // the warm fill against that reference in linear space, and let
        // other environments illuminate the surface at their own exposure.
        finish.onBeforeCompile = shader => {
            shader.uniforms.station = { value: (design.lighting ?? 'station') === 'station' };
            shader.fragmentShader = 'uniform bool station;\n' + shader.fragmentShader.replace(
                '#include <opaque_fragment>',
                `
                vec3 enamel = station
                    ? mix(diffuseColor.rgb, totalDiffuse * vec3(.915, .94, .98), .55)
                    : totalDiffuse;
                // Reject the broad room reflection that turns cobalt gray.
                outgoingLight = enamel + max(vec3(0.), totalSpecular - vec3(.045)) * .85;
                #include <opaque_fragment>
                `,
            );
        };
        scene.add(new THREE.Mesh(shape, finish));
        const night = design.lighting === 'night';
        const day = design.lighting === 'daylight';
        const sunset = design.lighting === 'sunset';
        const studio = design.lighting === 'studio';
        scene.environmentIntensity = night ? .1 : .22;
        scene.add(new THREE.HemisphereLight(day ? 0xe6f1ff : night ? 0x8ca7df : 0xfffaf5, 0xb8b4ac, night ? .48 : .94));
        const lamp = new THREE.DirectionalLight(sunset ? 0xffb068 : day ? 0xebf4ff : 0xfff6e7, night ? .93 : studio ? 1.36 : 1.94);
        lamp.position.set(sunset ? 2 : -.45, studio ? .24 : .85, 1.22);
        scene.add(lamp);
        if (!studio) {
            const reflection = new THREE.PointLight(night ? 0xffcc92 : 0xfff2d5, night ? .86 : 1.25, 5);
            reflection.position.set(-.45 * ratio, .9, 1.55);
            scene.add(reflection);
        }
    });
    if (!rendered) return null;
    const pixels = target.getImageData(0, 0, width, height).data;
    canvas.width = 0;
    return { pixels, width, height, aspect, pieces };
}
