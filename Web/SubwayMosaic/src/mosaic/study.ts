import type { ArtworkExample } from '../signs/signs.ts';
import type { Design } from './design.ts';

// Keep the location, caption and exact photo of a particular installation
// together. Several different designs can belong to one station.
export type CommonsPhoto = [directory: string, file: string, width?: number, thumbnail?: string];

interface Photo {
    source: string;
    photoUrl: string;
}

// A single article can illustrate several different walls. Keep the
// comparison image with the installation, even if the source URL repeats.
export function commonsPhoto([directory, file, width = 960, thumbnail]: CommonsPhoto): Photo {
    const name = file.replaceAll('(', '%28').replaceAll(')', '%29').replaceAll(',', '%2C').replaceAll('&', '%26');
    const path = `${directory[0]}/${directory}/${name}/${width}px-${thumbnail ?? name}`;
    return {
        source: 'https://commons.wikimedia.org/wiki/File:' + file,
        photoUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/' + path,
    };
}

// The archive stores photos in directories of a thousand images.
// Its first directory starts with photo 1.
export function subwayPhoto(id: number): Photo {
    const directory = Math.max(1, Math.floor(id / 1000) * 1000);
    return {
        source: 'https://www.nycsubway.org/perl/show?' + id,
        photoUrl: 'https://images.cf.nycsubway.org/images/i' + directory + '/img_' + id + '.jpg',
    };
}

// A replacement can reuse the older lettering and even the original wall.
// Keep its attribution with the installation, outside the editable design.
export const laterTilework = { era: 'Later tilework', designer: 'Unattributed' };

export function study(
    stop: string, name: string, photo: CommonsPhoto | Photo, design: Design, note: string,
    attribution?: ArtworkExample['attribution'],
) {
    const reference = Array.isArray(photo) ? commonsPhoto(photo) : photo;
    return { stop, name, ...reference, design, note, attribution };
}
