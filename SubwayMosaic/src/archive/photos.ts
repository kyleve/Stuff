// Load a reference only when someone asks to compare. The original source
// URL is the stable key, so two views of the same station can use different photos.
export const photos: Record<string, string> = {
    'https://www.nycsubway.org/perl/show?88712': 'https://images.cf.nycsubway.org/images/i88000/img_88712.jpg',
};

const caravel = 'https://forgotten-ny.com/wp-content/gallery/original-28-2-columbus-tablets/columbusterracotta.jpg';
photos[caravel] = caravel;

const museum = 'https://www.nytransitmuseum.org/wp-content/uploads/2025/11/';
for (const file of [
    'Browse-File-St001-1536x1300-1-1200x1016.webp',
    'Browse-File-St002-1536x1234-1-1200x964.webp',
    'Browse-File-St003-1536x1154-1-1200x902.webp',
    'Browse-File-St008-1536x1205-1-1200x941.webp',
    'Browse-File-St009-1536x1205-1-1200x941.webp',
    'Browse-File-St010-1536x1198-1-1200x936.webp',
    'Browse-File-St011-1536x1230-1-1200x961.webp',
    'Browse-File-St013-1536x1230-1-1200x961.webp',
    'Browse-File-St015-1536x1230-1-1200x961.webp',
    'Browse-File-St016-1-1536x1241-1-1200x970.webp',
    'Browse-File-St017-1536x1202-1-1200x939.webp',
    'Browse-File-St018-1536x1043-1-1200x815.webp',
    'R1S6B_1218.webp',
    'Browse-File-St020-1536x1230-1-1200x961.webp',
    'R1S13_1237-1536x1199-1-1200x937.webp',
    'R1S13_336C151-1536x1226-1-1200x958.webp',
]) photos[museum + file] = museum + file;

// Each Commons file page supplies the two-character directory and preview
// width. Very long names can have a separate thumbnail filename.
const commons: [directory: string, file: string, width?: number, thumbnail?: string][] = [
    // Mosaics
    ['2d', 'Pacific_Street_BMT_4th_Avenue_Mosaics_One.jpg'],
    ['ad', '23rd_Street_Ely_Avenue_Station_Mosaic_Tile.jpg'],
    ['dc', 'Briarwood-Van_Wyck_Station_Mosaic_Tile.jpg'],
    ['3e', '81_Street_wall_vc.jpg'],
    ['d4', 'Prince_Street_BMT_002.JPG'],
    ['36', '72nd_Street_IRT_Broadway_001.JPG'],
    ['3d', '72nd_Street_IRT_9263.JPG'],
    ['13', 'Columbus_Circle_Mosaic_Tile.jpg'],
    ['5c', 'IND_Eighth_23rd_Street_Mosaic_Name_Tablet.jpg'],
    ['eb', '116th_Street_Columbia_University_Mosaic_Tile.jpg'],
    ['1a', 'Canal_Street_Mosaic_Tile.jpg'],
    ['00', 'IND_Queens_Boulevard_Grand_Avenue-Newton_Mosaic.jpg'],
    ['1c', 'Wall_Street_Mosaic_Tile.jpg'],
    ['ee', 'Montrose_Avenue_Mosaic_Tile_005.jpg'],
    ['a9', 'IND_Queens_Boulevard_46th_Street_Mosaic.jpg'],
    ['ec', 'Christopher_Street_Sheridan_Square_Mosaic_Tile.jpg'],
    ['d2', 'Spring_Street_Station_Mosaic_Tile_007.jpg'],
    ['e0', 'NYCS_IRT_LexAve_AstorPl_WallTiles01.jpg'],
    ['c6', 'Bleecker_Street_IRT_001.JPG'],
    ['14', 'NYC_subway_Union_Square_49.JPG'],
    ['45', 'City_Hall_Station_(32092)b.jpg'],
    ['3b', 'Times_Square_Mosaic_Tile.jpg'],
    ['ab', 'IRT_Broadway-Seventh_96th_Street_Mosaic_Name_Tablet.jpg'],
    ['da', '181st_Street_Mosaic_Tile.jpg'],
    ['50', 'South_Ferry_loop_mosaics.jpg'],
    ['8b', '68th_Street_Hunter_College_Mosaic_Tile.jpg'],
    ['84', '137th_Street_City_College_Mosaic_Tile.jpg'],
    ['0d', 'Eastern_Parkway_Brooklyn_Museum_Mosaic_Tile.jpg'],
    ['f4', 'Bushwick_Avenue_Aberdeen_Street_Station_Mosaic_Tile.jpg'],
    ['17', 'DeKalb_Avenue_Mosaic_Tile.jpg'],
    ['67', 'Vernon_Jackson_Mosaic_Tile.jpg'],
    ['66', 'Cypress_mosaic_straight_view.jpg'],
    ['d1', '34th_Street_Penn_Station_Mosaic_Tile.jpg'],
    ['b1', '50th_Street_Station_Mosaic_Tile.jpg'],
    ['5b', 'IND_Queens_Boulevard_Steinway_Street_Mosaic.jpg'],
    ['35', 'Woodhaven_Blvd_Mosaic_Tile.jpg'],
    ['06', 'IND_Carroll_Street_Mosaic.jpg'],
    ['eb', 'IND_Fulton_Nostrand_Avenue_Mosaic_Name_Tablet.jpg'],
    ['71', 'IND_Concourse_182nd-183rd_Streets_Mosaic_Name_Tablet.jpg'],
    ['f3', '125TH_STREET_ELEVATED_TRAIN_PLATFORM_-_NARA_-_548254.jpg'],
    // Station signs
    ['dd', '2024-05-24_18_00_29_Southern_entrance_to_the_81st_Street_%E2%80%93_Museum_of_Natural_History_station_on_the_IND_Eighth_Avenue_Line_in_Manhattan,_New_York_City,_New_York.jpg', 960, 'thumbnail.jpg'],
    ['7c', 'Prince_Street_Station_Sign_001.jpg'],
    ['2f', '59th_Street_Columbus_Circle_Station_Sign.jpg'],
    ['cf', 'Grand_Central_42nd_Street_Station_Sign.jpg'],
    ['56', '62nd_Street_Station_Sign.jpg'],
    ['c5', '135_St_NB_plat_FC_jeh.jpg'],
    ['85', '42_Street_Eighth_column_and_ramp_vc.jpg'],
    ['d9', 'Museum_of_Natural_History_Station_Sign.jpg', 500],
    ['26', '42nd_Street_Times_Square_Station_Sign.jpg', 500],
    ['ee', '72nd_Street_Station_IRT_Broadway_Seventh_Line.jpg'],
    ['24', '42nd_Street_Times_Square_Station_Sign_001.jpg'],
    ['58', '34th_Street_Herald_Square_Station_Sign.jpg'],
    ['71', 'Bleecker_Street_Station_Sign.jpg'],
    ['44', 'Bowling_Green_Station_Sign_001.jpg'],
    ['6c', 'Christopher_Street_Stonewall_Station_Sign.jpg'],
    ['f5', '125th_Street_Station_Sign_001.jpg'],
    ['9c', 'Grand_Central_42nd_Street_Station_Sign_001.jpg'],
    ['ea', '21st_Street_Queensbridge_Station_Sign.jpg'],
    ['63', '149th_Street_Hostos_College_Station_Sign.jpg'],
    ['46', 'Coney_Island_Stillwell_Avenue_Station_Sign_001.jpg'],
    // Wayfinding
    ['83', 'Stairs_to_downtown_A_C_E_platform_at_42nd_Street_Port_Authority_Bus_Terminal.jpg'],
    ['ac', '96_Street_transfer_vc.jpg', 500],
    ['98', 'Jay_Street_MetroTech_td_22_-_IND.jpg'],
    ['39', '81_Street_exit_vc.jpg'],
    ['3b', '72_Street_IRT_staircase_vc.jpg', 500],
    ['e2', '7_Train_directional_sign_at_Grand_Central_Terminal.JPG'],
    ['ab', '14_St_7_Av_exit_vc.jpg'],
    ['ab', '14_Street_Seventh_transfer_vc.jpg', 500],
    ['46', 'Sign_at_Times_Square_IRT_Flushing_Line_platforms.jpg'],
    ['3c', '6_Train_Direction_Sign.jpg'],
    ['20', '59_Street_IRT_exit_vc.jpg'],
    ['e6', '5_Av_53_St_exit_vc.jpg'],
    ['01', 'East_Broadway_exit_vc.jpg'],
    ['f3', 'Delancey_Essex_transfer_vc.jpg'],
];

