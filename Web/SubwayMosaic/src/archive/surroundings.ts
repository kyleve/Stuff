import { pairBends } from './geometry.ts';
import { onDiagram, type Position } from './landscape.ts';

type Coordinates = [number, number];

// Faint rail corridors help locate the interchanges. These are not
// selectable subway routes. Geographic bends follow simplified MTA GTFS
// shapes (https://www.mta.info/developers, Dec 2026) and PATH stop points
// (https://www.panynj.gov/content/dam/path/gtfs/PATH_GTFS.zip).
function corridor(plan: Coordinates[], survey: Coordinates[]) {
    const a = plan.map(([x, y]) => onDiagram(x, y));
    const b = survey.map(([x, y]) => ({ x, y }));
    return [
        { diagram: a[0], geographic: b[0] },
        ...pairBends(a, b, () => 4),
        { diagram: a.at(-1)!, geographic: b.at(-1)! },
    ];
}

export const railways = [
    // Penn Station and Grand Central Madison to Woodside.
    corridor([[-60, 323], [233, 323], [256, 300], [312, 300], [370, 242]],
        [[184.5, 183.4], [217.7, 199.4], [221, 200.6], [232.2, 206.5], [246.8, 208.8],
            [251.6, 208], [262, 203], [278.5, 199], [280.7, 199.1], [282.6, 200.1], [286.5, 204.2]]),
    corridor([[211, 284], [192, 284], [192, 247], [254, 247], [307, 300]],
        [[231.5, 194.8], [235.1, 188.5], [238.7, 186.7], [240.7, 186.7], [252.5, 193.3], [264.7, 201.7]]),
    corridor([[370, 242], [517, 95]], [[286.5, 204.2], [292.5, 211], [295.5, 212.1], [325.1, 200.5],
        [336.1, 195.4], [342.9, 190.9], [352.2, 187.5], [354.9, 187.3], [369.1, 188.9], [386.7, 186.9]]),
    // Main Line and Atlantic Branch meet at Jamaica.
    corridor([[370, 242], [516, 242], [561, 287], [578, 287]],
        [[286.5, 204.2], [293.8, 212.1], [301.5, 216.3], [334, 232.3], [350.4, 250.6], [353.5, 251.6], [358.3, 250.4]]),
    corridor([[578, 287], [685, 180]], [[358.3, 250.4], [364, 248.1], [390.1, 239.8]]),
    corridor([[578, 287], [743, 287]], [[358.3, 250.4], [362.2, 249], [367.1, 252.2], [371.3, 258.6], [391.4, 274.9]]),
    corridor([[357, 535], [390, 535], [444, 481], [505, 481], [505, 360], [578, 287]],
        [[231.3, 266.4], [249.2, 271.4], [287.9, 274.4], [292.3, 274.1], [299.2, 272.5], [358.3, 250.4]]),
    // Metro-North along Park Avenue, then the Hudson and Harlem lines.
    corridor([[211, 284], [192, 284], [192, 169]], [[230.2, 197], [259.1, 144.8]]),
    corridor([[192, 169], [192, 137], [159, 104], [119, 104], [93, 78], [93, 56], [37, 56], [37, -28]],
        [[259.1, 144.8], [262.1, 139.6], [266.9, 136.5], [269.3, 131.6], [263.9, 120.4], [265.2, 112.8],
            [268.9, 102.8], [274.4, 94.9], [282.5, 80.6], [281.2, 76.2], [274.3, 73.8], [271.3, 69.6], [278.1, 46]]),
    corridor([[192, 169], [192, 138], [258, 72], [258, -28]],
        [[259.1, 144.8], [262.1, 139.6], [269.1, 132.4], [281.6, 120.2], [292.5, 95],
            [297.9, 86.1], [306.8, 79.6], [309.4, 75.4], [315.2, 58.6], [325.9, 37.9]]),
    // PATH to 33 Street and the World Trade Center.
    corridor([[-38, 388], [124, 388], [136, 376], [136, 330]],
        [[190.6, 214.1], [207.4, 217.1], [213.5, 215.8], [221.7, 200.9]]),
    corridor([[-40, 479], [121, 479]], [[188.2, 233.2], [203.7, 237.3]]),
];

type PlaceKind = 'borough' | 'water' | 'park' | 'beach' | 'rail';

function label(text: string, type: PlaceKind, a: Coordinates, b: Coordinates, angle = 0, bearing = 0) {
    const position: Position = { diagram: onDiagram(...a), geographic: { x: b[0], y: b[1] } };
    return { text, type, position, angle, bearing };
}

export const places = [
    label('Manhattan', 'borough', [139, 222], [237.2, 174], 0, -61),
    label('The Bronx', 'borough', [121, 2], [342, 56]),
    label('Queens', 'borough', [430, 276], [367, 210]),
    label('Brooklyn', 'borough', [508, 548], [276, 309]),
    label('Staten Island', 'borough', [96, 604], [99, 377]),
    label('Hudson River', 'water', [14, 333], [201, 185], 90, -61),
    label('East River', 'water', [246, 333], [230, 211], 90, -43),
    label('Harlem River', 'water', [106, 104], [264, 103], 45, -63),
    label('Jamaica Bay', 'water', [610, 516], [334, 335]),
    label('Atlantic Ocean', 'water', [596, 738], [327, 391]),
    label('Central Park', 'park', [177, 218], [246, 155.5], -90, -61),
    label('Van Cortlandt Park', 'park', [127, 18], [299, 53]),
    label('Bronx Park', 'park', [232, 70], [307, 94], -90, -75),
    label('Pelham Bay Park', 'park', [402, 28], [360, 86], 45),
    label('Prospect Park', 'park', [347, 554], [235, 286], 45, -55),
    label('Flushing Meadows Corona Park', 'park', [499, 167], [332, 209], 45, -72),
    label('Forest Park', 'park', [535, 336], [325, 246], -45),
    label('The Battery', 'park', [130, 490], [201, 247], 45),
    label('Rockaway Beach', 'beach', [685, 519], [385, 361], -45, -7),
    label('Coney Island Beach', 'beach', [513, 747], [230, 379], -45),
    label('Brighton Beach', 'beach', [543, 717], [242, 378], -45),
    label('Penn|Station', 'rail', [95, 327.4], [216, 201]),
    label('Grand Central', 'rail', [222, 285.5], [230, 192]),
    label('Atlantic Terminal', 'rail', [372, 539], [233, 268]),
    label('LIRR', 'rail', [320, 286], [265, 205], -45, -12),
    label('Metro-North', 'rail', [189, 192], [250, 160], -90, -61),
    label('PATH', 'rail', [42, 386], [196, 217]),
];
