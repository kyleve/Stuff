import type { Stop } from '../index.ts';

// Timeline-only waypoints stay out of the modern inventory. The five
// former platforms with editable designs already live in the archive.
// Coordinates are approximate station centers, not surviving entrances.
// https://www.nycsubway.org/wiki/Abandoned_and_Disused_Stations
// https://www.nycsubway.org/wiki/Historical_Maps
type Site = [
    code: string, name: string, division: Stop['division'], line: string, borough: Stop['borough'],
    structure: string, year: number, closed: number, lat: number, lon: number, x: number, y: number,
];

const sites: Site[] = [
    ['BronxPark', '180 St-Bronx Park', 'IRT', 'Lenox - White Plains Rd', 'Bronx', 'Elevated', 1904, 1952, 40.84264, -73.87806, 254, 85],
    ['DyreShuttle', 'East 180 St-Shuttle', 'IRT', 'Dyre Av', 'Bronx', 'Embankment', 1941, 1957, 40.841, -73.8738, 282, 85.7],
    ['Myrtle', 'Myrtle Av-Gold St', 'BMT', '4th Av', 'Brooklyn', 'Subway', 1915, 1956, 40.6937, -73.9833, 312, 483],
    ['Cypress', 'Cypress Hills', 'BMT', 'Jamaica', 'Brooklyn', 'Elevated', 1893, 1917, 40.6898, -73.8735, 521, 354],
    ['Flatlands', 'Flatlands Av', 'BMT', 'Canarsie', 'Brooklyn', 'At Grade', 1908, 1920, 40.6427, -73.9010, 550, 518],
    ['AvL', 'Avenue L', 'BMT', 'Canarsie', 'Brooklyn', 'At Grade', 1908, 1920, 40.639, -73.8964, 550, 529],
    ['Pier', 'Canarsie Pier', 'BMT', 'Canarsie', 'Brooklyn', 'At Grade', 1908, 1920, 40.6334, -73.8886, 550, 540],
    ['Dean', 'Dean St', 'BMT', 'Franklin Shuttle', 'Brooklyn', 'Elevated', 1896, 1995, 40.6778, -73.9565, 416, 507],
    ['Consumers', 'Consumers Park', 'BMT', 'Franklin Shuttle', 'Brooklyn', 'Open Cut', 1905, 1928, 40.6659, -73.9614, 416, 554],
    ['Court', 'Court St', 'IND', '8th Av - Fulton St', 'Brooklyn', 'Subway', 1936, 1946, 40.6906, -73.9898, 265, 544],
    ['Fort', 'Fort Hamilton Pkwy', 'BMT', '6th Av - Culver', 'Brooklyn', 'Elevated', 1919, 1975, 40.64412, -73.98905, 364, 630],
    ['13Av', '13 Av', 'BMT', '6th Av - Culver', 'Brooklyn', 'Elevated', 1919, 1975, 40.64125, -73.98447, 383, 616],
    ['Metropolitan', 'Metropolitan Av', 'BMT', 'Jamaica', 'Queens', 'Elevated', 1918, 1985, 40.70239, -73.81722, 570, 286],
    ['QueensBlvd', 'Queens Blvd', 'BMT', 'Jamaica', 'Queens', 'Elevated', 1918, 1985, 40.7025, -73.81447, 583, 286],
    ['Sutphin', 'Sutphin Blvd', 'BMT', 'Jamaica', 'Queens', 'Elevated', 1918, 1977, 40.70167, -73.80778, 596, 286],
    ['160St', '160 St', 'BMT', 'Jamaica', 'Queens', 'Elevated', 1918, 1977, 40.70364, -73.79917, 609, 286],
    ['168St', '168 St', 'BMT', 'Jamaica', 'Queens', 'Elevated', 1918, 1977, 40.70556, -73.79444, 622, 286],
    ['Fair', 'World’s Fair', 'IND', 'World’s Fair', 'Queens', 'At Grade', 1939, 1940, 40.74275, -73.83776, 475, 170],
];

export const retired: Stop[] = sites.map(([gtfs, name, division, line, borough, structure, year, closed, lat, lon], i) => {
    const id = -100 - i;
    return { id, complex: id, gtfs, name, division, line, borough, structure, year, closed, lat, lon, routes: [] };
});

export const locations = new Map(sites.map(([code, , , , , , , , , , x, y]) => [code, { x, y }]));