const base = 'https://thumb.wikimedia.org/wikipedia/commons/thumb/';
for (const [directory, file, width = 960, thumbnail] of commons) {
    const name = file.replaceAll('(', '%28').replaceAll(')', '%29').replaceAll(',', '%2C');
    const path = `${directory[0]}/${directory}/${name}/${width}px-${thumbnail ?? name}`;
    photos['https://commons.wikimedia.org/wiki/File:' + file] = base + path;
}

for (const file of ['vernon.jpg', 'rowan.jpg']) {
    const photo = 'https://forgotten-ny.com/wp-content/uploads/2012/01/' + file;
    photos[photo] = photo;
}

photos['https://www.nycsubway.org/perl/show?7911'] =
    'https://images.cf.nycsubway.org/images/i7000/img_7911.jpg';
photos['https://forgotten-ny.com/2020/04/new-york-central-mott-haven/'] =
    'https://forgotten-ny.com/wp-content/uploads/2020/04/NY-central.jpg';
photos['https://tribecacitizen.com/2018/01/10/nosy-neighbor-what-are-the-hudson-tubes/'] =
    'https://tribecacitizen.com/wp-content/uploads/2018/01/Hudson-Tubes-sign-at-Cortlandt-subway-station.jpg';
photos['https://forgotten-ny.com/2016/06/50th-street-el-platform-1949/'] =
    'https://forgotten-ny.com/wp-content/uploads/2016/06/50st.jpg';
photos['https://forgotten-ny.com/2014/07/bergen-street-cobble-hill-prospect-heights/'] =
    'https://forgotten-ny.com/wp-content/uploads/2014/07/bergn.testagrose.jpg';
photos['https://forgotten-ny.com/2005/11/subway-style-subway-signage-and-lighting-highlights/'] =
    'https://forgotten-ny.com/wp-content/gallery/subway-style-23rd-st-lexington/23b.jpg';
photos['https://forgotten-ny.com/2021/05/4th-street-sign/'] =
    'https://forgotten-ny.com/wp-content/uploads/2021/05/w4-st.jpg';
photos['https://forgotten-ny.com/2024/07/continental-avenue/'] =
    'https://forgotten-ny.com/wp-content/uploads/2024/07/continental-FH.jpg';
photos['https://www.nytransitmuseum.org/vignelli/'] =
    'https://www.nytransitmuseum.org/wp-content/uploads/2025/10/2005_48_285-large-1-1200x861.webp';
photos['https://forgotten-ny.com/2001/05/reliquaries-of-the-rails-more-subway-odds-and-ends-featuring-ancient-platform-lighting/'] =
    'https://forgotten-ny.com/wp-content/uploads/2001/05/61st.lmps_.jpg';
