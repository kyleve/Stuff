import { powell } from '../cable/dimensions.ts';
import type { Vehicle } from '../car/vehicles.ts';
import { type Carbody, mapMuni } from '../muni/dimensions.ts';

function streetcar({ name, line, route, number, destination }: Carbody) {
    return {
        name, line, number, gauge: 'speed' as const, detail: 'Muni · ' + line + ' ' + route,
        description: 'Muni ' + name + ' tram, ' + line + ' ' + route + ' to ' + destination,
    };
}

export const fleet = {
    opel: { line: null, name: 'Opel GT', number: '1971', gauge: 'rpm', detail: '1971 · Sports car', description: '1971 Opel GT' },
    r68: { line: '1', name: 'R68', number: '2924', gauge: 'speed', detail: 'NYC Subway · 2924', description: 'R68 subway car' },
    gvb15g: { line: '5', name: 'GVB 15G', number: '3048', gauge: 'speed', detail: 'Amsterdam · 3048', description: 'GVB 15G tram to Westergasfabriek' },
    ...mapMuni(streetcar),
    powell: {
        line: 'PH', name: 'Cable car', number: powell.number, gauge: 'cable', detail: 'SF · Powell–Hyde',
        description: 'Powell–Hyde cable car to Fisherman’s Wharf',
    },
} satisfies Record<Vehicle, { line: string | null; name: string; number: string; gauge: 'rpm' | 'speed' | 'cable'; detail: string; description: string }>;

export const choices = Object.keys(fleet) as Vehicle[];
