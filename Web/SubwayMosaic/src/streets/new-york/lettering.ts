import { porcelain, road } from './alphabets.ts';

// All dimensions except path coordinates and tracking are inches. Measure
// the same paths that go into the texture and the standalone SVG.
interface Run {
    width: number;
    ink: string;
}

type Cut = 'road' | 'borough' | 'porcelain' | 'header';

function spell(text: string, cut: Cut): Run {
    const serif = cut === 'porcelain' || cut === 'header';
    const alphabet = serif ? porcelain : road;
    const gap = cut === 'header' ? 10 : serif ? 7 : cut === 'borough' ? 12 : 13;
    let x = 0, ink = '';
    for (const letter of text.replaceAll('’', "'")) {
        const [width, path] = alphabet[letter];
        if (letter === 'i' || letter === 'j') {
            const dot = x + (letter === 'i' ? 8 : 14);
            ink += `<circle cx="${dot}" cy="6" r="7" stroke="none" fill="currentColor"/>`;
        }
        if (path) ink += `<path transform="translate(${x} 0)" d="${path}"/>`;
        x += width + gap;
    }
    if (cut === 'header') ink = `<g stroke="#141722" stroke-width="2.7">${ink}</g>`;
    if (!serif) {
        const stroke = cut === 'borough' ? 13.7 : 11.9;
        ink = `<g fill="none" stroke="currentColor" stroke-width="${stroke}" stroke-miterlimit="1.7">${ink}</g>`;
    }
    return { width: x - gap, ink };
}

function scale(run: Run, x: number, y: number, sx: number, sy: number) {
    return `<g transform="translate(${x} ${y}) scale(${sx} ${sy})">${run.ink}</g>`;
}

function enamelName(name: string) {
    const text = name.toUpperCase().replace(/ (ST|AVE?|RD|PL|BLVD|DR|SQ|TE?RR?|CT|LN|PKWY)$/, ' $1.');
    // On the old enamel signs the ordinal letters sat above a short rule.
    // A following street type is still set at full height.
    const parts = text.split(/(?<=\d)(ST|ND|RD|TH)\b/);
    let ink = '', width = 0;
    for (const [i, part] of parts.entries()) {
        if (!part) continue;
        const run = spell(part, 'porcelain');
        if (i % 2) {
            const span = run.width * .69;
            ink += scale(run, width, 0, .69, .53) +
                `<rect x="${width + 4}" y="62" width="${span - 8}" height="7" rx="3.5"/>`;
            width += span + 9;
        } else {
            ink += scale(run, width, 0, 1, 1);
            width += run.width + 7;
        }
    }
    return { ink, width: width - 7 };
}

export function enamelLine(name: string, x: number, y: number, max: number, cap: number) {
    const run = enamelName(name);
    const sx = Math.min(max / run.width, cap * .0125);
    return scale(run, x - run.width * sx / 2, y, sx, cap / 100);
}

export function districtHeading(name: string, width: number) {
    const run = spell(name.toUpperCase(), 'header');
    return scale(run, 1.5, .37, Math.min(.0101, (width - 3) / run.width), .0075);
}

export function roadLine(
    name: string, width: number, y: number, cap: number, cut: 'road' | 'borough',
    options: { suffix?: string; left?: boolean; wide?: boolean } = {},
) {
    const word = spell(name, cut);
    const small = options.suffix ? spell(options.suffix, cut) : undefined;
    const ratio = cut === 'borough' ? .52 : .6;
    const widthUnits = word.width + (small ? 19 + small.width * ratio : 0);
    const sx = Math.min((width - 3) / widthUnits, cap * (options.wide || cut === 'borough' ? .0125 : .0101));
    const start = options.left ? 1.5 : (width - sx * widthUnits) / 2;
    let ink = scale(word, start, y, sx, cap / 100);
    if (small) {
        const top = cut === 'borough' ? y : 4.5 - cap * ratio;
        ink += scale(small, start + (word.width + 19) * sx, top, sx * ratio, cap * ratio / 100);
    }
    return ink;
}
