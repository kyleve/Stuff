import { fontFamily } from '../sign-layout.ts';
import type { Alphabet } from '../lettering.ts';
import { classicLetters } from './classic-letters.ts';
import { modernLetters } from './modern-letters.ts';

const punctuation = {
    '.': [20, 'M0 80H20V100H0Z'],
    ',': [29, 'M9 80H29L16 116H0Z'],
    ':': [20, 'M0 28H20V48H0ZM0 80H20V100H0Z'],
    '/': [49, 'M0 105L34 -4H49L15 105Z'],
    '-': [39, 'M0 54H39V68H0Z'],
    '–': [68, 'M0 55H68V67H0Z'],
    '—': [108, 'M0 55H108V67H0Z'],
    '·': [20, 'M0 47H20V67H0Z'],
    '(': [34, 'M34 -4Q16 26 16 56Q16 86 34 116H19Q0 89 0 56Q0 23 19 -4Z'],
    ')': [34, 'M0 -4Q18 26 18 56Q18 86 0 116H15Q34 89 34 56Q34 23 15 -4Z'],
    "'": [19, 'M0 0H19L15 34H4Z'],
    '’': [26, 'M7 0H26L14 31H0Z'],
    '+': [76, 'M30 13H46V43H76V59H46V89H30V59H0V43H30Z'],
    '!': [22, 'M0 0H22L19 69H3ZM1 80H21V100H1Z'],
    '?': [61, 'M0 4Q13 -1.5 27 -1.5C49 -1.5 61 8 61 25C61 47 36 50 36 66V69H18V65C18 44 41 39 41 27C41 18 35 14 25 14Q13 14 1 21ZM17 80H37V100H17Z'],
    '&': [94, 'M71 100L64 92Q54 101.5 33 101.5C13 101.5 0 90 0 73Q0 55 20 45Q7 33 7 22C7 7 20 -1.5 36 -1.5C54 -1.5 64 7 64 21Q64 36 44 47L63 68Q68 59 68 46H85Q85 67 74 80L94 100Z'
        + 'M34 36Q47 29 47 21C47 15 42 12 36 12S25 16 25 22Q25 28 34 36ZM30 56Q19 62 19 72C19 81 26 87 36 87Q46 87 54 81Z'],
} as const;

// Keep San José and other local names in the drawn alphabet. Accents
// sit above the bowl or cap and have no advance of their own.
function spanishCapitals(letters: typeof modernLetters | typeof classicLetters) {
    const acute = 'M19 -8L32 -28H54L31 -8Z';
    return {
        Á: [letters.A[0], letters.A[1] + 'M39 -8L52 -28H74L51 -8Z'],
        É: [letters.E[0], letters.E[1] + acute],
        Í: [35, letters.I[1] + 'M0 -8L13 -28H35L12 -8Z'],
        Ó: [letters.O[0], letters.O[1] + 'M37 -8L50 -28H72L49 -8Z'],
        Ú: [letters.U[0], letters.U[1] + 'M30 -8L43 -28H65L42 -8Z'],
        Ñ: [letters.N[0], letters.N[1] + 'M13 -8Q15 -28 29 -28C38 -28 44 -21 51 -21Q56 -21 57 -28H68Q66 -8 52 -8C43 -8 37 -15 30 -15Q25 -15 24 -8Z'],
    } as const;
}

const acute = 'M25 18L38 -3H60L37 18Z';
const spanishLowercase = {
    á: [66, modernLetters.a[1] + acute],
    é: [71, modernLetters.e[1] + acute],
    í: [32, 'M0 18L12 -3H32L12 18ZM0 28H19V100H0Z'],
    ó: [78, modernLetters.o[1] + acute],
    ú: [68, modernLetters.u[1] + acute],
    ñ: [68, modernLetters.n[1] + 'M6 18Q8 -2 22 -2C31 -2 37 5 44 5Q49 5 50 -2H61Q59 18 45 18C36 18 30 11 23 11Q18 11 17 18Z'],
} as const;

// Round shoulders and sloping strokes leave more open space than straight
// stems. Use the photographed Powell and Montgomery names to set the rhythm.
function modernGap(left: string, right: string) {
    if (left === 'l' && right === 'l') return 23;
    if (/[TVWY]/.test(left) && /[aeou]/.test(right)) return 1;
    if (/[ATL]/.test(left) && /[AVTWY]/.test(right) && left !== right) return 4;
    if (/[.,]/.test(right)) return 7;
    if (/[vwyft/]/.test(left) || /[vwyft/]/.test(right)) return 9;
    const before = /[PODCBQboper]/.test(left) ? 6 : 10;
    const after = /[OCGQÓáéóacdegoq]/.test(right) ? 5 : 10;
    return before + after;
}

export const modern: Alphabet = {
    glyphs: { ...modernLetters, ...spanishCapitals(modernLetters), ...spanishLowercase, ...punctuation },
    space: 56, gap: modernGap,
    fallback: 'Frutiger, Frutiger Next, Segoe UI, Lucida Grande, Arial, sans-serif', weight: 700,
};

export const original: Alphabet = {
    glyphs: { ...classicLetters, ...spanishCapitals(classicLetters), ...punctuation },
    space: 60,
    gap: (left, right) => /^(LA|OW|TT|AV|VA|TA|TO|WA|AT|AY)$/.test(left + right) ? 14 : 21,
    fallback: fontFamily, weight: 400,
};
