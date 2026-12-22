import assert from 'node:assert/strict';
import { test } from 'node:test';
import { enamelLetters } from '../src/streets/letters.ts';

void test('the enamel alphabet and block numbers have distinct outlines without a font', () => {
    const draw = (text: string) => enamelLetters(text, 165, 35, 40, 265, '#141412');
    const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-'&?";
    const art = draw(alphabet);
    assert.doesNotMatch(art, /<text|<image|NaN|Infinity/);
    const paths = Array.from(art.matchAll(/ d="([^"]+)"/g), match => match[1]);
    assert.equal(paths.length, alphabet.length);
    assert.equal(new Set(paths).size, alphabet.length);
    assert.equal(draw(' o’farrell '), draw("O'FARRELL"));
    assert.notEqual(draw('VAN NESS'), draw('VANNESS'));
    assert.equal(draw('   '), '');
    assert.equal(draw('<🚋>'), draw('???'));
});

void test('street names fit from the center and block numbers narrow without losing height', () => {
    const draw = (text: string, condensed = false) => enamelLetters(text, 165, 35, 40, 265, '#141412', condensed);
    const measure = (art: string) => {
        const group = art.match(/translate\((\S+) (\S+)\) scale\((\S+) (\S+)\)/);
        assert.ok(group);
        const [, left, top, scaleX, scaleY] = group.map(Number);
        assert.equal(top, 15);
        assert.equal(scaleY, .4);
        return { left, scaleX };
    };
    const short = measure(draw('SCOTT'));
    assert.equal(short.scaleX, .4);
    assert.ok(short.left > 32.5);
    const long = measure(draw('GOLDEN GATE'));
    assert.equal(long.left, 32.5);
    assert.ok(long.scaleX < short.scaleX);
    const number = measure(draw('1400'));
    const block = measure(draw('1400', true));
    assert.ok(block.left > number.left);
    assert.ok(block.scaleX < number.scaleX);
});
