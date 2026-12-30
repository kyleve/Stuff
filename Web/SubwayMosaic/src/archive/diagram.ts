// The schematic uses a four-unit pitch. Runs lay out parallel ribbons
// from left to right (top to bottom across town). Include the expresses
// that pass through. The stopping pattern lives with the service data.
export interface Point { x: number; y: number }

export const diagram = new Map<string, Record<string, Point>>();
const pitch = 4;
const diagonal = Math.SQRT1_2 * pitch;

function run(x: number, y: number, dx: number, dy: number, routes: string | string[], codes: string) {
    const u = dy ? dx ? diagonal : pitch : 0;
    const v = dx ? dy ? -Math.sign(dx * dy) * diagonal : pitch : 0;
    for (const [i, code] of codes.split(' ').entries()) {
        const lanes: Record<string, Point> = {};
        for (const [j, route] of [...routes].entries()) {
            lanes[route] = { x: x + i * dx + j * u, y: y + i * dy + j * v };
        }
        diagram.set(code, lanes);
    }
}

function down(x: number, y: number, spacing: number, routes: string | string[], codes: string) {
    run(x, y, 0, spacing, routes, codes);
}

function across(x: number, y: number, spacing: number, routes: string | string[], codes: string) {
    run(x, y, spacing, 0, routes, codes);
}

// Broadway and Seventh Avenue. Line up the numbered streets with the
// same rows on Eighth, Sixth, Broadway and Lexington wherever possible.
down(62, 23, 9, '1', '101 103 104 106');
down(62, 68, 12, '1', '107 108 109 110 111');
down(62, 126, 1, '1', '112');
down(62, 147, 9, '1', '113 114 115 116');
down(62, 182, 8, '1', '117 118 119');
down(62, 214, 8, '123', '120 121 122 123');
down(62, 242, 1, '123', '124');
// The local meets the west edge of Central Park. The two expresses pass behind it.
run(74, 259, 1, 1, '123', '125');
run(97, 282, 1, 1, '123', '126');
down(108, 294, 30, '123', '127 128');
down(108, 338, 8, '123', '129 130 131 132');
down(108, 396, 13, '123', '133 134 135 136 137');
run(120, 480, 12, 12, '1', '138 139');
down(182, 518, 1, '1', '142');

// Central Park West and Eighth Avenue
down(40, 80, 12, 'A', 'A02 A03 A05 A06');
run(46, 122, 1, 1, 'A', 'A07');
run(54, 130, 1, 1, 'AC', 'A09');
run(67, 143, 5, 5, 'AC', 'A10 A11');
down(78, 158, 1, 'AC', 'A12');
down(78, 166, 8, 'ACBD', 'A14 A15');
down(78, 182, 8, 'ACBD', 'A16 A17 A18');
down(78, 214, 8, 'ACBD', 'A19 A20 A21 A22');
down(78, 259, 1, 'ACBD', 'A24');
down(78, 279, 15, 'ACE', 'A25 A27');
down(78, 324, 22, 'ACE', 'A28 A30');
down(78, 362, 1, 'ACE', 'A31');
down(136, 384, 1, 'ACE', 'A32');
down(136, 409, 13, 'ACE', 'A33 A34');
down(136, 448, 1, 'AC', 'A36');
down(148, 468, 1, 'E', 'E01');
across(208, 472, 60, 'CA', 'A38 A40');
across(148, 454, 1, '32', '228');
down(228, 468, 12, '23', '229 230');

// Lenox Avenue and the Bronx
down(142, 166, 8, '32', '224 225');
down(142, 182, 8, '32', '226 227');
across(120, 134, 16, '3', '301 302');
down(178, 23, 9, '4', '401 402 405 406 407 408 409 410 411 412 413 414');
across(190, 134, 1, '4', '415');
down(196, 150, 1, '45', '416');
down(216, 44, 1, 'D', 'D01');
down(194, 51, 8, 'BD', 'D03 D04 D05 D06 D07 D08 D09 D10');
across(174, 118, -70, 'BD', 'D11 D12');
down(86, 158, 1, 'BD', 'D13');
down(272, 5, 1, '2', '201');
down(272, 20, 7.3, '25', '204 205 206 207 208 209 210 211 212 213 214 215 216 217 218');
across(264, 130, -20, '25', '219 220 221 222');
down(306, 20, 11, '5', '501 502 503 504');
run(294, 67.7, -1, 1, '5', '505');
const pelham = ['6X', '6'];
run(381 - diagonal, 49 - diagonal, -7, 7, pelham, '601 602 603 604 606 607 608 609 610 611 612');
down(302, 127, 7, pelham, '613 614 615 616');
across(278, 150, -25, pelham, '617 618 619');

