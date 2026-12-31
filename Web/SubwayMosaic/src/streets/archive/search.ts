import { matchesStation, stationTerms, stationWords } from '../../archive/search.ts';
import { places, type City } from './places.ts';

export function findPlaces(city: City, query: string) {
    const words = stationWords(query).filter(word => word !== 'and');
    return places[city].filter(({ name, neighborhood, formerName, aliases }) => {
        const terms = stationTerms([name, neighborhood, formerName, aliases].join(' '));
        return matchesStation(terms, words);
    });
}
