// These are passenger corridors, not train schedules. Today's colors help
// locate a line on the map even when that train did not yet exist. A section
// starts when subway passengers could use it, including surface stretches
// of a subway route. Earlier independent elevated service is outside the map.
export const firstYear = 1904;
export const today = 2026; // Match the station inventory and GTFS release.
export type DateMark = 'opening' | number;

type Color = '1' | '4' | '7' | 'A' | 'D' | 'G' | 'J' | 'L' | 'N' | 'S';

type Period = [from: DateMark, until?: number];

// A reopened stretch is the same piece of track. When someone jumps over
// a closure, the rails can stay in place without a second set fading in.
function section(from: DateMark, route: Color, via: string, until?: number, ...later: Period[]) {
    const periods: Period[] = [[from, until], ...later];
    const codes = via.split(' ').map(code => code.replaceAll('_', ' '));
    return { periods, route, codes };
}

// Each regular tick shows year end. The first tick precedes the November
// 1904 extensions. A closure removes service in the year it takes effect.
export function running({ periods }: ReturnType<typeof section>, date: DateMark) {
    return periods.some(([from, until]) => {
        if (date === 'opening') return from === 'opening';
        return (from === 'opening' || from <= date) && (until === undefined || date < until);
    });
}

const eastSide = '640 Worth_St 639 638 637 636 635 18_St 634 633 632';
const jamaica = 'M18 M16 M14 M13 M12 M11 J31 J30 J29 J28 J27 J24 J23 J22 J21 J20';
const bridge = 'Q01 Myrtle R30';
const culver = 'B12 Fort 13Av F29';
const franklin = 'S01 Dean S03 S04 Consumers D26';

