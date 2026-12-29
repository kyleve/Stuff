// MTA Subway Stations, December 2026. Use platform IDs, since nearby
// platforms in one complex can have different access. The archive is
// static. Live elevator status belongs to the MTA link in the map key.
// https://data.ny.gov/Transportation/MTA-Subway-Stations/39hk-dx4f
const accessible = new Set((
    'R03 R14 R16 R17 R20 R25 R29 R30 R31 R41 R44 R45 D24 D26 D28 D32 D35 D39 D43 B16 B21 N02 N04 ' +
    'J15 M12 M16 M21 M22 M01 M08 L01 L02 L03 L06 L08 L10 L12 L17 L26 L29 S01 S03 ' +
    'A02 A06 A07 A09 A15 A24 A27 A28 A31 A32 D20 E01 A38 A41 A45 A48 A55 A61 A65 H01 H03 H15 H06 H11 ' +
    'D03 D04 D07 D11 B04 B06 B08 B10 D15 D17 D19 D21 F24 F27 F35 F01 F06 G08 G14 G16 G21 F11 G05 G06 G07 ' +
    'G22 G26 G29 104 109 115 120 123 124 125 127 128 132 137 138 142 229 232 235 238 250 244 247 ' +
    '601 604 608 613 615 402 407 412 414 415 621 628 630 631 634 637 639 640 418 420 423 205 208 211 213 ' +
    '217 221 222 301 224 503 701 707 710 712 R09 718 719 723 725 902 901 726 Q05 Q04 Q03'
).split(' '));

const partial: Partial<Record<string, string>> = {
    R15: 'Uptown only', L20: 'Manhattan-bound only', A25: 'Downtown only', A33: 'Downtown only',
    F09: 'Manhattan-bound only', '233': 'Outbound only', '626': 'Uptown local only', '633': 'Downtown only',
};

export function platformAccess(code: string) {
    if (accessible.has(code)) return 'Accessible';
    return partial[code] ? 'Partial access · ' + partial[code] : '';
}

// One printed caption can cover several platforms. Never show a plain
// accessibility symbol if only some services sharing that name qualify.
export function accessMark(code: string) {
    if (['R23', 'M20', 'Q01', '639'].includes(code)) return { note: '6 only', platform: '639' };
    if (['R20', '635', 'L03'].includes(code)) return { note: 'L N Q R W', platform: code === '635' ? 'R20' : code };
    const note = accessible.has(code) ? '' : partial[code];
    return note === undefined ? undefined : { note, platform: code };
}