// Lexington, Second Avenue and the closed IRT platforms
down(196, 174, 8, '456', '621 622 623 624');
down(196, 214, 6, '456', '625 626 627 628');
down(196, 262, 17, '456', '629 630');
down(196, 294, 1, '456', '631');
down(196, 324, 11, '456', '632 633 634');
down(196, 362, 11, '456', '635 636 637');
down(196, 409, 13, '456', '638 639');
down(196, 439, 1, '456', '640');
down(196, 468, 12, '45', '418 419 420');
down(228, 200, 13, 'Q', 'Q05 Q04 Q03');
for (const [name, x, y] of [
    ['91 St', 62, 218], ['18 St', 204, 354], ['Worth St', 204, 429],
    ['Old City Hall', 213, 441], ['South Ferry (loop)', 172, 512],
] as const) diagram.set(name, { closed: { x, y } });

// Broadway, Sixth Avenue, the 42nd Street shuttle, the Flushing and Canarsie lines
across(208, 249, -32, 'RWN', 'R11 R13');
down(120, 262, 17, 'RWNQ', 'R14 R15');
down(120, 294, 1, 'RWNQ', 'R16');
run(137, 320, 1, 1, 'RWNQ', 'R17');
run(165, 348, 5, 5, 'RWNQ', 'R18 R19');
down(176, 362, 22, 'RWNQ', 'R20 R21 R22');
down(176, 422, 26, 'RW', 'R23 R24');
down(184, 422, 1, 'NQ', 'Q01');
down(176, 480, 12, 'RW', 'R25 R26');
across(182, 496, 1, 'WR', 'R27');
across(110, 266, 1, 'DBE', 'D14');
across(176, 270, 32, 'FE', 'F12 F11');
down(156, 262, 1, 'M', 'B10');
down(148, 279, 15, 'BDMF', 'D15 D16');
down(148, 320, 32, 'BDMF', 'D17 D18');
down(148, 362, 22, 'BDMF', 'D19 D20');
across(208, 388, 1, 'FMDB', 'D21');
across(236, 388, 1, 'F', 'F14');
run(259, 427, 1, 1, 'BD', 'D22');
down(220, 422, 17, 'JZ', 'M20 M21');
down(220, 468, 18, 'JZ', 'M22 M23');
across(234, 414, 1, 'JZ', 'M19');
across(268, 410, 1, 'MJZ', 'M18');
down(268, 406, 18, 'F', 'F15 F16');
across(184, 236, 1, 'QM', 'B08');
across(247, 240, 26, 'M', 'B06 B04');
across(138, 290, 50, 'S', '902 901');
across(104, 294, 69, '7', '725 724');
across(208, 294, 1, '7', '723');
across(48, 324, 1, '7', '726');
across(90, 362, 54, 'L', 'L01 L02');
across(192, 362, 20, 'L', 'L03 L05 L06');

// Queens Boulevard, Astoria and Flushing
down(310, 170, 12, 'WN', 'R01 R03 R04 R05 R06 R08');
across(302, 253, 1, 'WN', 'R09');
across(258, 294, 12, '7', '721 720');
down(291, 282, 1, '7', '719');
const flushing = ['7X', '7'];
across(302, 261, 1, flushing, '718');
across(333, 261, 6.5, flushing, '716 715 714');
run(363 - diagonal, 253 - diagonal, 8, -8, flushing, '713 712 711');
run(403 - diagonal, 213 - diagonal, 11, -11, flushing, '710 709 708 707 706 705 702 701');
across(287, 270, 1, 'FE', 'F09');
diagram.set('G21', { R: { x: 326, y: 249 }, F: { x: 331, y: 251 }, E: { x: 331 + diagonal, y: 251 + diagonal } });
down(322, 240, -10, 'MR', 'G20 G19');
for (const [code, x] of [['G20', 338], ['G19', 344], ['G18', 350]] as const) {
    diagram.set(code, { ...diagram.get(code), F: { x, y: 582 - x }, E: { x: x + diagonal, y: 582 - x + diagonal } });
}
Object.assign(diagram.get('G18')!, { R: { x: 343, y: 218 }, M: { x: 343, y: 222 } });
across(365, 218, 9, 'RMFE', 'G16 G15');
across(403, 218, 16, 'RMFE', 'G14 G13 G12 G11 G10 G09 G08');
across(515, 226, 10, 'FE', 'F07 F06 F05');
run(562, 213, 12, -12, 'F', 'F04 F03 F02 F01');
run(560, 253, 1, 1, 'E', 'G07');
run(585, 266, 16, -16, 'EJZ', 'G06 G05');
down(287, 282, 1, 'G', 'G22');
down(275, 290, 30, 'G', 'G24 G26');
run(282, 350, 12, 12, 'G', 'G28 G29');
run(323, 391, 1, 1, 'G', 'G30');
down(362, 438, 10, 'G', 'G31 G32 G33 G34 G35 G36');

