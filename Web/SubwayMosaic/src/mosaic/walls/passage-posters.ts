import { curve, random, rectangle, type Point, type Polygon } from '../../rendering/geometry.ts';
import { fittedMarker } from '../ind-marker.ts';
import { ribbonLine } from '../ribbon-letters.ts';
import { disc, paintedWall, passagePitch as p, type WallContext } from './geometry.ts';

// Draw the printed layers in wall squares, then press them onto the
// face of a single sheet. Paper and ink should share the reflections.
function sheet(context: WallContext, x: number, y: number, width: number, height: number, stock: string) {
    const layers: { color: string; marks: Polygon[] }[] = [];
    const ink = (color: string, ...shapes: Polygon[]) => layers.push({
        color, marks: shapes.map(shape => shape.map(([u, v]): Point => [u / width, v / height])),
    });
    function title(color: string, text: string, left: number, top: number, w: number, h: number) {
        ink(color, ...fittedMarker(text, left, top, w, h));
    }
    function finish() {
        context.fired(rectangle(x, y, width * p, height * p), stock, layers, .53);
    }
    return { ink, title, finish };
}

export function cranberrySign(context: WallContext, edge: number) {
    const { crop, sign, tile, overhang } = context;
    if (edge + .41 * p < crop.x) return;
    const x = edge - 19.33 * p;
    const y = sign.y + .29 * p;
    const box = (u: number, v: number, w: number, h: number) => rectangle(x + u * p, y + v * p, w * p, h * p);
    overhang(box(-.05, -.06, 19.42, 1.85), '#17151d', .26, { kind: 'ledge', reach: .27 * p });
    tile(box(-.01, -.01, 19.37, 1.76), '#736f70', .31, 'plaster');
    const { ink, finish } = sheet(context, x, y, 19.33, 1.71, '#14141e');
    ink('#e8e6dc', rectangle(0, .29, 19.33, .028));
    ink('#b11a16', rectangle(1.46, .32, 2.71, 1.39));
    ink('#fffaf5', [[.59, .54], [.07, 1.01], [.59, 1.52], [.76, 1.32],
        [.55, 1.11], [1.21, 1.11], [1.21, .89], [.55, .89], [.76, .7]]);
    for (const [text, left, top, width, height] of [
        ['EXIT', 1.56, .405, 2.47, .98], ['CADMAN PLAZA W, HENRY & CRANBERRY STS', 4.21, .44, 14.94, .6],
    ] as const) {
        const line = ribbonLine(text);
        for (const letter of line.letters) {
            ink('#fdfbf4', ...letter.face.map(mark => mark.map(([a, b]): Point =>
                [left + (letter.x + letter.bearing + a) * width / line.width, top + b * height / 50])));
        }
    }
    finish();
}

// The paired frames on these two walls have the same dimensions.
// The graphic sketches use the major colors and headings visible in
// the wide views, without embedding either poster photograph.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-08-23)_08.jpg
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2023-04-17)_04_-_Lower_Mezzanine.jpg
function rack({ tile, overhang }: WallContext, x: number, y: number) {
    const part = (u: number, v: number, w: number, h: number) => rectangle(x + u * p, y + v * p, w * p, h * p);
    overhang(part(-.09, -.07, 14.81, 10.91), '#514334', .15, { kind: 'ledge', reach: .21 * p });
    tile(part(0, 0, 14.63, 10.71), '#ad9878', .25, paintedWall);
    tile(part(.07, .04, 14.52, 10.53), '#cebda5', .31, paintedWall);
    tile(part(.02, .01, 14.55, .062), '#42362f', .34, 'plaster');
    tile(part(14.41, .18, .052, 10.28), '#ab987b', .37, 'plaster');
    tile(part(.02, 10.61, 14.57, .047), '#473a2c', .47, 'plaster');
    tile(part(6.93, 10.93, .71, .253), '#3b2c24', .29, 'plaster');
    for (let j = 0; j < 5; j++) tile(part(7.01 + .12 * j, 10.98, .041, .13), '#ebe1ce', .31, 'plaster');
}

