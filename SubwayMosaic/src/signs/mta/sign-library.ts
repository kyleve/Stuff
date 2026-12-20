import type { RailSign, StationSign, TransitSign, WayRow } from '../signs.ts';

interface Example {
    name: string;
    design: TransitSign;
    source?: string;
}

const commons = 'https://commons.wikimedia.org/wiki/File:';

function station(name: string, file: string, placement: StationSign['placement'], lettering: string, options: Partial<StationSign> = {}): Example {
    return {
        name, source: commons + file,
        design: {
            kind: 'station', name: lettering, placement, detail: '', routes: '', accessible: false, elevator: '',
            wear: 0.2, ...options,
        },
    };
}

function way(name: string, file: string, ...rows: WayRow[]): Example {
    return { name, source: file ? commons + file : undefined, design: { kind: 'wayfinding', rows, wear: 0.12 } };
}

function rail(kind: RailSign['kind'], name: string, file: string, band: string, left = '', right = ''): Example {
    return {
        name, source: commons + file,
        design: { kind, name, band, italic: kind === 'north', left, right, wear: 0.15 },
    };
}

export const signExamples: Record<TransitSign['kind'], Example[]> = {
    station: [
        station('81 St · Natural History', '2024-05-24_18_00_29_Southern_entrance_to_the_81st_Street_%E2%80%93_Museum_of_Natural_History_station_on_the_IND_Eighth_Avenue_Line_in_Manhattan,_New_York_City,_New_York.jpg',
            'entrance', '81 Street-\nMuseum of Natural History\nStation', { routes: 'BC' }),
        station('Prince St', 'Prince_Street_Station_Sign_001.jpg', 'entrance', 'Prince St Station',
            { detail: 'Uptown & Queens', routes: 'RW' }),
        station('59 St · Columbus Circle', '59th_Street_Columbus_Circle_Station_Sign.jpg', 'entrance', '59 St - Columbus\nCircle Station',
            { routes: 'ACBD1', accessible: true, elevator: 'Elevator at 8 Av & 58 St and\nCentral Park West & Bway' }),
        station('Grand Central · 42 St', 'Grand_Central_42nd_Street_Station_Sign.jpg', 'entrance', 'Grand Central–\n42 Street Station',
            { routes: '4567S', accessible: true, elevator: 'Elevator at 42 Street & Park Av' }),
        station('62 Street', '62nd_Street_Station_Sign.jpg', 'platform', '62 Street', { accessible: true }),
        station('135 Street', '135_St_NB_plat_FC_jeh.jpg', 'platform', '135 Street'),
        station('42 St · Port Authority', '42_Street_Eighth_column_and_ramp_vc.jpg', 'column', '42 St',
            { detail: 'Port Authority\nBus Terminal' }),
        station('Museum of Natural History', 'Museum_of_Natural_History_Station_Sign.jpg', 'column', 'Museum\nof Natural\nHistory'),
        station('Times Square', '42nd_Street_Times_Square_Station_Sign.jpg', 'column', 'Times\nSquare'),
    ],
    wayfinding: [
        way('Museum transfer', '',
            { arrow: '↗', type: 'transfer', routes: 'BC', text: 'Uptown & The Bronx', accessible: false },
            { arrow: '←', type: 'exit', routes: '', text: 'Museum of Natural History', accessible: false }),
        way('42 St · Downtown', 'Stairs_to_downtown_A_C_E_platform_at_42nd_Street_Port_Authority_Bus_Terminal.jpg',
            { arrow: '↓', type: 'trains', routes: 'ACE', text: 'Downtown &\nBrooklyn', accessible: false }),
        way('96 St · Uptown', '96_Street_transfer_vc.jpg',
            { arrow: '↓', type: 'trains', routes: '123', text: 'Uptown &\nThe Bronx', accessible: false }),
        way('Jay St · Elevator', 'Jay_Street_MetroTech_td_22_-_IND.jpg',
            { arrow: '', type: 'exit', routes: 'R', text: 'Elevator to\nMezzanine', accessible: true }),
        way('81 St · Exit', '81_Street_exit_vc.jpg',
            { arrow: '↑', type: 'exit', routes: '', text: '79 Street & Central Park West', accessible: false }),
    ],
    lirr: [
        rail('lirr', 'Mastic – Shirley', 'Mastic-Shirley_LIRR_Station%3B_Station_sign.JPG', '#268dd3', 'Direction to New York', 'Direction to Points East'),
        rail('lirr', 'Broadway', 'Broadway_LIRR_Station%3B_2018-10-22%3B_01.jpg', '#268dd3'),
    ],
    north: [
        rail('north', 'New Rochelle', 'New_Rochelle_Metro-North_Station_Sign.jpg', '#e00034'),
        rail('north', 'Philipse Manor', 'Philipse_Manor_MNRR_Station_Sign.jpg', '#009b3a'),
        rail('north', 'Katonah', 'Katonah_Metro-North%3B_Station_signs_and_Platform_Staircase.jpg', '#0039a6', 'Track  2', 'Track  1'),
    ],
};
