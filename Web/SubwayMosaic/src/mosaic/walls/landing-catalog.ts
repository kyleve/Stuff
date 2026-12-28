import { passagePitch as pitch } from './geometry.ts';

const commons = 'https://commons.wikimedia.org/wiki/File:';

export const landingWalls = {
    greenpointLanding: {
        title: 'Greenpoint Av · Crossover', photo: commons + 'Greenpoint_Av_mezzanine_vc.jpg',
        glaze: '#f2d9bd', tubeHeight: .58, above: 2.55, below: 1,
        fixture: {
            kind: 'tubes', height: 1.86 * pitch, period: 11 * pitch, gap: 2.06 * pitch,
            radius: .114 * pitch, separation: .29 * pitch, offset: 3.54 * pitch,
            reflection: { course: .06, falloff: 2.6 },
        },
    },
} as const;

export type LandingWall = keyof typeof landingWalls;

export function isLandingWall(key: string): key is LandingWall {
    return Object.hasOwn(landingWalls, key);
}
