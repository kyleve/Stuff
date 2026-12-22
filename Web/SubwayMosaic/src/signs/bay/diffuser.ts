import * as THREE from 'three';
import { random } from '../../rendering/geometry.ts';
import { texture } from '../../rendering/scene-parts.ts';

// Bake the broad light field at the surface of the plastic. The full-size
// artwork modulates the transmitted light, keeping the ink and icons sharp.
function transmission(fluorescent: boolean) {
    const sheet = document.createElement('canvas');
    sheet.width = 768;
    sheet.height = 128;
    const { width, height } = sheet;
    const ctx = sheet.getContext('2d')!;
    const image = ctx.createImageData(width, height);
    const rand = random(594);
    for (let y = 0; y < height; y++) {
        const v = (y + .5) / height;
        const top = 1 / (1 + ((v - .31) / .33) ** 2);
        const bottom = 1 / (1 + ((v - .72) / .37) ** 2);
        for (let x = 0; x < width; x++) {
            const u = (x + .5) / width;
            // Light falls off behind the lip. The ends of the tubes and
            // their sockets show through the older BART acrylic.
            const rim = Math.min(Math.min(u, 1 - u) * 7, Math.min(v, 1 - v));
            const edge = Math.max(0, 1 - rim * 7);
            let power = .94 - .32 * edge ** 2;
            if (fluorescent) {
                const gap = .1 / (1 + ((u - .34) / .027) ** 2)
                    + .07 / (1 + ((u - .68) / .036) ** 2);
                power *= .74 + (.25 - .06 * u - gap) * top + (.16 - gap) * bottom;
            }
            const light = power * 255 + (rand() + rand() - 1) * 6;
            const i = 4 * (y * width + x);
            image.data[i] = .94 * light;
            image.data[i + 1] = .97 * light;
            image.data[i + 2] = light;
            image.data[i + 3] = 255;
        }
    }
    ctx.putImageData(image, 0, 0);
    return texture(sheet);
}

export function diffuser(map: THREE.Texture, kind: 'fluorescent' | 'uniform') {
    const fluorescent = kind === 'fluorescent';
    return new THREE.MeshStandardMaterial({
        map, color: 0x787878, roughness: .47, envMapIntensity: .28,
        lightMap: transmission(fluorescent), lightMapIntensity: fluorescent ? 12.25 : 11.7,
        emissiveMap: map, emissive: 0xffffff, emissiveIntensity: fluorescent ? .4 : .24,
    });
}
