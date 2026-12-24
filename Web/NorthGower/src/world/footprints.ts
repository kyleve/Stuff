import outlines from './data/buildings.json' with { type: 'json' };

export { outlines };
export type Footprint = typeof outlines[number];

// The survey extract uses centres as keys. Surface a changed or duplicate
// key during import so a data refresh can't silently erase a town landmark.
function landmark(name: string, x: number, z: number) {
    const matches = outlines.filter(h => h.x === x && h.z === z);
    if (matches.length !== 1) throw new Error('Expected one building for ' + name + ', found ' + matches.length);
    return matches[0];
}

export const landmarks = {
    grocery: landmark('Mulligan’s Grocery', -426.2, 556.5),
    craigHouse: landmark('Thomas Craig House', -376.8, 671.2),
    church: landmark('North Gower United Church', -335.1, 772),
};
