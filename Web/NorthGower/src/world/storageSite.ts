import survey from './data/trailers.json' with { type: 'json' };

// The long axis points towards the hitch. The aerial survey resolves
// the roof outlines, but not the exact models or heights of the campers.
export const trailers = survey.map(([x, z, yaw, depth, width]) => ({
    x, z, yaw, depth, width, height: Math.min(3.46, 2.03 + depth * 0.135),
}));

export const storageSign = { x: -82.3, z: -1231.2, width: 3.58, depth: 0.28, height: 3.26, yaw: 1.84 };
