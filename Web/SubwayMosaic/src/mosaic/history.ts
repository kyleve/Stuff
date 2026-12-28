import { studies } from './stations.ts';

// These are dates of a photograph, event or published account, not
// necessarily the manufacture of the tablet. Sources accompany each design.
const renamed = {
    'Mott Avenue': 'At 149 St in the Bronx, newer signs covered the old name. The station opened as Mott Avenue in 1905.',
    'N.Y. Central Line': 'This arrow at 149 St pointed toward the New York Central tracks. The railroad never opened a stop here.',
    'Pacific Street': 'Gold letters preserve the old BMT name at Atlantic Av–Barclays Center. The Fourth Avenue platforms opened in 1915.',
    'To Hudson Tubes': 'Cortlandt Street pointed to the Hudson & Manhattan Railroad. Hudson Terminal preceded today’s World Trade Center PATH station.',
    'To Vernon Avenue': 'The Flushing Line still pointed to Vernon Avenue after the street became Vernon Boulevard.',
    '65 St · Rowan Street': 'Look below the tablet. The exit strip gives the older name of 65th Street in Woodside.',
    '23 St · Ely Avenue': 'The two names at Court Square refer to one street. Ely Avenue became 23rd Street when Queens renumbered its roads.',
    'Van Wyck Boulevard': 'The boulevard name predates the expressway. The smaller strip below gives the station’s current name, Briarwood.',
};

const period = {
    '50 St · West End': 'A 1949 photograph shows a navy enamel plate below the little windows of the platform windscreen.',
    'Bergen St · BERG’N': 'In this 1972 view, a short pillar plate squeezes Bergen into five letters and an apostrophe.',
    '23 St · Painted pier': 'At the Lexington Avenue stop, each numeral occupied its own glazed tile on a reinforced pier.',
    'West 4 St · Track column': 'A single black digit on chipped enamel identified the stop between the express tracks.',
    'Continental Av · Forest Hills': 'A pillar at Forest Hills–71 Av kept the Continental Avenue name. The first word breaks after CONTI-, above a rule separating the two names.',
    '59 St · Lexington Av': 'A 1968 Transit Authority photograph shows a painted number above a separate LEX. AVE. plate at the stairs.',
    '61 St · Woodside': 'The 1998 renovation removed these blue twin lamps and their small station plates.',
};

const closed = {
    'Old City Hall': 'The first IRT terminal closed in 1945. Trains still use its curved track to turn around.',
    'Worth St': 'Passenger service ended in 1962 after the Brooklyn Bridge platforms extended north.',
    '18 St': 'The Lexington Avenue stop closed in 1948. The West Side station with the same number remains open.',
    '91 St': 'This local stop on Broadway closed in 1959, between 86 St and 96 St.',
    'South Ferry (loop)': 'The outer loop reopened after Hurricane Sandy. Its last period of passenger service ended in 2017.',
};

export const histories: Record<string, string> = { ...renamed, ...period, ...closed };
export const stationNotes: Record<string, string> = {
    ...histories,
    ...Object.fromEntries(studies.map(entry => [entry.name, entry.note])),
};

export const lostCollections = [
    {
        name: 'Lost New York',
        note: 'Old names, period signs and closed platforms. Some of these details are still visible today.',
        names: Object.keys(histories),
    },
    {
        name: 'Vanished names',
        note: 'Earlier street names and rail connections preserved in tile.',
        names: Object.keys(renamed),
    },
    {
        name: 'Before Helvetica',
        note: 'Enamel and painted signs on platform screens, piers and lamps.',
        names: Object.keys(period),
    },
    {
        name: 'Closed platforms',
        note: 'Five former stops on the IRT, from City Hall to the outer South Ferry loop.',
        names: Object.keys(closed),
    },
];