function concert(context: WallContext, left: number, top: number) {
    const { ink, title, finish } = sheet(context, left, top, 6.91, 10.49, '#225c9b');
    ink('#352937', [[0, 0], [5.6, 0], [4.69, 2.06], [0, 2.29]]);
    ink('#f7f0e9', [[0, 0], [1.75, 0], [4.34, 1.85], [0, 2.12]], [[6.1, 0], [6.88, 0], [6.1, 1.43]]);
    ink('#c96137', [[5.38, 0], [6.04, 0], [6.04, .97]]);
    ink('#244462', rectangle(0, 3.23, 6.91, 1.73));
    ink('#6c3731', [[.22, 10.48], [3.24, 6.26], [6.91, 4.51], [6.91, 10.48]]);
    ink('#18192b', rectangle(.92, 4, 5.1, .17), rectangle(1.36, 4, .08, 1.31), rectangle(5.74, 4, .09, 1.31));
    ink('#dbd5ce', curve(.92, 3.98, 1.71, 3.01, 5.3, 3.24, 6.02, 3.98));
    title('#1c1e3d', 'SUMMERSTAGE', .89, 1.31, 2.71, .31);
    title('#f4f4ed', 'HEY BROOKLYN!', 1.33, 5.13, 4.49, .41);
    title('#f4f4ed', 'FREE CONCERTS', .68, 5.66, 5.5, .48);
    for (let i = 0; i < 7; i++) ink('#bfb2a8', rectangle(1.14, 7.43 + .28 * i, i % 2 ? 4.73 : 4.1, .074));
    finish();
}

function evenings(context: WallContext, left: number, top: number) {
    const { ink, title, finish } = sheet(context, left, top, 6.88, 10.49, '#b48e64');
    // Radial seams stop at the circular title.
    const ring = Array.from({ length: 56 }, (_, i): Point =>
        [3.46 + 2.89 * Math.cos(Math.PI * i / 28), 3.51 + 2.89 * Math.sin(Math.PI * i / 28)]);
    ink('#e3ded7', ring);
    for (let i = 0; i < 28; i++) {
        const a = Math.PI * i / 14;
        const edge = (b: number): Point => [3.46 + 2.89 * Math.cos(b), 3.51 + 2.89 * Math.sin(b)];
        ink('#c39770', [[3.46, 3.51], edge(a), edge(a + .009)]);
    }
    ink('#ae865d', ring.map(([u, v]) => [3.46 + (u - 3.46) * .672, 3.51 + (v - 3.51) * .672]));
    title('#392737', 'SUMMER', 2.18, 2.35, 2.61, .435);
    title('#392737', 'EVENINGS', 1.97, 2.91, 3, .434);
    for (const y of [3.64, 3.87, 4.06]) ink('#f3e0bf', rectangle(2.43, y, 2.1, .068));
    ink('#d55830', rectangle(2.72, 4.37, 1.54, .28), rectangle(0, 8.05, 6.88, .71));
    ink('#faf6ef', rectangle(0, 8.77, 6.88, 1.72));
    ink('#655b52', rectangle(.92, 9.12, 4.84, .11), rectangle(1.36, 9.42, 3.07, .08));
    finish();

    // A folded sheet exposes several old layers at the top of the rack.
    const roll = random(823);
    const paste = (shape: Polygon, color: string, lift: number) =>
        context.tile(shape.map(([x, y]) => [left + x * p, top + y * p]), color, lift, paintedWall);
    const fold = (x: number) => 1.96 - .16 * x;
    paste([[0, 0], [6.94, 0], [6.94, fold(6.94)], [0, fold(0)]], '#51453f', .6);
    const paper = ['#a19280', '#faefdb', '#58262d', '#deac25', '#77726c', '#2f5d74', '#333333'];
    for (let i = 0; i < 80; i++) {
        const x = roll() * 6.38, y = .02 + roll() * (fold(x) - .39);
        const w = .056 + .44 * roll();
        paste([[x, y], [x + .11, y - .025], [x + w, y], [x + w * .77, y + .21], [x - .012, y + roll() * .195]],
            paper[i % paper.length], .66);
    }
    for (let i = 0; i < 36; i++) {
        const x = .11 + 5.77 * roll(), y = fold(x) - .27 - .34 * roll();
        paste([[x, y], [x + .18, y - .076], [x + .31, y + .114], [x + .55, y - .025],
            [x + .67, y - .011], [x + .53, y + .31], [x + .1, y + .24]],
        x < 4.84 ? i % 3 ? '#bfb6a6' : '#a79a7f' : '#4c5361', .69);
    }
    const layers = ['#231e1d', '#77726f', '#9b9388', '#bbb5ab', '#b3b1b3', '#a39e9f', '#91888a', '#63372c'];
    for (const [i, color] of layers.entries()) {
        const shift = (i - 3) * .083;
        const edge = (x: number) => fold(x) + shift + .033 * Math.sin(x * 2.19);
        const row = Array.from({ length: 19 }, (_, j) => .38 * j);
        paste([...row.map((x): Point => [x, edge(x)]), ...row.reverse().map((x): Point => [x, edge(x) + .088])],
            color, .72 + .21 * Math.sin(Math.PI * i / 8));
    }
}

