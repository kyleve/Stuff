import { MathUtils, PerspectiveCamera, Vector3 } from 'three';
import type { BaySign } from './bay-art.ts';

// Aim the camera from passenger eye level. Keep the same lens and viewpoint
// when a wallpaper grows beyond the 2,048 px GPU render target.
export function sceneCamera(view: BaySign['view'], aspect: number, wall: boolean, margin: number) {
    const camera = new PerspectiveCamera(40, aspect, .1, 260);
    const size = wall ? 1 + (margin - 1) * .095 : 1;
    if (view === 'led') {
        camera.position.z = 6;
        // Match the 2D proof at the default margin (1.32 cabinet heights).
        const halfHeight = wall ? Math.max(.91 * 1.32, 2.96 / aspect) * size : Math.max(.97, 2.63 / aspect);
        camera.fov = MathUtils.radToDeg(2 * Math.atan(halfHeight / 6));
    } else if (view === 'platform' || view === 'passenger' || view === 'across') {
        const portrait = Math.min(1, aspect / 1.4);
        let halfHeight: number;
        if (view === 'platform') {
            // The near end of the sign is larger and higher in the Powell photograph.
            camera.position.set(-4.094, -3.615, 8.63);
            camera.lookAt(wall ? 1.087 * portrait : -.42, wall ? -1.955 * portrait : 0, 0);
            halfHeight = .482;
        } else if (view === 'passenger') {
            camera.position.set(4.65, -2.55, 5.15);
            camera.lookAt(.78, wall ? -.72 * portrait : 0, 0);
            halfHeight = .39;
        } else {
            camera.position.set(-.36, -3.14, 17.6);
            camera.lookAt(0, wall ? -3.04 * portrait : 0, 0);
            halfHeight = .414;
        }
        // Widen only as far as required for all eight housing corners.
        // A landscape crop can be twelve times as wide as it is tall.
        camera.updateMatrixWorld();
        let fit = 0;
        for (const x of [-3.3, 3.3]) for (const y of [-.56, .56]) for (const z of [-.38, .03]) {
            const p = new Vector3(x, y, z).applyMatrix4(camera.matrixWorldInverse);
            fit = Math.max(fit, Math.abs(p.x) / (-p.z * aspect), Math.abs(p.y) / -p.z);
        }
        // On a phone the housing sets the minimum lens width. Apply the
        // requested margin to that width too, so every step reframes it.
        const framing = halfHeight * Math.min(1, 16 / (9 * aspect));
        const extent = wall ? Math.max(fit * 1.12, framing) * size : fit * 1.065;
        camera.fov = MathUtils.radToDeg(2 * Math.atan(extent));
    } else {
        // Preserve the original close-up in shared lightbox links.
        const distance = wall ? .35 + margin * .0457 : .336;
        camera.fov = MathUtils.radToDeg(2 * Math.atan(distance * Math.max(1 / aspect, .255)));
        camera.position.set(-3.8, -1.7, 9);
        camera.lookAt(-.36, 0, 0);
    }
    camera.updateProjectionMatrix();
    return camera;
}
