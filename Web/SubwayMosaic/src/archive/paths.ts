// Edges are consecutive stations in MTA's weekday GTFS schedules
// https://rrgtfsfeeds.s3.amazonaws.com/gtfs_subway.zip, version 20261028.
// Pick the most frequent trips until every daytime route and branch is
// covered, then replace express jumps with their local sequence. Split at
// junctions or changes in service. This yields 483 undirected edges.
//
// A polyline includes stations passed by expresses. Use inventory.routes
// for services that actually stop. The three S shuttles stay disconnected.
function line(routes: string, waypoints: string) {
    return { routes: [...routes], stops: waypoints.split(' ') };
}

// Where the PDF separates rush-hour expresses, keep the local path
// under every skipped stop. The pair converges at the last waypoint.
function expressPair(route: string, waypoints: string) {
    return { routes: [route, route + 'X'], stops: waypoints.split(' ') };
}

// Stops served by 6X and 7X on weekdays within those parallel runs.
// A station appears once in the archive even where both symbols appear.
export const expressStops = new Set(('601 602 603 604 606 607 608 613 619 ' +
    '701 702 707 710 711 712 713 714 715 716 718').split(' '));

export const lines = [
    line('1', '101 103 104 106 107 108 109 110 111 112 113 114 115 116 117 118 119 120'),
    line('123', '120 121 122 123 124 125 126 127 128 129 130 131 132 133 134 135 136 137'),
    line('23', '120 227 226 225 224'),
    line('1', '137 138 139 142'),
    line('23', '137 228 229 230 231 232 233 234'),
    line('2', '201 204'),
    line('25', '204 205 206 207 208 209 210 211 212 213'),
    line('25', '213 214 215 216 217 218 219 220 221 222'),
    line('5', '213 505 504 503 502 501'),
    line('2', '222 224'),
    line('5', '222 416'),
    line('3', '224 302 301'),
    line('2345', '234 235 236 237 238 239'),
    line('45', '234 423 420 419 418 640'),
    line('25', '239 241 242 243 244 245 246 247'),
    line('34', '239 248 249 250'),
    line('3', '250 251 252 253 254 255 256 257'),
    line('4', '401 402 405 406 407 408 409 410 411 412 413 414 415 416'),
    line('45', '416 621'),
    expressPair('6', '601 602 603 604 606 607 608 609 610 611 612 613 614 615 616 617 618 619 621'),
    line('456', '621 622 623 624 625 626 627 628 629 630 631 632 633 634 635 636 637 638 639 640'),
    expressPair('7', '701 702 705 706 707 708 709 710 711 712 713 714 715 716 718 719'),
    line('7', '719 720 721 723 724 725 726'),
    line('S', '901 902'),
    line('A', 'A02 A03 A05 A06 A07 A09'),
    line('AC', 'A09 A10 A11 A12 A14'),
    line('ABCD', 'A14 A15 A16 A17 A18 A19 A20 A21 A22 A24'),
    line('BD', 'A14 D13 D12 D11 D10 D09 D08 D07 D06 D05 D04 D03'),
    line('AC', 'A24 A25'),
    line('BD', 'A24 D14'),
    line('ACE', 'A25 A27 A28 A30 A31 A32 A33 A34'),
    line('E', 'A25 D14'),
    line('AC', 'A34 A36 A38 A40 A41'),
    line('E', 'A34 E01'),
    line('AC', 'A41 A42'),
    line('F', 'A41 F18 F16 F15 F14 D21'),
    line('F', 'A41 F20'),
    line('AC', 'A42 A43 A44 A45 A46 A47 A48 A49 A50 A51 A52 A53 A54 A55'),
    line('G', 'A42 F20'),
    line('G', 'A42 G36 G35 G34 G33 G32 G31 G30 G29 G28 G26 G24 G22'),
    line('A', 'A55 A57 A59 A60 A61'),
    line('A', 'A61 A63 A64 A65'),
    line('A', 'A61 H01 H02 H03 H04'),
    line('M', 'B08 B06 B04 G20'),
    line('M', 'B08 B10 D15'),
    line('Q', 'B08 Q03 Q04 Q05'),
    line('Q', 'B08 R14'),
    line('D', 'D01 D03'),
    line('BD', 'D14 D15'),
    line('E', 'D14 F12'),
    line('BDFM', 'D15 D16 D17 D18 D19 D20 D21'),
    line('F', 'D15 F12'),
    line('BD', 'D21 D22 R30'),
    line('M', 'D21 M18'),
    line('BQ', 'D26 D25 D24 R30'),
    line('BQ', 'D26 D27 D28 D29 D30 D31 D32 D33 D34 D35 D37 D38 D39 D40'),
    line('S', 'D26 S04 S03 S01'),
    line('Q', 'D40 D41 D42'),
    line('FQ', 'D42 D43'),
    line('F', 'D42 F39 F38 F36 F35 F34 F33 F32 F31 F30 F29 F27'),
    line('D', 'D43 B23 B22 B21 B20 B19 B18 B17 B16 B15 B14 B13 B12 R36'),
    line('N', 'D43 N10 N09 N08 N07 N06 N05 N04 N03 N02 R41'),
    line('F', 'F01 F02 F03 F04 F05'),
    line('EF', 'F05 F06 F07 G08'),
    line('E', 'F05 G07 G06'),
    line('EF', 'F12 F11 F09 G21'),
    line('FG', 'F20 F21 F22 F23 F24 F25 F26 F27'),
    line('EJZ', 'G05 G06'),
    line('JZ', 'G06 J12 J13 J14 J15 J16 J17 J19 J20 J21 J22 J23 J24 J27 J28 J29 J30 J31 M11'),
    line('EFMR', 'G08 G09 G10 G11 G12 G13 G14 G15 G16 G18 G19 G20'),
    line('EFR', 'G20 G21'),
    line('R', 'G21 R11'),
    line('A', 'H04 H06 H07 H08 H09 H10 H11'),
    line('AS', 'H04 H12 H13 H14 H15'),
    line('L', 'L01 L02 L03 L05 L06 L08 L10 L11 L12 L13 L14 L15 L16 L17 L19 L20 L21 L22 L24 L25 L26 L27 L28 L29'),
    line('M', 'M01 M04 M05 M06 M08 M09 M10 M11'),
    line('JMZ', 'M11 M12 M13 M14 M16 M18'),
    line('JZ', 'M18 M19 M20 M21 M22 M23'),
    line('NW', 'R01 R03 R04 R05 R06 R08 R09 R11'),
    line('NRW', 'R11 R13 R14'),
    line('NQRW', 'R14 R15 R16 R17 R18 R19 R20 R21 R22'),
    line('NQ', 'R22 Q01 R30'),
    line('RW', 'R22 R23 R24 R25 R26 R27'),
    line('R', 'R27 R28 R29 R30'),
    line('DNR', 'R30 R31 R32 R33 R34 R35 R36'),
    line('NR', 'R36 R39 R40 R41'),
    line('R', 'R41 R42 R43 R44 R45'),
];
