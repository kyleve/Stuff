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
        station('72 St · Broadway', '72nd_Street_Station_IRT_Broadway_Seventh_Line.jpg', 'column', '72\nStreet'),
        station('Times Sq · 42 St', '42nd_Street_Times_Square_Station_Sign_001.jpg', 'platform', 'Times Sq-42 St'),
        station('34 St · Herald Sq', '34th_Street_Herald_Square_Station_Sign.jpg', 'entrance', '34 Street-Herald Sq\nStation',
            { routes: 'BDFMNQRW', accessible: true, elevator: 'Elevator on Broadway between 33 St & 34 St' }),
        station('Bleecker St', 'Bleecker_Street_Station_Sign.jpg', 'entrance', 'Bleecker St\nStation',
            { routes: 'BDFM6', accessible: true, elevator: 'Elev at NE corner of\nHouston St & Crosby St' }),
        station('Bowling Green', 'Bowling_Green_Station_Sign_001.jpg', 'entrance', 'Bowling Green\nSubway Station',
            { routes: '45', accessible: true }),
        station('Christopher St · Stonewall', 'Christopher_Street_Stonewall_Station_Sign.jpg', 'entrance', 'Christopher Street -\nStonewall Station',
            { routes: '1', detail: 'Downtown' }),
        station('125 St · Downtown', '125th_Street_Station_Sign_001.jpg', 'entrance', '125 Street Station',
            { routes: '23', detail: 'Downtown & Brooklyn' }),
        station('Grand Central · Platform', 'Grand_Central_42nd_Street_Station_Sign_001.jpg', 'platform', 'Grand Central-42 Street',
            { accessible: true }),
        station('21 St · Queensbridge', '21st_Street_Queensbridge_Station_Sign.jpg', 'platform', '21 Street',
            { detail: 'Queensbridge' }),
        station('149 St · Hostos', '149th_Street_Hostos_College_Station_Sign.jpg', 'platform', '149 Street - Hostos',
            { accessible: true }),
        station('Coney Island · Stillwell Av', 'Coney_Island_Stillwell_Avenue_Station_Sign_001.jpg', 'platform', 'Coney Island-Stillwell Av'),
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
        // The upper sign and the local/express split at the foot of the stairs
        // form one editable set of directions for the Broadway platform.
        way('72 St · Local & Express', '72_Street_IRT_staircase_vc.jpg',
            { arrow: '↓', type: 'trains', routes: '123', text: 'Uptown &\nThe Bronx', accessible: false },
            { arrow: '←', type: 'trains', routes: '1', text: 'Local', accessible: false },
            { arrow: '→', type: 'trains', routes: '23', text: 'Express', accessible: false }),
        way('Grand Central · 7 train', '7_Train_directional_sign_at_Grand_Central_Terminal.JPG',
            { arrow: '←', type: 'transfer', routes: '7', text: '', accessible: false }),
        way('14 St · NW corner', '14_St_7_Av_exit_vc.jpg',
            { arrow: '↖', type: 'exit', routes: '', text: '14 Street & 7 Avenue\nNW Corner', accessible: false }),
        way('14 St · Transfer', '14_Street_Seventh_transfer_vc.jpg',
            { arrow: '↑', type: 'exit', routes: 'LFM', text: '14 St &\n7 Av', accessible: false }),
        way('Times Sq · Queens', 'Sign_at_Times_Square_IRT_Flushing_Line_platforms.jpg',
            { arrow: '←', type: 'transfer', routes: '7', text: '5 Av, Grand Central\nMets–Willets Pt & Main Street, Queens', accessible: false }),
        way('6 train · Uptown', '6_Train_Direction_Sign.jpg',
            { arrow: '', type: 'trains', routes: '6', text: 'Uptown &\nThe Bronx', accessible: false }),
        way('59 St · Columbus Circle', '59_Street_IRT_exit_vc.jpg',
            { arrow: '', type: 'exit', routes: '', text: 'Broadway\nColumbus Circle', accessible: false }),
        way('5 Av · 53 St', '5_Av_53_St_exit_vc.jpg',
            { arrow: '↗', type: 'exit', routes: '', text: 'Madison Av &\n53 St', accessible: false }),
        way('East Broadway · Exits', 'East_Broadway_exit_vc.jpg',
            { arrow: '↖', type: 'exit', routes: '', text: 'Rutgers St & East Broadway', accessible: false },
            { arrow: '↑', type: 'exit', routes: '', text: 'Madison St', accessible: false }),
        way('Delancey · Essex', 'Delancey_Essex_transfer_vc.jpg',
            { arrow: '↑', type: 'exit', routes: 'JZ', text: 'Downtown', accessible: false },
            { arrow: '↑', type: 'trains', routes: 'M', text: 'Uptown', accessible: false }),
    ],
    lirr: [
        rail('lirr', 'Mastic – Shirley', 'Mastic-Shirley_LIRR_Station%3B_Station_sign.JPG', '#268dd3', 'Direction to New York', 'Direction to Points East'),
        rail('lirr', 'Broadway', 'Broadway_LIRR_Station%3B_2018-10-22%3B_01.jpg', '#268dd3'),
        rail('lirr', 'Southold', 'Southold_LIRR_Station_Sign_-_October_2021.jpg', '#268dd3', 'Direction to New York', 'Direction to Points East'),
        rail('lirr', 'Bellport', 'Bellport_Station_Sign_along_Platform.JPG', '#268dd3'),
        rail('lirr', 'Bellerose', 'Bellerose_LIRR_Station%3B_Platform_sign_towards_Floral_Park.jpg', '#268dd3'),
        rail('lirr', 'Woodmere', 'Woodmere_LIRR_Station_Sign.JPG', '#268dd3'),
        rail('lirr', 'Lakeview', 'Lakeview_LIRR_Station%3B_Station_Sign.JPG', '#268dd3', 'Direction to New York', 'Direction to Points East'),
        rail('lirr', 'Hampton Bays', 'Hampton_Bays_LIRR_Station%3B_Platform_Sign.JPG', '#268dd3'),
        rail('lirr', 'Mattituck', 'LIRR_Mattituck%3B_Station_Sign_on_Shelter.JPG', '#268dd3'),
        rail('lirr', 'Rockville Centre', 'Rockville_Centre_LIRR_Station%3B_Small_Sign.JPG', '#268dd3'),
    ],
    north: [
        rail('north', 'New Rochelle', 'New_Rochelle_Metro-North_Station_Sign.jpg', '#e00034'),
        rail('north', 'Philipse Manor', 'Philipse_Manor_MNRR_Station_Sign.jpg', '#009b3a'),
        rail('north', 'Katonah', 'Katonah_Metro-North%3B_Station_signs_and_Platform_Staircase.jpg', '#0039a6', 'Track  2', 'Track  1'),
        rail('north', 'Harlem–125th Street', 'Harlem_-_125th_Street_Metro-North_Station_Helvetica_Sign.JPG', '#171717'),
        rail('north', 'Mt. Vernon East', 'Mount_Vernon_East_Station_%40_Northeast_Platform_%26_Sign.JPG', '#e00034'),
        rail('north', 'Mount Vernon West', 'Mount_Vernon_West_Station%3B_Platform_sign.JPG', '#0039a6'),
        rail('north', 'Williams Bridge', 'Williams_Bridge_MNRR_Station%3B_Tilted_Sign.jpg', '#0039a6'),
        rail('north', 'Yonkers', 'Yonkers_Metro_North_Station_Sign.jpg', '#009b3a'),
        rail('north', 'Tarrytown', 'Tarrytown_train_station_sign%2C_side_platform.jpg', '#009b3a'),
        rail('north', 'Scarborough', 'Scarborough_station_sign.JPG', '#009b3a'),
    ],
};
