import { MathUtils, PerspectiveCamera } from 'three';
import type { BaySign } from './bay-art.ts';

// Keep the same viewpoint when a wallpaper spans multiple GPU render tiles.
export function sceneCamera(view: BaySign['view'], aspect: number, wall: boolean, margin: number) {
    const camera = new PerspectiveCamera(40, aspect, .1, 260);
    const size = wall ? 1 + (margin - 1) * .095 : 1;
    if (view === 'led') {
        camera.position.z = 6;
        // Match the 2D proof at the default margin (1.32 cabinet heights).
        const halfHeight = wall ? Math.max(.91 * 1.32, 2.96 / aspect) * size : Math.max(.97, 2.63 / aspect);
        camera.fov = MathUtils.radToDeg(2 * Math.atan(halfHeight / 6));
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
