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
    picnicShelter: landmark('Shelter by the play structure', 85.4, 741.3),
    ballHouse: landmark('Hip roof by the second diamond', 143, 781.8),
    ballStore: landmark('Red store by the ball field', 163.1, 795.4),
    ballPorch: landmark('Open side of the ball field store', 161, 791.6),
    taylorHall: landmark('Alfred Taylor Recreation Centre', 9.9, 814.7),
    echoSpan: landmark('Long arched shed by the field', -184.5, -1209.5),
    echoWest: landmark('West arch in the upper yard', -166.7, -1325.9),
    echoSouth: landmark('Wide storage shed above the lane', -162.1, -1275.1),
    echoLocker: landmark('Storage unit beside the lane', -155, -1223.1),
    echoStore: landmark('Small shed by the trees', -147.5, -1211.8),
    echoEast: landmark('Low arch behind the bins', -130, -1284.7),
    echoNorth: landmark('High gable beyond the trailers', -127.8, -1352.9),
    echoShop: landmark('Workshop at the gravel entrance', -118.8, -1225.5),
    echoSouthBin: landmark('Grain bin by the entrance', -89.7, -1252.8),
    echoNorthBin: landmark('Grain bin north of the entrance', -88.9, -1260.6),
    strattonBarn: landmark('High barn opposite the rail opening', -31.2, -1121.7),
    strattonByre: landmark('Short barn on the rise before Stratton', -56.8, -1101.1),
    strattonShed: landmark('Long shed facing the north driveway', -47.2, -1161.3),
    strattonStore: landmark('Low gabled farm store', -33.2, -1151.9),
    strattonShop: landmark('Farm workshop and twin lean-tos', -33.5, -1090.9),
    strattonRear: landmark('Shed behind the high barn', -14.1, -1124.3),
    strattonLocker: landmark('Narrow storage building by the shed', -29.2, -1160),
    highwayBarn: landmark('Gambrel barn north of Russvern', -226.7, -289.1),
    highwaySilo: landmark('Prince of Wales silo', -233.4, -319.1),
    highwayShed: landmark('Prince of Wales implement shed', -226.4, -230.4),
    hillHouse: landmark('Farmhouse behind the school', -657.7, 1345.6),
    hillBarn: landmark('Church Street barn', -701.7, 1363.5),
    hillSilo: landmark('West silo behind the school', -707.4, 1373),
    hillBin: landmark('Church Street grain bin', -688.7, 1387.9),
    hillShed: landmark('Church Street implement shed', -738.1, 1406.9),
    school: landmark('North Gower/Marlborough Public School', -638.6, 1250.7),
    doubleGallery: landmark('Stacked galleries opposite Perkins', -486.8, 668.5),
    whiteGable: landmark('White gable at the turn lane', -471.7, 656.3),
    lumber: landmark('Perkins Lumber', -457.6, 708),
    fireHall: landmark('North Gower Fire Station 83', -561.7, 762.1),
    westOffice: landmark('Office next to Station 83', -591.9, 775.4),
    townHall: landmark('Former North Gower Township Hall', -505, 518.7),
    library: landmark('North Gower branch library', -511.4, 507.4),
    plaza: landmark('Church Street plaza', -400.7, 764.7),
    kelly: landmark('Kelly House', -561.8, 522.3),
    beggs: landmark('Beggs House', -375.7, 629.4),
    creekHouse: landmark('Brick house by Stevens Creek', -345.9, 791.1),
    oldGarage: landmark('Garage opposite the library', -547.7, 540.3),
    cornerInn: landmark('Hipped brick storefront opposite Andrew', -470.1, 622.3),
    gambrelCottage: landmark('Gambrel cottage at Andrew', -432.9, 609.1),
    pairedHips: landmark('Recessed veranda on Fourth Line', -419.2, 619.2),
    grocery: landmark('Mulligan’s Grocery', -426.2, 556.5),
    craigHouse: landmark('Thomas Craig House', -376.8, 671.2),
    serviceGarage: landmark('Rear garage at the workshop', -562.3, 1131.2),
    redGarage: landmark('Garage behind the red veranda', -559.2, 1158.1),
    workshop: landmark('Church Street workshop', -539.8, 1123.3),
    screened: landmark('White screened porch', -534.3, 1146.4),
    veranda: landmark('Red house by the fence', -544.9, 1168.5),
    bay: landmark('Two-storey bay by the workshop', -516.9, 1109),
    trinity: landmark('Holy Trinity Anglican Church', -426.3, 1098.6),
    church: landmark('North Gower United Church', -335.1, 772),
    twinDoors: landmark('Double doors at Fourth Line', -398.6, 644.8),
    pizzeria: landmark('Pizza shop at Fourth Line', -410.6, 633),
    kitchen: landmark('Low kitchen behind the pizza shop', -400, 623),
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
