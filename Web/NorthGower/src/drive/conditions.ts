import { sunAt, sunPosition } from '../world/sun.ts';

export const times = {
    local: 'Local time', sunset: 'Sunset drive', day: 'Day', dusk: 'Dusk', night: 'Night',
};
export type Time = keyof typeof times;

export const weatherTypes = {
    clear: 'Clear', wet: 'After rain', rain: 'Rain', fog: 'Fog', snow: 'Snow',
};
export type Weather = keyof typeof weatherTypes;

export const seasons = { spring: 'Spring', summer: 'Summer', autumn: 'Autumn', winter: 'Winter' };
export type Season = keyof typeof seasons;

const weatherEffects = {
    clear: { overcast: 0, wetness: 0, grip: 1, mist: 0, precipitation: 'none' },
    wet: { overcast: 0.35, wetness: 0.89, grip: 0.86, mist: 0, precipitation: 'none' },
    rain: { overcast: 0.95, wetness: 1, grip: 0.72, mist: 0.19, precipitation: 'rain' },
    fog: { overcast: 0.82, wetness: 0, grip: 0.95, mist: 1, precipitation: 'none' },
    snow: { overcast: 0.94, wetness: 0, grip: 0.78, mist: 0.42, precipitation: 'snow' },
} as const;

function skyAt(time: Time, elapsed: number, epoch: number) {
    switch (time) {
        case 'local': return { sun: sunAt(epoch), nextSky: Math.min(15, 60 - epoch % 60000 / 1000) };
        // Keep the original daylight direction for the baked village shadows.
        case 'day': return { sun: sunPosition(37.32, 131.24) };
        case 'dusk': return { sun: sunPosition(-0.7, 266) };
        case 'night': return { sun: sunPosition(-15, 280) };
        case 'sunset': {
            const progress = Math.min(1, Math.max(0, elapsed / 180));
            return {
                sun: sunPosition(12 - progress * 24, 253 + progress * 26),
                nextSky: progress < 1 ? 0.125 : undefined,
            };
        }
    }
}

function fade(from: number, to: number, altitude: number) {
    const t = Math.min(1, Math.max(0, (altitude - from) / (to - from)));
    return t * t * (3 - 2 * t);
}

export function driveConditions() {
    let time: Time = 'local';
    let weather: Weather = 'clear';
    let season: Season = 'summer';
    let start = 0;
    let automatic = false;
    let headlights = false;
    function update(seconds: number, epoch: number, requested?: boolean) {
        const { sun, nextSky } = skyAt(time, seconds - start, epoch);
        const twilight = fade(14, 0, sun.altitude);
        const night = fade(-1, -10, sun.altitude);
        const lamps = fade(4, 0, sun.altitude);
        // A driver can leave the map open through dusk. An explicit
        // command takes precedence over that missed automatic transition.
        const effects = weatherEffects[weather];
        const lowLight = sun.altitude < 2 || effects.mist > 0;
        headlights = requested ?? (lowLight === automatic ? headlights : lowLight);
        automatic = lowLight;
        const grip = effects.grip * (season === 'winter' ? 0.69 : 1);
        return { time, sun, nextSky, twilight, night, lamps, headlights, season, weather, ...effects, grip };
    }
    return {
        setTime(value: Time, seconds: number) {
            time = value;
            start = seconds;
        },
        setWeather(value: Weather) {
            weather = value;
            // The ploughed road remains when the snowfall stops.
            if (weather === 'snow') season = 'winter';
        },
        setSeason(value: Season) {
            season = value;
            if (season !== 'winter' && weather === 'snow') weather = 'clear';
        },
        toggleLights: (seconds: number, epoch: number) => update(seconds, epoch, !headlights),
        sample: (seconds: number, epoch: number) => update(seconds, epoch),
    };
}

export type Conditions = ReturnType<ReturnType<typeof driveConditions>['sample']>;