export function summerPosters(context: WallContext, x: number, y: number) {
    rack(context, x, y);
    if (x + 7.11 * p > context.crop.x) concert(context, x + .079 * p, y + .095 * p);
    evenings(context, x + 7.04 * p, y + .095 * p);
}

export function exhibition(context: WallContext, x: number, y: number) {
    rack(context, x, y);
    const { ink, title, finish } = sheet(context, x + .08 * p, y + .12 * p, 13.82, 10.49, '#171729');
    ink('#173252', [[0, 5.58], [4.88, 2.84], [8.74, 5.49], [5.91, 7.03], [0, 6.04]]);
    ink('#6c2a26', [[7.76, 4.6], [11.95, 0], [13.82, 0], [13.82, 6.31], [10.81, 5.52]]);
    ink('#b44932', [[9.21, 4.19], [13.82, .62], [13.82, 2.64], [10.53, 5.07]],
        [[11.41, 1.3], [13.79, .13], [13.62, .76], [11.42, 1.99]], rectangle(.97, 3.11, .75, 2.24));
    ink('#f19351', rectangle(1.08, 4.14, .38, 1.17));
    const roll = random(417);
    for (let i = 0; i < 71; i++) ink(i % 2 ? '#556488' : '#44505e',
        disc(2.06 + roll() * 6.64, 1.8 + roll() * 3.28, .02 + .18 * roll()));
    title('#cfc7c4', 'HALL DES LUMIERES', 4.81, .48, 3.89, .35);
    title('#eae5e3', 'DESTINATION COSMOS', 2.93, 7.04, 8.23, .66);
    ink('#d4a035', rectangle(4.51, 8.11, 5.05, .18), [[11.3, .67], [12.9, .76], [12.82, 1.61], [11.2, 1.52]]);
    title('#583722', 'ADULT TICKETS', 11.38, .79, 1.29, .106);
    title('#f7f3e8', 'S', 11.53, 1.04, .187, .29);
    ink('#f7f3e8', rectangle(11.61, .986, .029, .388));
    title('#f7f3e8', '25', 11.75, .954, .711, .511);
    ink('#ffbf31', rectangle(0, 8.99, 13.82, 1.5));
    ink('#442418', rectangle(3.53, 9.62, 6.87, .161));
    finish();
    const next = x + 17.89 * p;
    rack(context, next, y);
    gallery(context, next + .09 * p, y + .11 * p);
}

// The column hides the rest of the neighboring poster. Sketch
// the green ridges, ochre ground and clusters of pale figures
// that remain visible beside the painted hotel directions.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2023-04-17)_06_-_Lower_Mezzanine.jpg
function gallery(context: WallContext, x: number, y: number) {
    const { ink, finish } = sheet(context, x, y, 13.82, 10.49, '#49282b');
    ink('#b8906d', rectangle(0, 0, 5.3, 10.48));
    ink('#e3bcac', [[0, 0], [1.71, .06], [4.08, .21], [5.28, .61], [5.26, 1.87], [0, 1.74]]);
    for (const [a, b, color] of [[.02, 1.44, '#a79477'], [1.29, 3.46, '#768672'], [2.07, 4.54, '#869179']] as const) {
        ink(color, [...curve(a, 1.54, a + .06, -.68, b - .92, .76, b, 1.6), [b + .56, 1.78], [a, 1.84]]);
        ink('#676454', [[a, 1.49], [a + .28, .7], [a + .79, .75], [a + .08, .84]]);
    }
    const roll = random(921);
    const paper = ['#efe6cb', '#c89b69', '#b96c49', '#e0c8b7', '#857361', '#f8e5cc'];
    for (let i = 0; i < 65; i++) {
        const u = .26 + roll() * 4.53, v = 1.93 + roll() * 7.56;
        ink('#5d432f', disc(u, v, .131));
        ink(paper[i % paper.length], [[u, v], [u + .23, v + .11], [u + .28, v + .54],
            [u + .39, v + .92], [u - .25, v + .81]]);
    }
    ink('#221b1d', rectangle(5.3, 0, 8.52, 10.48));
    ink('#8d3a26', rectangle(5.88, 1.05, 7.29, .36), rectangle(5.89, 2.42, 7.28, .31));
    ink('#e9d3aa', rectangle(6.33, .55, 6.3, .106), rectangle(6.13, 7.34, 5.68, .23));
    for (let i = 0; i < 11; i++) ink('#ba937c', rectangle(6.46, 7.9 + .177 * i, 5.12 - roll() * .93, .06));
    finish();
}

