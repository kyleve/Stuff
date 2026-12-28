import type { Design } from './design.ts';

// Keep the location, caption and exact photo of a particular installation
// together. Several different designs can belong to one station.
export type CommonsPhoto = [directory: string, file: string, width?: number, thumbnail?: string];

export function study(stop: string, name: string, photo: CommonsPhoto, design: Design, note: string) {
    return { stop, name, photo, source: 'https://commons.wikimedia.org/wiki/File:' + photo[1], design, note };
}
