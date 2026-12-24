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
    school: landmark('North Gower/Marlborough Public School', -638.6, 1250.7),
    grocery: landmark('Mulligan’s Grocery', -426.2, 556.5),
    craigHouse: landmark('Thomas Craig House', -376.8, 671.2),
    church: landmark('North Gower United Church', -335.1, 772),
    balconyHouse: landmark('Balcony at Roger Stevens', -413.9, 683.3),
    gabledCottage: landmark('Gabled cottage', -404.4, 692.4),
    stoneHall: landmark('Stone hall', -394.1, 710.9),
    wrapPorch: landmark('Wraparound porch', -342, 700),
    brickAnnex: landmark('Red brick annex', -334.8, 719.5),
    galleryHouse: landmark('Brick house at Church Street', -324.5, 732),
    gallery: landmark('Glazed porch at Church Street', -330.2, 737.1),
};

const names = Object.keys(landmarks) as (keyof typeof landmarks)[];
export const landmarkNames = new Map(names.map(name => [landmarks[name], name]));