// The two July views look past opposite ends of the bench. Keep
// the date-specific posters to the visible masses of ink and type.
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_13.jpg
// https://commons.wikimedia.org/wiki/File:High_St_IND_td_(2019-07-04)_17.jpg
export function benchPosters(context: WallContext, center: number, top: number) {
    const { crop, overhang } = context;
    const left = center - 25.14 * p, right = center + 34.1 * p;
    if (left + 7.37 * p > crop.x && left - p < crop.x + crop.width) {
        overhang(rectangle(left - .12 * p, top - .11 * p, 7.49 * p, 10.85 * p),
            '#b0a18a', .33, { kind: 'ledge', reach: .17 * p });
        const { ink, title, finish } = sheet(context, left, top, 6.96, 10.54, '#f8ac55');
        ink('#ffebc9', rectangle(.57, 4.16, 2.71, 4.1));
        ink('#302633', rectangle(0, 8, 6.96, 2.54), disc(4.93, 5.33, .65));
        ink('#888682', [[3.42, 8], [3.7, 6.49], [4.66, 6.1], [5.36, 6.1], [6.43, 6.82], [6.7, 8]]);
        ink('#dbc9b2', disc(4.96, 5.61, .46), rectangle(4.76, 5.78, .48, .61));
        ink('#42353b', rectangle(4.42, 5.32, 1.07, .14));
        title('#fff4df', 'BESTSELLER', 1.37, .64, 4.22, .23);
        title('#29212b', 'JOHN GREEN', .78, 2.74, 5.41, .62);
        title('#312636', 'TURTLES', .74, 4.35, 2.27, .52);
        title('#40303a', 'ALL THE WAY', .84, 5.44, 2.11, .41);
        title('#30222c', 'DOWN', 1.1, 6.44, 1.59, .57);
        for (let i = 0; i < 4; i++) ink('#e5c7a0', rectangle(.69, 8.44 + .36 * i, 5.58, .075));
        finish();
    }
    if (right - p > crop.x + crop.width || right + 7.37 * p < crop.x) return;
    overhang(rectangle(right - .12 * p, top - .11 * p, 7.21 * p, 10.85 * p),
        '#151323', .33, { kind: 'ledge', reach: .17 * p });
    const { ink, title, finish } = sheet(context, right, top, 6.96, 10.54, '#fff4ca');
    ink('#253d54', rectangle(0, 0, 6.96, 7.85));
    ink('#b89e62', [[.68, 7.82], [2.18, 0], [2.4, 0], [1.55, 7.82]], disc(5.1, 4.1, .34));
    ink('#597b73', [[0, 7.81], [6.96, 4.83], [6.96, 7.81]]);
    const roll = random(26);
    for (let i = 0; i < 55; i++) ink(i % 3 ? '#dbbf78' : '#d5744e',
        disc(.23 + 6.51 * roll(), .22 + 6.39 * roll(), .029 + .089 * roll()));
    for (let i = 0; i < 9; i++) ink(i % 2 ? '#fbce74' : '#d99d49',
        [[3.71, 6.27], [i * .78, 7.85], [i * .78 + .48, 7.85]]);
    title('#332932', 'MOONLIGHT MOMENT', .77, 8.75, 5.42, .39);
    ink('#65596c', disc(.61, 9.94, .22));
    finish();
}