// Williamsburg, Broadway Junction and the Jamaica Line
across(269, 362, 21, 'L', 'L08 L10');
across(318, 344, 1, 'L', 'L11');
across(329, 355, 1, 'L', 'L12');
across(347, 362, 17, 'L', 'L13 L14 L15 L16 L17 L19');
run(448, 378, 14, 14, 'L', 'L20 L21 L22');
run(501, 431, 14, 14, 'L', 'L24 L25 L26 L27');
down(550, 490, 17, 'L', 'L28 L29');
down(419, 298, 16, 'M', 'M01 M04 M05 M06 M08');
run(408, 382, -12, 12, 'M', 'M09 M10');
across(380, 410, 1, 'MJZ', 'M11');
across(286, 410, 26, 'MJZ', 'M16 M14');
across(354, 410, 19, 'MJZ', 'M13 M12');
across(400, 414, 21, 'JZ', 'J31 J30 J29 J28');
run(480, 410, 8, -8, 'JZ', 'J27 J24 J23 J22 J21');
down(521, 365, -11, 'JZ', 'J20 J19 J17 J16');
run(531, 320 + diagonal * 2, 9, -9, 'JZ', 'J15 J14 J13 J12');

// Downtown Brooklyn, Fulton Street, Eastern Parkway and the Rockaways
down(282, 504, 1, 'ACF', 'A41');
down(290, 446, 1, 'F', 'F18');
across(260, 504, 34, 'R', 'R28 R29');
// DeKalb's transfer runs up the diagonal. The D and N bypass it.
diagram.set('R30', {
    R: { x: 318, y: 504 }, N: { x: 327 - 2 * diagonal, y: 495 + 2 * diagonal },
    Q: { x: 327 - diagonal, y: 495 + diagonal }, B: { x: 327, y: 495 }, D: { x: 327 + diagonal, y: 495 - diagonal },
});
down(248, 490, 1, '23', '231');
across(260, 522, 38, '32', '232 233');
across(310, 514, 1, '5432', '234');
across(260, 514, 1, '54', '423');
down(326, 534, 1, 'RND', 'R31');
run(338, 534, 1, 1, '2345', '235');
run(352, 520 + 2 * diagonal, 1, 1, 'QB', 'D24');
across(298, 542, 1, 'CAG', 'A42');
across(372, 504, 25, 'CA', 'A43 A44');
run(415, 489, 10, -10, 'CA', 'A45 A46 A47 A48 A49 A50 A51');
across(514, 418, 16, 'CA', 'A52 A53');
run(551, 413, 10, -10, 'CA', 'A54 A55');
run(571 + diagonal, 393 + diagonal, 12, -12, 'A', 'A57 A59 A60 A61 A63 A64 A65');
down(416, 496, 23, 'S', 'S01 S03 S04');
run(350, 546, 1, 1, '2345', '236');
across(373, 546, 25, '5432', '237 238');
across(410, 546, 1, '5432', '239');
run(440, 534, 13, -13, '43', '248 249 250');
run(479 + diagonal, 495 + diagonal, 10, -10, '3', '251 252 253 254 255 256 257');
run(447, 567, 11, 11, '25', '241 242 243 244 245 246 247');
run(636, 375, 16, 16, 'A', 'H01 H02 H03');
run(684, 423 + diagonal * 2, 1, 1, 'SA', 'H04');
down(721, 440, -18, 'A', 'H06 H07 H08 H09 H10 H11');
run(694, 501, -13, 13, 'SA', 'H12 H13 H14 H15');

