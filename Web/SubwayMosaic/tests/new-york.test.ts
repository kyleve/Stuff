import assert from 'node:assert/strict';
import { test } from 'node:test';
import { newYorkPlate } from '../src/streets/new-york/plate.ts';
import type { NewYorkPlate } from '../src/streets/new-york/styles.ts';

void test('printable New York lettering needs no installed font, including numerals and punctuation', () => {
    for (const name of ['ABCDEFGHIJKLMN', 'OPQRSTUVWXYZ', 'abcdefghijklmn', 'opqrstuvwxyz', "1st 234567890. ’-'&"]) {
        const signs: NewYorkPlate[] = [
            { era: 'modern', name, district: name },
            { era: 'humpback', name, cross: name },
            { era: 'borough', name, borough: 'queens' },
        ];
        for (const sign of signs) {
            const { face } = newYorkPlate(sign);
            assert.match(face, /<path/);
            assert.doesNotMatch(face, /<text|<image|undefined|NaN|Infinity/);
        }
    }
});
