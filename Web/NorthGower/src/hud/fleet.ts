import type { Vehicle } from '../car/vehicles.ts';

export const fleet = {
    opel: { name: 'Opel GT', number: '1971', gauge: 'rpm', detail: '1971 · Sports car', description: '1971 Opel GT' },
    r68: { name: 'R68', number: '2924', gauge: 'speed', detail: 'NYC Subway · 2924', description: 'R68 subway car' },
} satisfies Record<Vehicle, { name: string; number: string; gauge: 'rpm' | 'speed'; detail: string; description: string }>;

export const choices = Object.keys(fleet) as Vehicle[];