// Fourth Avenue and Coney Island
down(326, 549, 20, 'RND', 'R32 R33 R34 R35 R36');
down(326, 646, 14, 'RN', 'R39 R40 R41');
down(326, 689, 17, 'R', 'R42 R43 R44 R45');
down(290, 556, 8, 'FG', 'F20 F21');
across(303, 569, 19, 'GF', 'F22 F23');
across(348, 569, 1, 'GF', 'F24');
run(369, 583, 11, 11, 'FG', 'F25 F26 F27');
run(402, 616, 11, 11, 'F', 'F29 F30 F31 F32 F33 F34 F35 F36 F38 F39');
run(362, 530 + 2 * diagonal, 1, 1, 'QB', 'D25');
run(412, 580 + 2 * diagonal, 10, 10, 'QB', 'D26 D27 D28 D29 D30 D31 D32 D33 D34 D35 D37 D38 D39 D40');
diagram.get('D26')!.S = { x: 416, y: 572 };
run(523 + diagonal, 737 + diagonal, 1, -1, 'Q', 'D41');
run(500, 760, 1, -1, 'FQ', 'D42');
run(480 - 2 * diagonal, 780 - 2 * diagonal, 1, -1, 'DNFQ', 'D43');
run(346, 646, 11, 11, 'D', 'B12 B13 B14 B15 B16 B17 B18 B19 B20 B21 B22 B23');
across(342, 685, 20, 'N', 'N02 N03 N04');
run(419, 702, 10, 10, 'N', 'N05 N06 N07 N08 N09 N10');

// Terminal bullets are anchored to the train, in lane widths. Fan out
// adjacent termini to leave room for the larger discs. The short 42 St
// shuttle has one shared S above the line at Grand Central.
export const terminals: [code: string, service: string, dx: number, dy: number, geoX?: number, geoY?: number][] = [
    ['101', '1', 0, -1.7], ['142', '1', 1.7, 0, 2.9, 0], ['201', '2', 0, -1.7],
    ['247', '2', 0, 2.25, -.23, 1.7], ['247', '5', 1.2, 1.2], ['301', '3', -1.7, 0], ['257', '3', 1.2, -1.2],
    ['401', '4', 0, -1.7], ['250', '4', .85, -1.47], ['204', '5', .65, -1.7, 1.35, -1.03], ['501', '5', 0, -1.7],
    ['601', '6', 1.2, -1.2], ['640', '6', .47, 1.56, 1.15, 1.99], ['701', '7', 1.2, -1.2], ['726', '7', 0, 1.7],
    ['601', '6X', 3.56, -2.13, 3.81, -2.2], ['701', '7X', 3.56, -2.13], ['726', '7X', 0, 4.05], ['640', '6X', 2.49, 2.23, 1.15, 4.33],
    ['A02', 'A', 0, -1.7], ['A65', 'A', 1.2, -1.2], ['H11', 'A', 0, -1.7],
    ['H15', 'A', -.55, 1.6], ['H15', 'S', -1.5, .7], ['H04', 'S', -1.7, 1.6],
    ['D03', 'B', -.63, -1.7], ['D40', 'B', 1.35, 1.1],
    ['A09', 'C', -.85, -1.47, -2.3, -1.77], ['A55', 'C', .85, -1.47], ['D01', 'D', 1.7, 0],
    ['G05', 'E', -.8, -3.1], ['G05', 'J', .1, -2.2, .72, -2.59], ['G05', 'Z', 1, -1.3, 1.66, -1.12],
    ['E01', 'E', -4.65, 0, -4.34, -1.8], ['F01', 'F', 1.2, -1.2],
    ['F27', 'G', 1.35, -1.03], ['G22', 'G', -2, 0, -.52, 1.93],
    ['M23', 'J', -1.22, 1.65, -.75, 1.65], ['M23', 'Z', 0, 1.65, -.38, 2.88],
    ['L01', 'L', .85, -1.47, -2.3, 1.77], ['L29', 'L', 0, 1.7], ['M01', 'M', 0, -1.7],
    ['G08', 'M', 0, -2.65, 2, 0], ['G08', 'R', 0, -3.85, 0, -2.6],
    ['R01', 'W', -.67, -1.7], ['R01', 'N', .67, -1.7], ['R27', 'W', 1.28, -1.56],
    ['Q05', 'Q', 0, -1.7], ['R45', 'R', 0, 1.7],
    ['S01', 'S', 2.1, 1.75], ['D26', 'S', 1.83, -1.25], ['901', 'S', -.4, -1.8, -.89, -2.15],
    ['D43', 'D', -1.45, 3.82, -4.54, .26], ['D43', 'N', -.65, 1.57, -2.1, -.67],
    ['D43', 'F', -1.2, 4.03, -3.94, .69], ['D43', 'Q', -.4, 1.69, -1.57, .65],
];

