import type { Design } from '../design.ts';
import { study } from '../study.ts';

const nassau: Design = {
    style: 'ind', tablet: 'indTransferLeft', background: 'nassauLanding', palette: 2, wear: .27, gloss: .51,
    text: 'BROOKLYN', colors: { field: '#193919', letter: '#e6ddca' }, grout: '#887963',
};

export const crosstown = [
    study('G26', 'Greenpoint Av · Brooklyn', ['77', 'Greenpoint_Av_mezzanine_vc.jpg'], {
        ...nassau, tablet: 'indTransferRight', background: 'greenpointLanding', wear: .21, gloss: .5,
        colors: { field: '#2d4214', letter: '#fff0e1' }, grout: '#c4ab85',
    }, 'Below the fluorescent lights a green panel points right toward the Brooklyn platform. Compare the left arrow at Nassau Avenue.'),
    study('G28', 'Nassau Av · Brooklyn', ['5d', 'Brooklyn_Directional_Tile.JPG'], nassau,
        'The long arrow points left beneath BROOKLYN. Its tail has a notch cut into two rows of white glass.'),
    study('G28', 'Nassau Av · Long Island City', ['e3', 'Long_Island_City_&_Jamaica_Directional_Tile.JPG'], {
        ...nassau, tablet: 'indTransferRight', text: 'L.I. CITY AND JAMAICA',
    }, 'The longer of the two green arrows points right. Notice the small AND between the two Queens destinations.'),
];
