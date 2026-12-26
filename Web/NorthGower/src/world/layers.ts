// Layer zero is common to all three cameras. Keep extra geometry
// on the camera that needs it so the same surface never draws twice.
// The creek mirror inherits the driver's layers.
export const viewLayer = 1;
export const shadowLayer = 2;
export const reflectionLayer = 3;