// Each link is drawn on the same vertical, horizontal and diagonal grid.
// At a junction, turn into the next trunk on a right angle. On a ramp,
// use the diagonal to meet the next platform on its own axis.
const horizontal = new Set([
    '228-229', '423-420', '222-224', '222-416', '415-416', '718-719', '725-726',
    'D11-D10', 'A40-A41', 'G24-G22', 'B08-B10', 'B08-Q03', 'B08-R14', 'D01-D03',
    'D14-D15', 'G18-G19', 'R13-R14', 'M19-M20', 'A42-F20', 'N02-R41',
]);
const vertical = new Set([
    '137-228', '231-232', '414-415', '218-219', '302-301', '224-302', 'G21-R11', '616-617', '719-720', 'D13-D12', 'A24-D14',
    'A25-D14', 'A36-A38', 'A41-A42', 'F15-F14', 'A34-E01', 'D20-D21', 'D15-F12', 'F21-F22',
    'R08-R09',
]);
const diagonalLast = new Set([
    '124-125', '137-138', '234-235', '239-241', '239-248', 'A53-A54', 'G31-G30',
    'D21-D22', 'F09-G21', 'F24-F25', 'F18-F16', 'J20-J21', 'L10-L11', 'M08-M09', 'R16-R17',
]);

function diagonalFirst(a: Point, b: Point) {
    const x = b.x - a.x, y = b.y - a.y;
    const distance = Math.min(Math.abs(x), Math.abs(y));
    return { x: a.x + Math.sign(x) * distance, y: a.y + Math.sign(y) * distance };
}

// A diamond 6 or 7 shares the local endpoint at the merge.
export function lane<T>(lanes: Record<string, T>, route: string): T {
    return lanes[route] ?? lanes[route[0]];
}

export function corners(from: string, to: string, route: string): Point[] {
    const a = lane(diagram.get(from)!, route), b = lane(diagram.get(to)!, route);
    return turns(from + '-' + to, a, b, route);
}

// The service map offsets parallel trains. A historical corridor uses
// the same turns with a single track through the middle of each station.
export function turns(edge: string, a: Point, b: Point, route?: string): Point[] {
    if (edge === '120-227' || edge === 'A31-A32' || edge === '230-231') {
        const y = edge === '120-227' ? 202 + a.x - 66 : edge === 'A31-A32' ? 378 - (a.x - 78) : 488 - (a.x - 228);
        return [{ x: a.x, y }, { x: b.x, y }];
    }
    if (edge === 'A42-A43' || edge === 'A42-G36') {
        const x = 301 + (a.y - 542) * (Math.SQRT2 - 1);
        const end = diagonalFirst({ x, y: a.y }, b);
        return [{ x, y: a.y }, end];
    }
    if (edge === 'D21-M18') return [{ x: 235, y: a.y }, { x: 253, y: b.y }];
    if (edge === '619-621' || edge === 'R30-R31' && route === 'R') return [{ x: b.x, y: a.y }];
    if (edge === 'R26-R27') return [{ x: a.x, y: b.y }];
    if (edge === 'Q01-R30') {
        const y = route === 'Q' ? 428 : 432;
        const x = b.x - (b.y - y);
        return [{ x: a.x, y }, { x, y }];
    }
    if (edge === 'A61-H01') return [{ x: b.x - b.y + a.y, y: a.y }];
    if (edge === 'H04-H12' || edge === 'D40-D41' || edge === 'G07-G06') {
        const dx = ((b.x - a.x) + (b.y - a.y)) / 2;
        return [{ x: a.x + dx, y: a.y + dx }];
    }
    if (edge === 'D42-F39' || edge === 'D43-N10') {
        const dx = ((b.x - a.x) - (b.y - a.y)) / 2;
        return [{ x: a.x + dx, y: a.y - dx }];
    }
    if (edge === 'H04-H06') {
        const y = 450;
        return [{ x: a.x + y - a.y, y }, { x: b.x, y }];
    }
    if (edge === 'A44-A45' && route === 'A') return [diagonalFirst(b, a)];
    const dx = Math.abs(a.x - b.x), dy = Math.abs(a.y - b.y);
    if (dx < .01 || dy < .01 || Math.abs(dx - dy) < .01) return [];
    if (horizontal.has(edge)) return [{ x: b.x, y: a.y }];
    if (vertical.has(edge)) return [{ x: a.x, y: b.y }];
    return [diagonalLast.has(edge) ? diagonalFirst(b, a) : diagonalFirst(a, b)];
}
