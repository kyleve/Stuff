import type { StreetArtwork } from '../corner.ts';
import { newYork } from './new-york.ts';
import { sanFrancisco } from './san-francisco.ts';

export const licenses = {
    'CC0': 'https://creativecommons.org/publicdomain/zero/1.0/',
    'CC BY 2.0': 'https://creativecommons.org/licenses/by/2.0/',
    'CC BY 3.0': 'https://creativecommons.org/licenses/by/3.0/',
    'CC BY 4.0': 'https://creativecommons.org/licenses/by/4.0/',
    'CC BY-SA 3.0': 'https://creativecommons.org/licenses/by-sa/3.0/',
    'CC BY-SA 4.0': 'https://creativecommons.org/licenses/by-sa/4.0/',
    'Public domain': 'https://guides.loc.gov/p-and-p-rights-and-restrictions/rights#071_fsab.html',
};

export type City = StreetArtwork['city'];
export type Photo = {
    // Links identify a photograph even if the place gets a new name or another date.
    id: string;
    date: string;
    credit: string;
    source: string;
    description: string;
    reconstruction: string;
    design: StreetArtwork;
} & ({ license: keyof typeof licenses } | { external: string });

export interface Place {
    name: string;
    neighborhood: string;
    formerName?: string;
    aliases?: string;
    longitude: number;
    latitude: number;
    photos: [Photo, ...Photo[]];
}

export const places: Record<City, Place[]> = { nyc: newYork, sf: sanFrancisco };

export function imageFor(photo: Photo) {
    return 'external' in photo ? photo.external : 'streets/photos/' + photo.id + '.jpg';
}

export function observation(city: City, id: string) {
    for (const place of places[city]) {
        const photo = place.photos.find(item => item.id === id);
        if (photo) return { place, photo };
    }
}
