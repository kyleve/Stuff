import assert from 'node:assert/strict';
import { test } from 'node:test';
import { agencyFor, bayExample, bayStyle, bayStyles, examplesFor, familyFor, familyKeys, isBay, modelView } from '../src/agencies.ts';
import type { BaySign } from '../src/bay-art.ts';
import { bayLink, readBay, validateBay } from '../src/bay-links.ts';
import { signImage } from '../src/sign-render.ts';

const address = 'https://example.org/Stuff/subway-tile/?a=1';
const measure = (s: string, size: number) => s.length * size * 0.55;
const job = { wall: false, width: 1024, format: 'svg' as const };

void test('each Bay Area example belongs to a single selectable style and round trips on a subpath', () => {
    assert.equal(new Set(bayStyles.map(s => s.id)).size, bayStyles.length);
    for (const family of familyKeys.filter(isBay)) {
        assert.notEqual(agencyFor(family), 'mta');
        const choices = examplesFor(family);
        assert.ok(choices.length);
        for (const { design, source } of choices) {
            assert.ok('kind' in design && design.kind === 'bay');
            assert.equal(familyFor(design), family);
            assert.equal(validateBay(design), undefined);
            assert.match(source!, /^https:\/\//);
            const link = bayLink(design, address);
            assert.ok(link.startsWith(address + '#v=3&'));
            assert.deepEqual(readBay(new URL(link).hash), design);
        }
    }
});

void test('Bay Area 3D links keep each sign in its existing editor and preserve its SVG', () => {
    for (const style of bayStyles) {
        const hash = new URL(bayLink(bayExample(style), address)).hash;
        const view = modelView(style.id);
        const expected = style.id === 'bart-lightbox' ? '3d' : style.id === 'bart-arrival' ? 'led' : undefined;
        assert.equal(view, expected, style.id);
        for (const candidate of ['3d', 'led', 'model', 'flat']) {
            assert.equal(!!readBay(hash + '&view=' + candidate), candidate === expected, style.id);
        }
        if (!view) continue;
        for (const example of style.examples) {
            const front = bayExample(style, example);
            const design: BaySign = { ...front, view };
            assert.equal(familyFor(design), style.family);
            assert.deepEqual(readBay(new URL(bayLink(design, address)).hash), design);
            assert.equal(signImage({ ...job, design }, measure)!.svg, signImage({ ...job, design: front }, measure)!.svg);
        }
    }
});

void test('a 3D view can travel with a lightbox link and still exports an editable front plate', () => {
    const flat = bayExample(bayStyle('bart-lightbox'));
    const design = { ...flat, view: '3d' as const, lighting: 'sunset' as const };
    const hash = new URL(bayLink(design, address)).hash;
    assert.equal(familyFor(design), 'lightbox');
    assert.deepEqual(readBay(hash), design);
    assert.equal(readBay(hash + '&view=3d'), undefined);
    assert.equal(readBay(hash.replace('view=3d', 'view=ortho')), undefined);
    assert.equal(readBay(new URL(bayLink(bayExample(bayStyle('breda')), address)).hash + '&view=3d'), undefined);
    assert.equal(signImage({ ...job, design }, measure)!.svg, signImage({ ...job, design: flat }, measure)!.svg);
});

void test('retired station camera links preserve the lightbox artwork in the original close-up', () => {
    const sign = { ...bayExample(bayStyle('bart-lightbox')), name: 'Glen Park', lighting: 'night' as const };
    const hash = new URL(bayLink(sign, address)).hash;
    const arrival = bayExample(bayStyle('bart-arrival'));
    const other = new URL(bayLink(arrival, address)).hash;
    for (const view of ['platform', 'across', 'passenger', 'close']) {
        const migrated = readBay(hash + '&view=' + view)!;
        assert.deepEqual(migrated, { ...sign, view: '3d' });
        assert.equal(familyFor(migrated), 'lightbox');
        assert.match(bayLink(migrated, address), /&view=3d$/);
        assert.equal(readBay(hash + '&view=' + view + '&view=3d'), undefined);
        assert.equal(readBay(other + '&view=' + view), undefined);
    }
    assert.equal(readBay(hash + '&view=led'), undefined);
    for (const view of ['3d', 'front', 'constructor', 'led&view=led', '__proto__']) {
        assert.equal(readBay(other + '&view=' + view), undefined);
    }
});

void test('links reject hidden inputs, unsupported styles, duplicate keys and invalid SVG characters', () => {
    const base = bayExample(bayStyle('breda'));
    const hash = new URL(bayLink(base, address)).hash;
    assert.equal(readBay(hash + '&name=Other'), undefined);
    for (const changes of [
        { name: 'A\nB' }, { name: 'a'.repeat(43) }, { name: '   ' }, { line: '\0' }, { detail: '\uFFFF' },
        { wear: Infinity }, { style: 'constructor' }, { option: 'Inside' }, { option: 'Side' },
        { style: 'siemens', option: 'Test car' },
    ]) {
        const design = { ...base, ...changes };
        assert.ok(validateBay(design));
        assert.equal(readBay(new URL(bayLink(design, address)).hash), undefined);
        assert.equal(signImage({ ...job, design }, measure), undefined);
    }
    const custom = { ...base, name: 'A+B & 🛤️' };
    assert.deepEqual(readBay(new URL(bayLink(custom, address)).hash), custom);
});

void test('each face is identical in the editor, wallpaper and transparent SVG including segmented letters', () => {
    for (const style of bayStyles) {
        for (const example of style.examples) {
            const design = bayExample(style, example);
            const panel = style.render(design, measure);
            const plain = signImage({ ...job, design }, measure)!;
            const preview = signImage({ ...job, design, wall: true, preview: 'compact' }, measure)!;
            const paper = signImage({ ...job, design, wall: true, frame: { wallpaper: { width: 3, height: 4 } } }, measure)!;
            assert.equal(paper.width, 768);
            for (const { svg } of [plain, preview, paper]) {
                assert.ok(svg.includes(panel.face), example.title);
                assert.doesNotMatch(svg, /NaN|undefined|Infinity/);
                for (const [, id] of svg.matchAll(/url\(#([^)]+)\)/g)) {
                    assert.ok(svg.includes('id="' + id + '"'), example.title + ' missing ' + id);
                }
            }
        }
        const design = { ...bayExample(style), name: '<script>&' };
        assert.doesNotMatch(signImage({ ...job, design }, measure)!.svg, /<script/i);
    }
});
