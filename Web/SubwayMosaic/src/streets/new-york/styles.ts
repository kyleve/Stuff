export const boroughs = {
    manhattan: 'Manhattan',
    bronx: 'The Bronx',
    brooklyn: 'Brooklyn',
    queens: 'Queens',
    staten: 'Staten Island',
};
export type Borough = keyof typeof boroughs;

export const newYorkEras = {
    humpback: 'Early 1900s · Humpback',
    borough: '1960s · Borough colors',
    modern: 'Today · Mixed case',
};

type Printed = { era: 'borough'; borough: Borough } | { era: 'modern'; district?: string };
export type NewYorkStyle = { era: 'humpback' } | Printed;
export type NewYorkPlate = { name: string } & (Printed | { era: 'humpback'; cross: string });
