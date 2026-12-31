import { byId } from '../rendering/painting.ts';
import { showPercentage } from '../editor/percentage.ts';
import { intersectionFaces, mounts, type CameraAngle, type StreetArtwork } from './corner.ts';
import { streetDraft, visibleStreet, type StreetDraft } from './draft.ts';
import { styleReference } from './examples.ts';
import { newYorkEras, type Borough, type NewYorkStyle } from './new-york/styles.ts';
import { streetEras, type Era } from './street.ts';

function show(input: HTMLInputElement | HTMLSelectElement, visible: boolean) {
    input.disabled = input.parentElement!.hidden = !visible;
}

function options(select: HTMLSelectElement, entries: Record<string, string>) {
    select.replaceChildren(...Object.entries(entries).map(([key, label]) => new Option(label, key)));
}

function fields(prefix: 'street' | 'cross') {
    const first = prefix === 'street';
    const group = byId<HTMLFieldSetElement>(prefix + '-face');
    const name = byId<HTMLInputElement>(first ? 'street-name' : 'street-cross');
    const era = byId<HTMLSelectElement>(prefix + '-era');
    const block = byId<HTMLInputElement>(prefix + '-block');
    const arrow = byId<HTMLSelectElement>(prefix + '-arrow');
    const borough = byId<HTMLSelectElement>(prefix + '-borough');
    const treatment = byId<HTMLSelectElement>(prefix + '-treatment');
    const district = byId<HTMLInputElement>(prefix + '-district');

    function refresh(sf: boolean, paired: boolean, primary: string) {
        group.disabled = group.hidden = !first && !paired && primary !== 'humpback';
        show(era, first || paired);
        const style = era.value === 'same' ? primary : era.value;
        const numbered = sf && style !== 'blue';
        show(block, numbered);
        show(arrow, numbered);
        if (!block.value) arrow.disabled = true;
        const modern = !sf && era.value === 'modern' && !era.disabled;
        show(borough, era.value === 'borough' && !era.disabled);
        show(treatment, modern);
        show(district, modern && treatment.value === 'district');
    }

    function populate(face: StreetDraft['second']) {
        const eras = 'block' in face ? streetEras : newYorkEras;
        options(era, first ? eras : { same: 'Same as first', ...eras });
        era.value = face.era;
        name.value = face.name;
        if ('block' in face) {
            block.value = face.block;
            arrow.value = face.arrow;
        } else {
            borough.value = face.borough;
            treatment.value = face.treatment;
            district.value = face.district;
        }
    }

    return {
        era, refresh, populate,
        sf: () => ({ name: name.value, block: block.value, arrow: arrow.value === 'left' ? 'left' as const : 'right' as const }),
        nyc: () => ({
            name: name.value, district: district.value, borough: borough.value as Borough,
            treatment: treatment.value === 'district' ? 'district' as const : 'green' as const,
        }),
    };
}

export function setupStreetControls(edit: (design: StreetDraft) => void) {
    const first = fields('street'), second = fields('cross');
    const pair = byId<HTMLInputElement>('street-pair');
    const mount = byId<HTMLSelectElement>('street-mount'), angle = byId<HTMLSelectElement>('street-angle');
    const wear = byId<HTMLInputElement>('street-wear');
    const map = byId('street-map');
    const referenceLink = document.querySelector<HTMLAnchorElement>('.street-note a')!;
    const hint = byId('street-hint');
    let city: StreetDraft['city'];
    let photo: StreetDraft['photo'];

    function read(): StreetDraft {
        const layout = pair.checked ? 'intersection' : 'single';
        const shared = { kind: 'street', layout, photo, angle: angle.value as CameraAngle, wear: Number(wear.value) / 100 } as const;
        if (city === 'sf') return {
            ...shared, city, mount: mount.value as keyof typeof mounts.sf,
            first: { ...first.sf(), era: first.era.value as Era },
            second: { ...second.sf(), era: second.era.value as Era | 'same' },
        };
        return {
            ...shared, city, mount: mount.value as keyof typeof mounts.nyc,
            first: { ...first.nyc(), era: first.era.value as NewYorkStyle['era'] },
            second: { ...second.nyc(), era: second.era.value as NewYorkStyle['era'] | 'same' },
        };
    }

    function change() {
        const draft = read();
        first.refresh(city === 'sf', pair.checked, draft.first.era);
        second.refresh(city === 'sf', pair.checked, draft.first.era);
        const visible = visibleStreet(draft);
        const sign = 'second' in visible ? intersectionFaces(visible)[0] : visible;
        const [reference, url] = styleReference(sign);
        referenceLink.href = url;
        referenceLink.textContent = reference + ' ↗';
        hint.textContent = city === 'nyc' || pair.checked ? 'Style reference' : sign.era === 'blue' ? 'Include the street type, as in Coso Ave.'
            : 'Clear the block number to remove the upper plate.';
        showPercentage(wear);
        edit(draft);
    }
    byId('street-controls').oninput = change;
    return (design: StreetArtwork | StreetDraft) => {
        const draft = streetDraft(design);
        city = draft.city;
        photo = draft.photo;
        if (photo) map.dataset.photo = photo.id;
        else delete map.dataset.photo;
        map.querySelector('span')!.textContent = photo ? 'Source photo · ' + photo.date : 'Street map';
        map.title = photo ? 'Open the original photograph on the street map' : 'Find a photographed corner';
        options(mount, mounts[city]);
        mount.value = draft.mount;
        angle.value = draft.angle;
        byId<HTMLInputElement>(draft.layout === 'single' ? 'street-single' : 'street-pair').checked = true;
        first.populate(draft.first);
        second.populate(draft.second);
        wear.value = String(Math.round(draft.wear * 100));
        change();
    };
}
