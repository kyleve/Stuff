import * as THREE from 'three';
import type { BaySign } from '../bay/bay-art.ts';
import type { Lighting } from '../../rendering/lighting.ts';

const exposure: Record<Lighting, number> = { station: 1.18, daylight: .56, sunset: .9, studio: .74, night: 1.43 };

export function blindMaterial(sign: BaySign, map: THREE.Texture, emission: THREE.Texture) {
    return new THREE.MeshStandardMaterial({
        map, color: 0xc3c4c1, roughness: .83, metalness: .04, alphaTest: .48,
        emissiveMap: emission, emissive: sign.style === 'pcc' ? 0xffdeca : 0xf1f2ff,
        emissiveIntensity: exposure[sign.lighting ?? 'station'],
    });
}
