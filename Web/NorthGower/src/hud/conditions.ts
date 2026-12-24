import { seasons, times, weatherTypes, type Conditions, type Season, type Time, type Weather } from '../drive/conditions.ts';
import { villageTime } from '../world/sun.ts';

function choices<T extends string>(name: string, labels: Record<T, string>, select: (value: T) => void) {
    const inputs = {} as Record<T, HTMLInputElement>;
    for (const key in labels) {
        const option = document.querySelector<HTMLInputElement>('input[name="' + name + '"][value="' + key + '"]')!;
        inputs[key] = option;
        // Selecting Sunset drive again replays it after nightfall.
        option.addEventListener('click', () => select(key));
    }
    return (value: T) => {
        if (!inputs[value].checked) inputs[value].checked = true;
    };
}

export function conditionControls({ selectTime, selectWeather, selectSeason }: {
    selectTime: (time: Time) => void;
    selectWeather: (weather: Weather) => void;
    selectSeason: (season: Season) => void;
}) {
    const clock = document.querySelector<HTMLElement>('#local-time')!;
    const time = document.querySelector<HTMLElement>('#time')!;
    const headlights = document.querySelector('#headlights')!;
    const state = document.querySelector('#lamp-state')!;
    const beams = document.querySelector<HTMLElement>('#beams')!;
    const instruments = document.querySelector<HTMLElement>('#instruments')!;
    const showTime = choices('time', times, selectTime);
    const showWeather = choices('weather', weatherTypes, selectWeather);
    const showSeason = choices('season', seasons, selectSeason);
    let minute = -1;
    let preset: Time | undefined;

    return function sync(c: Conditions, epoch: number) {
        showTime(c.time);
        showWeather(c.weather);
        showSeason(c.season);
        const now = Math.floor(epoch / 60000);
        if (now !== minute || c.time !== preset) {
            minute = now;
            preset = c.time;
            clock.textContent = villageTime(epoch);
            time.textContent = c.time === 'local' ? clock.textContent : times[c.time];
        }
        if (beams.hidden !== c.headlights) return false;
        beams.hidden = !c.headlights;
        instruments.classList.toggle('lit', c.headlights);
        headlights.setAttribute('aria-pressed', String(c.headlights));
        state.textContent = c.headlights ? 'On' : 'Off';
        return true;
    };
}
