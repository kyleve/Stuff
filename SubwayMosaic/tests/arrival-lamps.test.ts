import assert from 'node:assert/strict';
import { test } from 'node:test';
import { lampBanks } from '../src/signs/bay/lamp-banks.ts';

void test('unlit lamps give no spill and a single lamp emits from its own center', () => {
    const mask = new Float32Array(180 * 50);
    const unlit = lampBanks(mask, 180);
    assert.equal(unlit.length, 6);
    for (const bank of unlit) assert.deepEqual(bank, { power: 0, x: 0, y: 0 });
    mask[179 + 49 * 180] = .75;
    const dim = lampBanks(mask, 180);
    assert.equal(dim.length, unlit.length);
    assert.deepEqual(dim[5], { power: .75, x: 179.5, y: 49.5 });
});

void test('changing a message redistributes the lights while preserving total LED power', () => {
    const mask = new Float32Array(180 * 50);
    mask[0] = 1;
    mask[6 + 3 * 180] = .5;
    mask[30] = 1;
    const banks = lampBanks(mask, 180);
    assert.deepEqual(banks.slice(0, 2), [{ power: 1.5, x: 2.5, y: 1.5 }, { power: 1, x: 30.5, y: .5 }]);
    const all = lampBanks(mask.fill(1), 180);
    assert.equal(all.length, 6);
    assert.equal(all.reduce((total, bank) => total + bank.power, 0), mask.length);
});

void test('the BART train distributes partial edge lamps across its 178 columns', () => {
    const mask = new Float32Array(178 * 16);
    mask[29] = .25;
    mask[30] = 1;
    mask[mask.length - 1] = .5;
    const banks = lampBanks(mask, 178);
    assert.deepEqual(banks[0], { power: .25, x: 29.5, y: .5 });
    assert.deepEqual(banks[1], { power: 1, x: 30.5, y: .5 });
    assert.deepEqual(banks[5], { power: .5, x: 177.5, y: 15.5 });
});
