import { byId } from '../rendering/painting.ts';
import { showPercentage } from '../editor/percentage.ts';
import { styleReference } from './examples.ts';
import { newYorkEras, type Borough, type NewYorkPlate } from './new-york/styles.ts';
import { streetDraft, streetEras, visibleStreet, type Era, type StreetDraft, type StreetSign } from './street.ts';

function show(input: HTMLInputElement | HTMLSelectElement, visible: boolean) {
    input.disabled = input.parentElement!.hidden = !visible;
}

export function setupStreetControls(edit: (design: StreetDraft) => void) {
    const era = byId<HTMLSelectElement>('street-era');
    const name = byId<HTMLInputElement>('street-name');
    const block = byId<HTMLInputElement>('street-block');
    const arrow = byId<HTMLSelectElement>('street-arrow');
    const borough = byId<HTMLSelectElement>('street-borough');
    const treatment = byId<HTMLSelectElement>('street-treatment');
    const district = byId<HTMLInputElement>('street-district');
    const cross = byId<HTMLInputElement>('street-cross');
    const wear = byId<HTMLInputElement>('street-wear');
    const photo = document.querySelector<HTMLAnchorElement>('.street-note a')!;
    const hint = byId('street-hint');
    let city: StreetSign['city'];

    function read(): StreetDraft {
        const common = { kind: 'street', name: name.value, wear: Number(wear.value) / 100 } as const;
        if (city === 'sf') return {
            ...common, city, era: era.value as Era, block: block.value, arrow: arrow.value === 'left' ? 'left' : 'right',
        };
        return {
            ...common, city, era: era.value as NewYorkPlate['era'], borough: borough.value as Borough,
            treatment: treatment.value === 'district' ? 'district' : 'green', district: district.value, cross: cross.value,
        };
    }

    function change() {
        const draft = read();
        const sf = draft.city === 'sf', modern = !sf && draft.era === 'modern';
        show(block, sf && draft.era !== 'blue');
        show(arrow, !block.disabled);
        if (!block.value) arrow.disabled = true;
        show(borough, draft.era === 'borough');
        show(treatment, modern);
        show(district, modern && draft.treatment === 'district');
        show(cross, draft.era === 'humpback');
        const [reference, url] = styleReference(visibleStreet(draft));
        photo.href = url;
        photo.textContent = reference + ' ↗';
        hint.textContent = !sf ? 'Style reference' : draft.era === 'blue' ? 'Include the street type, as in Coso Ave.'
            : 'Clear the block number to remove the upper plate.';
        showPercentage(wear);
        edit(draft);
    }
    for (const field of [name, block, wear, district, cross]) field.oninput = change;
    for (const select of [era, arrow, borough, treatment]) select.onchange = change;
    return (design: StreetSign | StreetDraft) => {
        const draft = streetDraft(design);
        city = draft.city;
        const eras = city === 'sf' ? streetEras : newYorkEras;
        era.replaceChildren(...Object.entries(eras).map(([id, label]) => new Option(label, id)));
        era.value = draft.era;
        name.value = draft.name;
        if (draft.city === 'sf') {
            block.value = draft.block;
            arrow.value = draft.arrow;
        } else {
            borough.value = draft.borough;
            treatment.value = draft.treatment;
            district.value = draft.district;
            cross.value = draft.cross;
        }
        wear.value = String(Math.round(draft.wear * 100));
        change();
    };
}