export const sections = [
    // IRT. The first subway crossed 42 St. The Penn Station shuttle
    // opened separately in 1917. In 1918 the two spines of the H took
    // over the through traffic and only the crosstown shuttle remained.
    // https://www.nytransitmuseum.org/subway-day/
    // https://www.nycsubway.org/wiki/IRT_Division_Timeline
    // https://www.nycsubway.org/wiki/IRT_H_System_Opens_(1918)
    section('opening', '1', 'Old_City_Hall ' + eastSide + ' 901 902 126', 1918),
    section('opening', '1', '126 125 124 123 122 121 91_St 120 119 118 117 116 115 114'),
    section(1904, '1', '114 113'),
    section(1904, '1', '120 227 226 225 224 302'),
    section(1905, '1', '224 222 221 220 219 218 217 216 215 214'),
    section(1905, '1', '214 BronxPark', 1952),
    section(1905, '1', '640 418 419 420 South_Ferry_(loop)', 1918),
    section(1906, '1', '113 112 111 110 109 108 107'),
    section(1907, '1', '107 106'),
    section(1908, '1', '106 104 103 101'),
    section(1908, '1', '420 423 233 234', 1919),
    section(1908, '1', '234 235'),
    section(1915, '7', '723 721'),
    section(1916, '7', '721 720 719 718'),
    section(1917, '7', '718 716 715 714 713 712 711 710 709 708 707 706'),
    section(1917, '1', '214 213 212 211 210 209 208 207 206 205 204'),
    section(1917, '4', '415 414 413 412 411 410 409 408 407 406'),
    section(1917, '1', '127 128'),
    section(1918, '1', '126 127'),
    section(1918, '1', '128 129 130 131 132 133 134 135 136 137 228 229 230'),
    section(1918, 'S', '901 902'),
    section(1918, '4', 'Old_City_Hall 640', 1945),
    section(1918, '4', eastSide + ' 631 630 629 628 627 626 625 624 623 622 621 416 415'),
    section(1918, '4', '406 405 402 401'),
    section(1918, '4', '621 619'),
    section(1918, '4', '416 222'),
    section(1918, '4', '640 418 419 420'),
    section(1918, '4', '420 South_Ferry_(loop)', 1977),
    // The 1 ran through Cortlandt for years before the station returned.
    // Sandy put the old South Ferry platform back into passenger service.
    // https://www.mta.info/document/18981
    // https://en.wikipedia.org/wiki/South_Ferry/Whitehall_Street_station
    section(1918, '1', '137 138 139', 2001, [2002]),
    section(1918, '1', '139 South_Ferry_(loop)', 2001, [2002, 2009], [2013, 2017]),
    section(2009, '1', '139 142', 2012, [2017]),
    section(1919, '4', '420 423 234'),
    section(1919, '1', '230 231 232 233 234'),
    section(1919, '4', '619 618 617 616 615 614 613'),
    section(1920, '4', '613 612 611 610 609 608 607 606 604 603 602 601'),
    section(1920, '1', '204 201'),
    section(1920, '1', '235 236 237 238 239 248 249 250 251 252 253 254 255'),
    section(1920, '1', '239 241 242 243 244 245 246 247'),
    section(1922, '1', '255 256 257'),
    section(1925, '7', '706 705'),
    section(1926, '7', '723 724'),
    section(1927, '7', '724 725'),
    section(1927, '7', '705 702'),
    section(1928, '7', '702 701'),
    // The city used the old NYW&B platforms for a shuttle until the
    // through connection at East 180 St opened in 1957.
    // https://www.nycsubway.org/wiki/IRT_White_Plains_Road_Line
    section(1941, '4', 'DyreShuttle 505', 1957),
    section(1941, '4', '505 504 503 502 501'),
    section(1957, '4', '213 505'),
    section(1968, '1', '302 301'),

    // BRT / BMT. The Williamsburg Bridge trains reached the underground
    // Essex St terminal before the Centre St subway continued to Chambers.
    // https://nycsubway.org/wiki/BMT_Division_Timeline
    // https://www.nycsubway.org/wiki/BMT_Canarsie_Line
    // https://www.nycsubway.org/wiki/BMT_Myrtle_Avenue_Line
    section(1908, 'J', jamaica),
    section(1908, 'J', 'J20 Cypress', 1917),
    section(1908, 'J', 'J27 L24', 1968),
    section(1908, 'L', 'L24 L25 L26 L27 L28 L29'),
    section(1908, 'L', 'L29 Flatlands AvL Pier', 1920),
    section(1913, 'J', 'M18 M19 M20 M21'),
    // During the viaduct rebuild a shuttle still ran east of Myrtle-Wyckoff.
    // https://qns.com/2017/09/m-train-shuttle-queens-returns-saturday-work-continues-brooklyn-8-months/
    // https://www.cbsnews.com/newyork/news/m-train-service-returns-to-bushwick/
    section(1914, 'J', 'M11 M10 M09 M08', 2017, [2018]),
    section(1914, 'J', 'M08 M06 M05 M04 M01'),
    section(1915, 'J', 'M21 Myrtle', 1967),
    section(1915, 'N', 'Myrtle R30', 1917),
    section(1915, 'N', 'R30 R31 R32 R33 R34 R35 R36 R39 R40 R41'),
    section(1915, 'N', 'R41 N02 N03 N04 N05 N06 N07 N08 N09 N10'),
    // During reconstruction at Stillwell, Sea Beach turned at 86 St,
    // Brighton at Brighton Beach and Culver at Avenue X. West End remained.
    // https://erausa.org/pdf/bulletin/2000s/2002/2002-01-bulletin.pdf#page=18
    // https://erausa.org/pdf/bulletin/2000s/2005/2005-06-bulletin.pdf#page=1
    section(1915, 'N', 'N10 D43', 2001, [2005]),
    section(1920, 'N', 'D40 D41 D42 D43', 2002, [2004]),
    section(1931, 'D', 'F38 F39 D42', 2002, [2004]),
    section(1916, 'N', 'R41 R42 R43 R44'),
    section(1916, 'D', 'R36 B12 B13 B14 B15 B16 B17 B18 B19 B20 B21 B22'),
    section(1917, 'D', 'B22 B23 D43'),
    section(1917, 'J', 'J20 J19 J17 J16 J15 J14 J13'),
    section(1917, 'N', 'R20 R21 R22 Q01'),
    section(1917, 'N', bridge, 1988),
    section(1918, 'J', 'J13 J12'),
    section(1918, 'J', 'J12 Metropolitan QueensBlvd', 1985),
    section(1918, 'J', 'QueensBlvd Sutphin 160St 168St', 1977),
    section(1918, 'N', 'R20 R19 R18 R17 R16'),
    section(1918, 'N', 'R22 R23 R24 R25 R26 R27'),
    section(1919, 'N', 'R16 R15 R14'),
    // Astoria first ran through the Steinway Tunnel. The 60 St tunnel
    // initially ended at Queensboro Plaza. Through BMT service came in 1949.
    // https://www.nycsubway.org/wiki/BMT_Astoria_Line
    section(1917, '7', '718 R08', 1949),
    section(1917, 'N', 'R08 R06 R05 R04 R03 R01'),
    section(1920, 'N', 'R14 R13 R11 R09'),
    section(1949, 'N', 'R09 R08'),
    section(1920, 'N', 'R27 R28', 2013, [2014]),
    section(1920, 'N', 'R28 R29 R30'),
    section(1920, 'N', 'R30 D24 D25 D26 D27 D28 D29 D30 D31 D32 D33 D34 D35 D37 D38 D39 D40'),
    section(1920, 'S', franklin, 1998),
    section(1924, 'L', 'L02 L03 L05 L06 L08 L10 L11 L12 L13'),
    section(1925, 'N', 'R44 R45'),
    section(1928, 'L', 'L13 L14 L15 L16 L17 L19 L20 L21 L22 L24'),
    section(1931, 'L', 'L01 L02'),
    section(1931, 'J', 'M21 M22 M23'),
    section(1931, 'J', 'M23 R28', 2010),
    // Steel subway trains began running on the Culver in 1931. The
    // connector left a stub that lasted another 21 years as a shuttle.
    // https://www.nycsubway.org/wiki/BMT_Culver_Line
    section(1931, 'N', culver, 1954),
    section(1931, 'D', 'F29 F30 F31 F32 F33 F34 F35 F36 F38'),
    section(1954, 'S', culver, 1975),
    section(1955, 'N', 'R11 G21'),
    section(1999, 'S', 'S01 S03 S04 D26'),

    // IND. A track can predate a platform (23 St–Ely Av), and a pair
    // of terminals can predate the track between them (Church–Ditmas).
    // https://www.nycsubway.org/wiki/IND_Division_Timeline
    // https://www.nycsubway.org/wiki/IND_1939_Worlds_Fair_Line
    section(1932, 'A', 'A02 A03 A05 A06 A07 A09 A10 A11 A12 A14 A15 A16 A17 A18 A19 A20 A21 A22 A24 A25 A27 A28 A30 A31 A32 A33 A34 A36'),
    // https://www.metro-magazine.com/news/wtc-subway-station-reopens
    section(1932, 'A', 'A34 E01', 2001, [2002]),
    section(1933, 'A', 'A36 A38 A40 A41 F20 F21 F22 F23 F24 F25 F26 F27'),
    section(1933, 'D', 'A14 D13 D12 D11 D10 D09 D08 D07 D06 D05 D04 D03 D01'),
    section(1933, 'A', 'A25 D14 F12 F11 F09 G21 G20 G19 G18 G16 G15 G14'),
    section(1933, 'G', 'G21 G22', 2010),
    section(1933, 'G', 'G22 G24 G26 G28'),
    section(1936, 'D', 'D20 D21 F14 F15 F16 F18 A41'),
    section(1936, 'A', 'A32 D20', 1940),
    section(1936, 'A', 'A41 A42 A43 A44 A45 A46 A47 A48 A49 A50'),
    section(1936, 'S', 'Court A42', 1946),
    section(1936, 'A', 'G14 G13 G12 G11 G10 G09 G08 F07 F06'),
    section(1937, 'A', 'F06 F05 F04 F03 F02'),
    section(1937, 'G', 'G28 G29 G30 G31 G32 G33 G34 G35 G36 A42 F20'),
    section(1939, 'A', 'G08 Fair', 1940),
    section(1940, 'D', 'A24 D14 D15 D16 D17 D18 D19 D20'),
    section(1940, 'D', 'D15 F12'),
    section(1946, 'A', 'A50 A51'),
    section(1948, 'A', 'A51 A52 A53 A54 A55'),
    section(1950, 'A', 'F02 F01'),
    section(1954, 'D', 'F27 F29'),
    section(1956, 'A', 'A55 A57 A59 A60 A61 A63 A64 A65'),
    section(1956, 'A', 'A61 H01 H02 H03'),
    section(1956, 'A', 'H03 H04 H06', 2012, [2013]),
    section(1956, 'A', 'H04 H12 H13 H14 H15', 2012, [2013]),
    section(1956, 'A', 'H06 H07 H08 H09 H10'),
    section(1958, 'A', 'H10 H11'),

    // Chrystie St, bridge rebuilding, Archer Av and 63 St.
    // https://www.nycsubway.org/wiki/IND_6th_Avenue_Line
    // https://www.nycsubway.org/wiki/63rd_Street_Tunnel_and_the_Second_Avenue_Subway
    section(1967, 'D', 'D21 D22'),
    section(1967, 'D', 'D22 R30', 1986, [1988, 2001], [2004]),
    section(1968, 'D', 'D15 B10'),
    section(1968, 'D', 'D21 M18', 1976, [2010]),
    section(1988, 'A', 'F05 G07 G06 G05'),
    section(1988, 'J', 'J12 G06'),
    // Track replacement left a shuttle from Lexington Av to Queensbridge.
    // https://www.mta.info/document/119251
    // https://ny1.com/nyc/all-boroughs/news/2024/04/01/f-m-train-service-resumes-after-repairs
    section(1989, 'D', 'B10 B08', 2023, [2024]),
    section(1989, 'D', 'B08 B06 B04'),
    section(2001, 'D', 'B04 G20', 2023, [2024]),
    section(2001, 'N', 'Q01 R30'),
    // The post-Sandy H shuttle crossed the wye instead of Jamaica Bay.
    // https://www.nyc.gov/html/dot/downloads/pdf/2014-01-far-rockaway-traffic-study.pdf
    section(2012, 'S', 'H12 H06', 2013),
    section(2015, '7', '725 726'),
    section(2017, 'N', 'R14 B08 Q03 Q04 Q05'),
];
