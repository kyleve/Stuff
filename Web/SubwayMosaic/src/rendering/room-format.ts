// The baker samples each cube face from smooth to rough. Each sample
// stores one log-scaled byte because the editor's room is neutral.
export const roomFormat = {
    levels: [256, 128, 64, 32, 16, 8],
    maxSide: 32,
    logScale: 64,
};
