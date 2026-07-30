use strict;
use Test::More 'no_plan';

use_ok('Data::Dumper');
use_ok('IBEX::DB');
use_ok('IBEX::Time');
use_ok('IBEX::LynxAPI');
use_ok('XML::Simple');

use constant {
  TESTING     => 0,
  TEST_SUBDIR => 'Lynx',
};

END{ cleanup(); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my @cfg_cols = qw(lynxaddr lynx_uri sitelic lynxtimeout lynxtries);
my @configurations = (
    {
    'version'  => '5.3',
    'lynxaddr' => 'https://secure2.lynxmed.com/PulseCheck_72SP1/Services/EPConnect.asmx',
    'lynx_uri' => 'http://epoint.lynxmed.com/',
    'sitelic'  => '6a85c11f18986e',
    'inj_inf'  => 1,
# TODO: Look more at the Lynx subtests here and determine which, if any,
# of the failing subtests can be removed.
#    'tests'    => 'WS6',
  },
  {
    'version'  => '5.2',
    'lynxaddr' => 'https://secure2.lynxmed.com/EPointWS62SP4/EPConnect.asmx',
    'lynx_uri' => 'http://epoint.lynxmed.com/',
    'sitelic'  => '6a85c11f18986e',
    'inj_inf'  => 1,
    'pps'      => PRESENTING_PROBLEMS_52(),
# TODO: Look more at the Lynx subtests here and determine which, if any,
# of the failing subtests can be removed.
#    'tests'    => 'WS6',
  },
  {
    'version'  => '5.1',
    'lynxaddr' => 'https://secure2.lynxmed.com/EPointWS62SP3/EPConnect.asmx',
    'lynx_uri' => 'http://epoint.lynxmed.com/',
    'sitelic'  => '6a85c11f18986e',
    'inj_inf'  => 1,
    'pps'      => PRESENTING_PROBLEMS_51(),
  },
);

my $SITE = 1;
my $DB = IBEX::DB->create();
my $ORG = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);

my $IBEX = IBEX::Time::timestamp();
my $HST_IBEX = IBEX::Time::subtract_days(10) . '32';

# Presenting Problem: Burn - Localized.  Should apply to all ages/genders
# and has a low VL.
my $problem = '3355';

my @patients = (
  {
    'table'   => 'pat',
    'values' => {
      'ibex'     => $IBEX,
      'site'     => $SITE,
      'lname'    => 'LynxAPI',
      'fname'    => 'Test',
      'gender'   => 'M',
      'age'      => '10',
      'ageunits' => 'Y',

    },
  },
);


# CPT Descriptions
my %cpt_descriptions = (
  '96360' => 'Intravenous infusion, hydration; initial, 31 minutes to 1 hour',
  '96361' => 'Intravenous infusion, hydration; each additional hour',
  '96365' => 'Intravenous infusion; initial, up to 1 hour',
  '96366' => 'Intravenous infusion; each additional hour',
  '96367' => 'Intravenous infusion; additional sequential infusion, up to 1 hour',
  '96368' => 'Intravenous infusion; concurrent infusion',
  '96374' => 'Injection; intravenous push, single or initial drug',
  '96375' => 'Injection; each add. sequential IV push of a new drug',
  '96376' => 'Injection; each add. sequential IV push of the same drug',
  '96409' => 'Chemo administration; IV, push technique, single or initial drug',
  '96411' => 'Chemo administration; IV, push technique, each additional drug',
  '96413' => 'Chemo administration, IV infusion technique; up to 1 hour, single or initial drug',
  '96415' => 'Chemo administration, IV infusion technique; each additional hour',
  '96417' => 'Chemo administration, IV infusion technique; each additional sequential infusion (different drug), up to 1 hour',
);

# Injection/Infusion tests that are known to work across all versions of the
# web service
my @ii_tests = (
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '2',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '2',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '2',
        'start'    => IBEX::Time::add_minutes(10, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 0,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '2',
        'start'    => IBEX::Time::add_minutes(10, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 0,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '2',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '2',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '2',
        'start'    => IBEX::Time::add_minutes(10, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 0,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96374',
        'modifier' => 59,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr(IBEX::Time::add_minutes(3, $IBEX), 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '#1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Lasix',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '#1',
        'start'    => $IBEX,
        'duration' => 0,
        'med_name' => 'Morphine',
      },
      '3' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '#1',
        'start'    => IBEX::Time::add_minutes(1, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 0,
        'med_name' => 'Lasix',
      },
      '4' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '#2',
        'start'    => IBEX::Time::add_minutes(3, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 16,
        'med_name' => 'Nitroglycerin ER',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '2',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '2',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '2',
        'start'    => IBEX::Time::add_minutes(10, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 31,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '2',
        'start'    => IBEX::Time::add_minutes(10, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 31,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 33,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '2',
        'start'    => $IBEX,
        'duration' => 33,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 33,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '2',
        'start'    => $IBEX,
        'duration' => 33,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 33,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '2',
        'start'    => IBEX::Time::add_minutes(10, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 33,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 2,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 33,
        'med_name' => 'Med 1',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '2',
        'start'    => IBEX::Time::add_minutes(10, $IBEX) . substr($IBEX, 12, 2),
        'duration' => 33,
        'med_name' => 'Med 1',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 61,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 61,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 61,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 75,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 75,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96365',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 90,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 90,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96366',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 91,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96361',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96360',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 91,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 1,
        'med_name' => 'Med 5',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 1,
        'med_name' => 'Med 5',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 5',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 5,
        'med_name' => 'Med 6',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 5,
        'med_name' => 'Med 6',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96360',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 6',
      },
    },
  },
  {
    'CPTs' => [{
      'cpt' => '96374',
      'modifier' => undef,
      'units' => 1,
      'charge_date' => substr($IBEX, 0, 12),
    }],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96366',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96361',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96360',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96374',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96368',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96366',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96361',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96360',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96374',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96368',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96366',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96361',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96360',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96374',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 3',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96368',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96366',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96361',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96360',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96361',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_minutes(31, substr($IBEX, 0, 12)),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96361',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_minutes(30, substr($IBEX, 0, 12)),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96366',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 2',
      },
    },
  },
  {
    'CPTs' => [
      { 'cpt' => '96375',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
      { 'cpt' => '96366',
        'modifier' => undef,
        'units' => 4,
        'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
      },
      { 'cpt' => '96365',
        'modifier' => undef,
        'units' => 1,
        'charge_date' => substr($IBEX, 0, 12),
      },
    ],
    'meds' => {
      '1' => {
        'iv_type'  => 'Infusion',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 300,
        'med_name' => 'Med 3',
      },
      '2' => {
        'iv_type'  => 'Hydration',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 31,
        'med_name' => 'Med 4',
      },
      '3' => {
        'iv_type'  => 'Injection',
        'iv_site'  => '1',
        'start'    => $IBEX,
        'duration' => 30,
        'med_name' => 'Med 2',
      },
    },
  },
);

my $time_at_end_of_day = substr($IBEX, 0, 8) . '2250';## used to test cross-midnight I&I
my %extra_ii_tests = (
  '5.3' => [
    {
      'CPTs' => [
        { 'cpt' => '96366',
          'modifier' => undef,
          'units' => 1,
          'charge_date' => IBEX::Time::add_hours(1, $time_at_end_of_day),
        },
        { 'cpt' => '96366',
          'modifier' => undef,
          'units' => 6,
          'charge_date' => IBEX::Time::add_hours(2, $time_at_end_of_day),
        },
        { 'cpt' => '96365',
          'modifier' => undef,
          'units' => 1,
          'charge_date' => $time_at_end_of_day,
        },
      ],
      'meds' => {
        '1' => {
          'iv_type'  => 'Infusion',
          'iv_site'  => '1',
          'start'    => $time_at_end_of_day,
          'duration' => 480,
          'med_name' => 'Med 1',
        },
      },
    },
    {
      'CPTs' => [
        { 'cpt' => '96374',
          'modifier' => 59,
          'units' => 1,
          'charge_date' => IBEX::Time::add_minutes(30, substr($IBEX, 0, 12)),
        },
        { 'cpt' => '96361',
          'modifier' => undef,
          'units' => 2,
          'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
        },
        { 'cpt' => '96360',
          'modifier' => undef,
          'units' => 1,
          'charge_date' => substr($IBEX, 0, 12),
        },
      ],
      'meds' => {
        '1' => {
          'iv_type'  => 'Hydration',
          'iv_site'  => '1',
          'start'    => $IBEX,
          'duration' => 180,
          'med_name' => 'Med 1',
        },
        '2' => {
          'iv_type'  => 'Injection',
          'iv_site'  => '2',
          'start'    => IBEX::Time::add_minutes(30, $IBEX) . substr($IBEX, 12, 2),
          'duration' => 30,
          'med_name' => 'Med 2',
        },
      },
    },
  ],
  '5.2' => [
    {
      'CPTs' => [
        { 'cpt' => '96366',
          'modifier' => undef,
          'units' => 7,
          'charge_date' => IBEX::Time::add_hours(1, $time_at_end_of_day),
        },
        { 'cpt' => '96365',
          'modifier' => undef,
          'units' => 1,
          'charge_date' => $time_at_end_of_day,
        },
      ],
      'meds' => {
        '1' => {
          'iv_type'  => 'Infusion',
          'iv_site'  => '1',
          'start'    => $time_at_end_of_day,
          'duration' => 480,
          'med_name' => 'Med 1',
        },
      },
    },
    {
      'CPTs' => [
        { 'cpt' => '96374',
          'modifier' => 59,
          'units' => 1,
          'charge_date' => IBEX::Time::add_minutes(30, substr($IBEX, 0, 12)),
        },
        { 'cpt' => '96361',
          'modifier' => undef,
          'units' => 2,
          'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
        },
        { 'cpt' => '96360',
          'modifier' => undef,
          'units' => 1,
          'charge_date' => substr($IBEX, 0, 12),
        },
      ],
      'meds' => {
        '1' => {
          'iv_type'  => 'Hydration',
          'iv_site'  => '1',
          'start'    => $IBEX,
          'duration' => 180,
          'med_name' => 'Med 1',
        },
        '2' => {
          'iv_type'  => 'Injection',
          'iv_site'  => '2',
          'start'    => IBEX::Time::add_minutes(30, $IBEX) . substr($IBEX, 12, 2),
          'duration' => 30,
          'med_name' => 'Med 2',
        },
      },
    },
  ],
  '5.1'  => [
    {
      'CPTs' => [
        { 'cpt' => '96374',
          'modifier' => 59,
          'units' => 1,
          'charge_date' => IBEX::Time::add_minutes(30, substr($IBEX, 0, 12)),
        },
        { 'cpt' => '96361',
          'modifier' => undef,
          'units' => 2,
          'charge_date' => IBEX::Time::add_hours(1, substr($IBEX, 0, 12)),
        },
        { 'cpt' => '96360',
          'modifier' => undef,
          'units' => 1,
          'charge_date' => substr($IBEX, 0, 12),
        },
      ],
      'meds' => {
        '1' => {
          'iv_type'  => 'Hydration',
          'iv_site'  => '1',
          'start'    => $IBEX,
          'duration' => 180,
          'med_name' => 'Med 1',
        },
        '2' => {
          'iv_type'  => 'Injection',
          'iv_site'  => '2',
          'start'    => IBEX::Time::add_minutes(30, $IBEX) . substr($IBEX, 12, 2),
          'duration' => 30,
          'med_name' => 'Med 2',
        },
      },
    },
  ],
);

# Presenting Problem Tests
my @presenting_problem_tests;
# Get unknown/other gender mapping
my $mapping_gender = substr($ORG->{'opts'},93,1);

# Get list of all presenting problems
my $sql = "SELECT problem_id,description,male,female,min_days,max_days,status FROM lynx_problem WHERE (vl_maximum IS NOT null AND vl_maximum>0) ORDER BY description";
while (my $res = $DB->select_rows($sql)) {
  # Inactive presenting problems that were not active in a previous, tested
  # release can be ignored.
  if ($res->{'status'} ne 'A') {
    unless(grep { $_->{'problem_id'} == $res->{'problem_id'} } @{ALL_PROBLEMS()}) {
      next;
    }
  }
  push(@presenting_problem_tests, $res);
}

# Visit Level Tests
my @vl_tests = (
  {
    'name'       => 'Level 1',
    'CPT'        => '99281',
    'problem_id' => '3493',
    'vl_data'    => [
      [54410, 54110, 54510],
      [54401, 54110, 54510],
      [54410, 54110, 54201, 54510],
      [54410, 54110, 54202, 54510],
    ],
  },
  {
    'name'    => 'Level 2',
    'CPT'     => '99282',
    'vl_data' => [
      [54410],
      [54410, 54110],
    ],
  },
  {
    'name'    => 'Level 3',
    'CPT'     => '99283',
    'vl_data' => [
      [54410, 54101],
      [54410, 54102],
      [54401, 54110, 54510],
      [54410, 54110, 54201],
      [54410, 54110, 54510, 54601],
      [54410, 54110, 54201, 54204],
    ],
  },
  {
    'name'    => 'Level 4',
    'CPT'     => '99284',
    'vl_data' => [
      [54410, 54110, 54504],
      [54403, 54101, 54501],
      [54410, 54110, 54304, 54510],
      [54404, 54601, 54110, 54510],
      [54410, 54110, 54501, 54601],
      [54410, 54110, 54304, 54303, 54510],
      [54410, 54110, 54201, 54204, 54205],
      [54410, 54110, 54201, 54204, 54205, 54301],
    ],
  },
  {
    'name'    => 'Level 5',
    'CPT'     => '99285',
    'vl_data' => [
      [54403, 54110, 54504],
      [54404, 54601, 54101, 54510],
      [54404, 54601, 54102, 54510],
      [54404, 54102, 54601, 54501],
      [54404, 54102, 54601, 54510, 54301],
      [54403, 54102, 54301, 54302, 54510],
      [54410, 54110, 54201, 54204, 54205, 54502],
      [54410, 54110, 54302, 54303, 54304, 54510],
      [54410, 54110, 54201, 54204, 54205, 54301, 54302],
    ],
  },
  {
    'name'    => 'Critical Care',
    'CPT'     => '99291',
    'vl_data' => [
      [54404, 54110, 54601, 54504],
      [54404, 54102, 54601, 54502],
      [54404, 54102, 54601, 54503],
      [54404, 54102, 54601, 54504],
      [54404, 54102, 54601, 54505],
      [54404, 54102, 54601, 54510, 54304],
      [54404, 54301, 54302, 54303, 54110, 54205, 54501, 54601],
      [54404, 54102, 54504, 54601, 54201, 54202, 54203, 54204, 54301],
    ],
  },
);

foreach my $pat (@patients) {
  my @cols = keys(%{$DB->select_row("SELECT TOP 1 * FROM $pat->{'table'}")});

  my $SQL = "INSERT INTO $pat->{'table'} (" . join(',', @cols) . ") VALUES (" . join(',', (('?') x @cols)) . ")";
  $DB->execute($SQL, map { $pat->{'values'}->{$_} || 0 } @cols);
}

$DB->execute("UPDATE org SET svccs=? WHERE site=?", $SITE, $SITE);

my %tested;
foreach my $cfg (@configurations) {
  my $test_key = join('|', map { $cfg->{$_} } sort { lc $a cmp lc $b } grep { $_ ne 'version' } keys(%{$cfg}));
  next if ($tested{$test_key}++);

  $cfg->{'lynxtimeout'}  = 30;
  $cfg->{'lynxtries'} = 3;

  # Only test visit levels once per configuration
  my $tested_vls;

  # Update org table configuration information for E/Point
  $DB->execute("UPDATE org SET " . join(',', map { "$_=?" } @cfg_cols) . " WHERE site=?", (map { $cfg->{$_} } @cfg_cols), $SITE);

  # Add Lynx subtests from XML if present
  my @extra_tests;
  if (exists $cfg->{'tests'}) {
    my $subtest_dir = $ORG->{'root'} . '\\root\\t\\' . TEST_SUBDIR . '\\';
    if (-d $subtest_dir . $cfg->{'tests'}) {
      my %test_list;
      my $remove_dir = $subtest_dir . $cfg->{'tests'} . '\\';
      $remove_dir =~ s/\\+/\\/g;
      load_subtests($subtest_dir, $cfg->{'tests'}, \%test_list);

      foreach(keys(%test_list)) {
        # PulseCheck does not use this stuff yet
        # TODO: Should ComplexConcurrent_Bolus really be skipped?
        next if $_ =~ /_Chemo|_ComplexConcurrent_Bolus/i;

        s/\\+/\\/g;
        my $test_name = $_;
        $test_name =~ s/^\Q$remove_dir//;

        push(@extra_tests, {'test_name' => $test_name, 'test_dir' => $_});
      }
      @extra_tests = sort { $a->{'test_dir'} cmp $b->{'test_dir'} } @extra_tests;
    }

    foreach my $e (@extra_tests) {
      my $message = XMLin($e->{'test_dir'} . '\\message.xml', 'ForceArray' => ['IV']);
      my $response_file = $e->{'test_dir'} . '\\response_expected.xml';

      if (TESTING && -e $e->{'test_dir'} . '\\hospConfig.xml') {
        diag($e->{'test_dir'} . '\\' . $e->{'test_name'} . ' has extra config');
      }

      # Response XML has some stuff XML::Simple does not seem to understand,
      # so we have to play with it a bit
      my @xml;
      open my $response, '<', $response_file;
      while(<$response>) {
        if (/<\?Constraint/) {
          s/<\?Constraint/<Constraint/;
          s/\?>/\/>/;
          s/Node(?:MinMax|ChildValue)Count //;
          tr/''/""/;#It's annoying that we need to do this
        }
        push(@xml, $_);
      }
      close $response;
      $xml[0] = '<?xml version="1.0" encoding="utf-8"?>';
      my $response = XMLin(join('', @xml), 'ForceArray' => 1);

      # Turn Lynx meds XML into the structure used by this test
      my @meds_list = @{$message->{'IV'}};
      my ($losecs, %meds);
      foreach(sort { $a->{'StartDateTime'} cmp $b->{'StartDateTime'} } @meds_list) {
        $losecs++;
        my $start = date_to_timestamp($_->{'StartDateTime'});
        my $stop = !ref $_->{'StopDateTime'} ? date_to_timestamp($_->{'StopDateTime'}) : '';
        $stop ||= $start;
        my $duration = IBEX::Time::diff_minutes($start, $stop);
        $duration = 0 if $duration < 0;
        $meds{$losecs} = {
          'iv_type'  => $_->{'IVType'},
          'start'    => $start,
          'duration' => $duration,
          'med_name' => $_->{'Medication'}->{'Name'} || '',
          'dosage'   => $_->{'Medication'}->{'Dosage'} || '',
        };
      }
      $e->{'meds'} = \%meds;

      # Get expected CPTs and put them into the structure used by this test
      my @CPTs;
      if (-e $e->{'test_dir'} . '\\hospConfig.xml') {
        my $hospConfig = XMLin($e->{'test_dir'} . '\\hospConfig.xml');
        if ($hospConfig->{'configItem'}->{'EP_IV_Bolus_Generates_96376'}->{'content'} eq '-1') {
          push(@CPTs, '96376');
        }
      }

      foreach(@{$response->{'Constraint'}}) {
        if ($_->{'Child'} eq 'CPT') {
          if ($_->{'Count'} > 1) {
            push(@CPTs, $_->{'Value'} . ' x ' . $_->{'Count'});
          } else {
            push(@CPTs, $_->{'Value'});
          }
        } elsif ($_->{'Child'} eq 'Modifiers') {
          my $mod = $_->{'Value'};
          $CPTs[0] =~ s/(\d{5})/$1$mod/;
        }
      }
      $e->{'CPTs'} = [sort { $b cmp $a } @CPTs];
    }
  }

  foreach my $pat (@patients) {
    my $LynxAPI = IBEX::LynxAPI->new($SITE, $pat->{'values'}->{'ibex'});

    my @run_ii_tests;
    if ($cfg->{'inj_inf'}) {
      @run_ii_tests = (@ii_tests, @extra_tests);
      if (exists $extra_ii_tests{$cfg->{'version'}}) {
        push(@run_ii_tests, @{$extra_ii_tests{$cfg->{'version'}}});
      }
    } else {
      @run_ii_tests = ({'meds' => {}, 'CPTs' => []});
    }

    foreach(@run_ii_tests) {
      my %send_meds = %{$_->{'meds'}};
      foreach(values(%send_meds)) {
        my $stop_time = IBEX::Time::add_minutes($_->{'duration'}, $_->{'start'}) . substr($_->{'start'}, 12, 2);
        $_->{'stop_time'}  = (IBEX::Time::injection_infusion_date_times($stop_time))[1];
        $_->{'start_time'} = (IBEX::Time::injection_infusion_date_times($_->{'start'}))[1];
      }
      my ($ret, @cpts);
      unless($tested_vls) {
        foreach my $vl_test (@vl_tests) {
          my $problem_id = $vl_test->{'problem_id'} ? $vl_test->{'problem_id'} : $problem;
          foreach my $vl_data (@{$vl_test->{'vl_data'}}) {
            $LynxAPI->{'errors'} = [];

            ## 54601 is the checkbox for 30 minutes critical care, so we want to make sure to send the time
            ## if simulating the box being selected
            my $crit_care_time = ((grep { $_ == 54601 } @{$vl_data}) ? 30 : '');
            $ret = $LynxAPI->calculate_level([$problem_id], $vl_data, \%send_meds, $crit_care_time);

            my @errors = $LynxAPI->get_errors();
            unless(ok(!(@errors), "No errors encountered")) {
              diag("Errors encountered testing version $cfg->{'version'} with $pat->{'values'}->{'ibex'}:\n" . join("\n", @errors));
              diag("Sent calculator data: " . join(',', @{$vl_tests[0]->{'vl_data'}->[0]}));
              my %med_dump = %send_meds;
              foreach(values(%send_meds)) {
                delete $_->{'start'};
                delete $_->{'duration'};
              }
              diag("Sent med data: " . Dumper(\%med_dump));
              next;
            }
            @cpts = @{$ret};
            my $vl_cpt = shift @cpts;
            unless(is($vl_cpt->{'cpt'}, $vl_test->{'CPT'}, 'V' . $cfg->{'version'} . ' actual and expected Visit Level (' . $vl_test->{'name'} . ') CPTs match')) {
              diag("Sent calculator data: " . join(',', @{$vl_data}));
              diag(Dumper($LynxAPI));
            }
          }
        }
        $tested_vls = 1;
      } else {
        $LynxAPI->{'errors'} = [];
        $ret = $LynxAPI->calculate_level([$problem], $vl_tests[0]->{'vl_data'}->[0], \%send_meds);
        @cpts = @{$ret};
        my @errors = $LynxAPI->get_errors();
        unless(ok(!(@errors), "No errors encountered")) {
          diag("Errors encountered testing version $cfg->{'version'} with $pat->{'values'}->{'ibex'}:\n" . join("\n", @errors));
          diag("Sent calculator data: " . join(',', @{$vl_tests[0]->{'vl_data'}->[0]}));
          my %med_dump = %send_meds;
          foreach(values(%send_meds)) {
            delete $_->{'start'};
            delete $_->{'duration'};
          }
          diag("Sent med data: " . Dumper(\%med_dump));
          next;
        }
        shift @cpts;
      }

      if (@cpts || @{$_->{'CPTs'}}) {
        unless(check_cpts(\@cpts, $_->{'CPTs'}, $_->{'meds'}, $_->{'test_name'}, $cfg)) {
          if(exists($_->{'test_name'})) {
            diag("Tested subtest $_->{'test_name'} in version $cfg->{'version'} with");
          } else {
            diag("Tested in version $cfg->{'version'} with");
          }
          my %med_dump = %{$_->{'meds'}};
          foreach(values(%med_dump)) {
            delete $_->{'start'};
            delete $_->{'duration'};
          }
          my @errors = $LynxAPI->get_errors();
          unless(ok(!(@errors), "No errors encountered")) {
            diag("Errors encountered testing version $cfg->{'version'} with $pat->{'values'}->{'ibex'}:\n" . join("\n", @errors));
          }
          diag(Dumper(\%med_dump));
        }
      }
    }

    # Test each presenting problem/gender/age combination
    my @test_pps;
    if (exists $cfg->{'pps'} && ref $cfg->{'pps'} eq ref []) {
      @test_pps = @{$cfg->{'pps'}};
    } else {
      @test_pps = @presenting_problem_tests;
    }

    foreach my $pp (@test_pps) {

      # Min/max age combinations
      my @age_list = ($pp->{'min_days'}, $pp->{'max_days'});

      my $status = ($pp->{'status'} eq 'I') ? 'Inactive ' : undef;

      # Gender combinations
      my @gen_list;
      push(@gen_list, 'M') if ($pp->{'male'} == -1);
      push(@gen_list, 'F') if ($pp->{'female'} == -1);

      # If this problem is only supposed to be valid for one gender,
      # and the other/unknown gender mapping for the site matches that
      # gender, test other/unknown genders
      #
      # TODO: Make this better...  Do not rely on site setting
      if (scalar(@gen_list) == 1 && $gen_list[0] eq $mapping_gender) {
        push(@gen_list, 'O');
      }

      foreach my $gen (@gen_list) {

        # If unknown/other gender, need to update pat table for this patient and
        # recreate the LynxAPI object in order to test lib57's internal mapping
        # code...  Did not want to recreate mapping code here.
        if ($gen eq 'O') {
          $DB->execute("UPDATE pat SET gender='$gen' WHERE site=$SITE AND ibex='$pat->{'values'}->{'ibex'}'");

          $LynxAPI = IBEX::LynxAPI->new($SITE, $pat->{'values'}->{'ibex'});

          unless(is($LynxAPI->{'gender'}, $mapping_gender, 'Other gender properly updated to the mapping gender')) {
            ##As a sanity check, I want to make sure the gender is correct.
            my $sql = "select gender from pat where site = $SITE and ibex = '$pat->{'values'}->{'ibex'}'";
            my $pat = $DB->select_row($sql);
            diag('Gender was updated to ' . $pat->{'gender'});
          }
        }

        # Check outside age range limits when limit does not start at 1 and/or
        # end at 46355.  Despite having min and max ages defined in the DB,
        # presenting problems with those limits are not actually age-limited.
        my (@test_ages, %outliers);
        if ($age_list[0] > 1) {
          my $outlier = ($age_list[0] - 1);
          push(@test_ages, $outlier);
          $outliers{$outlier}++;
        }
        push(@test_ages, @age_list);
        if ($age_list[-1] < 46355) {
          my $outlier = ($age_list[-1] + 1);
          push(@test_ages, $outlier);
          $outliers{$outlier}++;
        }
        foreach my $age (@test_ages) {
          my $str = "${status}PP $gen$age" . "D '" . $pp->{'description'} . "'";

          # Cheating in case site 255 gets messed up
          $LynxAPI->{'site'} = 1;

          # Override gender pulled from pat table, unless testing unknown/other gender
          $LynxAPI->{'gender'} = $gen unless ($gen eq 'O');

          # Override age pulled from pat table
          $LynxAPI->{'age'} = $age;

          $LynxAPI->{'errors'} = [];

          # Calculate, store error if necessary
          my $result = calculate($LynxAPI, $cfg->{'version'}, $pp->{'problem_id'});
          if (exists $outliers{$age}) {
            unless(isnt($result, -1, "$str invalid in " . $cfg->{'version'})) {
              diag("$str returned '$result'");
            }
          } else {
            unless(is($result, -1, "$str valid in " . $cfg->{'version'})) {
              diag("$str returned '$result'");
            }
          }
        }
      }
    }
  }
}


# Run calculate_level on patient with given presenting problem
sub calculate {
  my ($api, $version, $problem) = @_;

  my $cpt_codes = $api->calculate_level([$problem], [54401,54110,54510], {});
  my @cpts = ref $cpt_codes eq ref [] ?  @{$cpt_codes} : ();

  return ($cpts[0]->{'cpt'} =~ /^(?:EDVL0|\d{5,7})$/ ? -1 : ($api->get_errors())[-1]);
}

sub cleanup {
  return unless $DB && ref $DB eq 'IBEX::DB';

  foreach my $pat (@patients) {
    $DB->execute("DELETE FROM $pat->{'table'} WHERE ibex=? AND site=?", @{$pat->{'values'}}{'ibex','site'});
  }
  $DB->execute("UPDATE org SET " . join(',', map { "$_=?" } @cfg_cols) . " WHERE site=?", (map { $ORG->{$_} } @cfg_cols), $SITE);
}

sub check_cpts {
  my ($received, $expected, $meds, $test_name, $cfg) = @_;
  my $failures;

  if (TESTING) {
    my (%got_cpts, %expect_cpts);
    foreach(@{$received}) {
      my $cpt = $_->{'cpt'};
      my $qty = $_->{'qty'} || 1;
      $got_cpts{$cpt} = $qty;
    }
    foreach(@{$expected}) {
      my $cpt = $_->{'cpt'};
      my $qty = $_->{'qty'} || 1;
      $expect_cpts{$cpt} = ($qty || 1);
    }
    my $msg = "Sending the following injections/infusions";
    $msg .= " from subtest $test_name" if $test_name =~ /\S/;
    diag("$msg:");
    my @meds_descriptions;
    foreach(sort { lc $a->{'med_name'} cmp lc $b->{'med_name'} } values(%{$meds})) {
      push(@meds_descriptions, "$_->{'med_name'} $_->{'iv_type'} at site $_->{'iv_site'} starting at $_->{'start_time'} and continuing for $_->{'duration'} minutes");
      diag("  " . $meds_descriptions[-1]);
    }
    diag("Returned the following CPTS: " . join(', ', map { $_->{'cpt'} } @{$received}));
    $failures += do_check([$expected, \%got_cpts], [$received, \%expect_cpts]);

    ok(!$failures, "Actual and expected Injection/Infusion CPTs match");
    diag("");
    return !$failures;
  }
  else {
    my (@temp_rcvd, @temp_expt);

    ## The date calculations for CPTs were calculated differently in the version used by 5.2,
    ## so we'll just do a basic check to see if a valid-looking date is returned
    if ($cfg->{'version'} < 5.2) {
      foreach my $rcvd (@{$received}) {
        my %temp_rcvd = %{$rcvd};
        my $rcvd_date = delete $temp_rcvd{'charge_date'};
        my $should_be_date = substr($IBEX, 0, length($rcvd_date));
        ok($rcvd_date >= $should_be_date, "Received date $rcvd_date is at least the substringed \$IBEX ($should_be_date) for version $cfg->{'version'}");
        push @temp_rcvd, \%temp_rcvd;
      }
      foreach my $expect (@{$expected}) {
        my %temp_expt = %{$expect};
        delete $temp_expt{'charge_date'};
        push @temp_expt, \%temp_expt;
      }
    }
    else {
      @temp_expt = @{$expected};
      @temp_rcvd = @{$received};
    }

    unless(is_deeply(\@temp_rcvd, \@temp_expt, 'Actual and expected Injection/Infusion CPTs match')) {
      diag("Expected: " . Dumper($expected));
      diag("Received: " . Dumper($received));
      return 0;
    }
    return 1;
  }
}

sub date_to_timestamp {
  my $datetime = shift;

  my ($date, $t) = split(/\s+/, $datetime);
  my ($month, $day, $year) = split(/\//, $date);
  my ($hour, $minute) = split(/:/, $t);

  return $year . sprintf('%02d', $month) . sprintf('%02d', $day) . sprintf('%02d', $hour) . sprintf('%02d', $minute) . '00';
}

sub do_check {
  my @checks = @_;
  my (%described, $failures);

  foreach my $c (@checks) {
    foreach(@{$c->[0]}) {
      my $cpt = $_->{'cpt'};
      my $qty = $_->{'units'};

      $qty ||= 1;
      if ($c->[1]->{$cpt} != $qty) {
        diag("  " . ($c eq $checks[0] ? 'Expected' : 'Received') . " CPT $_->{'cpt'} is not in " . ($c eq $checks[0] ? 'received' : 'expected') . " CPTs");
        $failures++;
      }
      diag("  $_->{'cpt'}: " . $cpt_descriptions{$cpt}) unless $described{$cpt}++;
      unless($cpt_descriptions{$cpt} =~ /\S/) {
        diag("  CPT $cpt needs a description!");
      }
    }
  }

  return $failures;
}

sub load_subtests {
  my ( $root, $dir, $list ) = @_;

  opendir my $DIR, "$root\\$dir";
  foreach my $file ( readdir $DIR ) {
    next if $file =~ /^\./;
    if ( -d "$root\\$dir\\$file" ) {
      load_subtests( $root, "$dir\\$file", $list );
    } elsif ($file =~ /^message\.xml$/) {
      $list->{$root . '\\' . $dir} = 1;
    }
  }
  closedir $DIR;

  return;
}

use constant {
  PRESENTING_PROBLEMS_52 => [
    {'problem_id' => '4789', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abdomen Injury'},
    {'problem_id' => '3363', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abdominal Distention'},
    {'problem_id' => '3364', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abdominal Pain'},
    {'problem_id' => '3487', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abdominal Pain Re-evaluation'},
    {'problem_id' => '6315', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Abdominal Problem'},
    {'problem_id' => '6306', 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => 'Abdominal Problem'},
    {'problem_id' => '6324', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abnormal Diagnostic Test'},
    {'problem_id' => '6578', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abnormal EKG'},
    {'problem_id' => '5427', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abrasion (complicated)'},
    {'problem_id' => '5385', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abrasion (minor)'},
    {'problem_id' => '5354', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abscess (complicated)'},
    {'problem_id' => '5355', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Abscess (simple)'},
    {'problem_id' => '3499', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Acne'},
    {'problem_id' => '3474', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Agitation or Violent Behavior'},
    {'problem_id' => '5341', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Allergic Reaction - Major'},
    {'problem_id' => '5338', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Allergic Reaction - Minor'},
    {'problem_id' => '3439', 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Altered Gait'},
    {'problem_id' => '3391', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Altered Mental Status'},
    {'problem_id' => '6559', 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => 'Altered Mental Status'},
    {'problem_id' => '3460', 'min_days' => '4384', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'Amenorrhea'},
    {'problem_id' => '3392', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Anemia'},
    {'problem_id' => '3424', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Anthrax Exposure'},
    {'problem_id' => '3475', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Anxiety'},
    {'problem_id' => '3290', 'min_days' => '1', 'max_days' => '2557', 'female' => '-1', 'male' => '-1', 'description' => 'Apnea - Pediatric'},
    {'problem_id' => '5195', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Apnea Episode - Adult'},
    {'problem_id' => '5348', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Arm Injury-Pain-Swelling'},
    {'problem_id' => '6277', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Aspiration'},
    {'problem_id' => '3425', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Axilla Abscess'},
    {'problem_id' => '4790', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Back Injury-Pain-Swelling'},
    {'problem_id' => '3426', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Biologic Exposure'},
    {'problem_id' => '3360', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bite - Cat, Dog, Snake or Other Animal'},
    {'problem_id' => '3361', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bite - Human'},
    {'problem_id' => '4795', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bite - Insect -  Uncomplicated'},
    {'problem_id' => '6791', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bite - Insect - Complicated'},
    {'problem_id' => '6796', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bite - Marine or Venomous Snake'},
    {'problem_id' => '6795', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bite/Exposure - Bat'},
    {'problem_id' => '4794', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bite/Sting - Ant, Bee or Spider'},
    {'problem_id' => '4826', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Blood Pressure Check'},
    {'problem_id' => '5333', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Body Aches (general)'},
    {'problem_id' => '3291', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bradycardia'},
    {'problem_id' => '3461', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Breast Problem'},
    {'problem_id' => '6322', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Bruise(s) - Non Traumatic'},
    {'problem_id' => '3354', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Burn - Extensive'},
    {'problem_id' => '3355', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Burn - Localized'},
    {'problem_id' => '3489', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Burn Re-evaluation'},
    {'problem_id' => '5393', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Carbon Monoxide (CO) Exposure'},
    {'problem_id' => '3292', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cardiac and/or Respiratory  Arrest'},
    {'problem_id' => '3296', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cardiac Device Problem - AICD or Pacemaker'},
    {'problem_id' => '6467', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cardiac Problem'},
    {'problem_id' => '6839', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cast Re-evaluation'},
    {'problem_id' => '3490', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cast/Splint/Ortho Device Problem'},
    {'problem_id' => '3427', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cellulitis'},
    {'problem_id' => '6840', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cellulitis Re-evaluation'},
    {'problem_id' => '3346', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Chemical Burn'},
    {'problem_id' => '5394', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Chemical Exposure'},
    {'problem_id' => '6812', 'min_days' => '4384', 'max_days' => '6209', 'female' => '-1', 'male' => '-1', 'description' => 'Chest Pain - Adolescent'},
    {'problem_id' => '6813', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Chest Pain - Adult'},
    {'problem_id' => '3298', 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => 'Chest Pain - Pediatric'},
    {'problem_id' => '3428', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Chicken Pox Exposure'},
    {'problem_id' => '6291', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Chills'},
    {'problem_id' => '5391', 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => 'Choking - Pediatric'},
    {'problem_id' => '6678', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Clavicle Injury-Pain-Swelling'},
    {'problem_id' => '6665', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Coccyx Injury'},
    {'problem_id' => '3365', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Constipation'},
    {'problem_id' => '3299', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cool Extremity'},
    {'problem_id' => '3300', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cough'},
    {'problem_id' => '6421', 'min_days' => '57', 'max_days' => '2557', 'female' => '-1', 'male' => '-1', 'description' => 'Croup'},
    {'problem_id' => '5443', 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => 'Cyanosis'},
    {'problem_id' => '3500', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Cyst'},
    {'problem_id' => '4827', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Death Services'},
    {'problem_id' => '3347', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Decompression Illness'},
    {'problem_id' => '6445', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Decreased Blood Sugar'},
    {'problem_id' => '6842', 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'Decreased Fetal Movement'},
    {'problem_id' => '6449', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Decreased Oxygen Level'},
    {'problem_id' => '3501', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Decubitus Ulcers'},
    {'problem_id' => '3394', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dehydration'},
    {'problem_id' => '3393', 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => 'Dehydration - Infant'},
    {'problem_id' => '3462', 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'Delivery'},
    {'problem_id' => '5289', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dental Pain'},
    {'problem_id' => '5288', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dental Trauma'},
    {'problem_id' => '3476', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Depression'},
    {'problem_id' => '6455', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dialysis'},
    {'problem_id' => '6300', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dialysis Shunt Problem'},
    {'problem_id' => '3366', 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Diarrhea - Adult'},
    {'problem_id' => '3367', 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => 'Diarrhea - Pediatric'},
    {'problem_id' => '3334', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Difficulty Swallowing'},
    {'problem_id' => '3450', 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Diplopia'},
    {'problem_id' => '3610', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Direct Admit'},
    {'problem_id' => '6408', 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dizziness'},
    {'problem_id' => '5392', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Drug Screen'},
    {'problem_id' => '6815', 'min_days' => '4384', 'max_days' => '6209', 'female' => '-1', 'male' => '-1', 'description' => 'Dyspnea - Adolescent'},
    {'problem_id' => '6814', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dyspnea - Adult'},
    {'problem_id' => '3303', 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => 'Dyspnea - Pediatric'},
    {'problem_id' => '288', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dystonic Reaction'},
    {'problem_id' => '6297', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Dysuria / Frequency'},
    {'problem_id' => '6414', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ear Drainage'},
    {'problem_id' => '3317', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ear Foreign Body'},
    {'problem_id' => '3319', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ear Pain'},
    {'problem_id' => '6670', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ear Problem'},
    {'problem_id' => '6561', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ear Re-evaluation'},
    {'problem_id' => '6817', 'min_days' => '4384', 'max_days' => '6209', 'female' => '-1', 'male' => '-1', 'description' => 'Edema - Adolescent'},
    {'problem_id' => '6816', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Edema - Adult'},
    {'problem_id' => '3532', 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => 'Edema - Pediatric'},
    {'problem_id' => '6403', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Elbow Injury-Pain-Swelling'},
    {'problem_id' => '6436', 'min_days' => '169', 'max_days' => '2557', 'female' => '-1', 'male' => '-1', 'description' => 'Elbow Nursemaid\'s Injury'},
    {'problem_id' => '3348', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Electrical Burn/Injury'},
    {'problem_id' => '6441', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Electrical Exposure'},
    {'problem_id' => '6446', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Elevated Blood Sugar'},
    {'problem_id' => '3483', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Elevated Digoxin Level'},
    {'problem_id' => '3409', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Elevated Dilantin Level'},
    {'problem_id' => '6278', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Elopement'},
    {'problem_id' => '6304', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'ENT Problem'},
    {'problem_id' => '4791', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Extremity Injury-Pain-Swelling'},
    {'problem_id' => '3322', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Eye Abrasion, Burn, Pain or FB'},
    {'problem_id' => '4785', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Eye Injury'},
    {'problem_id' => '4784', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Eye Injury - Globe Puncture or Lac'},
    {'problem_id' => '6305', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Eye Problem'},
    {'problem_id' => '3491', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Eye Re-evaluation'},
    {'problem_id' => '3323', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Eye Redness or Drainage'},
    {'problem_id' => '4786', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Face Injury'},
    {'problem_id' => '6440', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Facial Droop'},
    {'problem_id' => '3325', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Facial Pain or Swelling'},
    {'problem_id' => '6829', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Fall'},
    {'problem_id' => '6331', 'min_days' => '57', 'max_days' => '27393', 'female' => '-1', 'male' => '-1', 'description' => 'Fever'},
    {'problem_id' => '6807', 'min_days' => '1', 'max_days' => '56', 'female' => '-1', 'male' => '-1', 'description' => 'Fever  (age < 8 wks)'},
    {'problem_id' => '6238', 'min_days' => '27394', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Fever (age >75 yrs)'},
    {'problem_id' => '6239', 'min_days' => '27394', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Fever - Immunocompromised'},
    {'problem_id' => '6332', 'min_days' => '57', 'max_days' => '27393', 'female' => '-1', 'male' => '-1', 'description' => 'Fever - Immunocompromised'},
    {'problem_id' => '3412', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Flank Pain'},
    {'problem_id' => '6730', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Flu'},
    {'problem_id' => '3453', 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Focal Motor Weakness'},
    {'problem_id' => '5189', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Foot/Ankle/Toe Injury-Pain-Swelling'},
    {'problem_id' => '3349', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Frostbite or Nip'},
    {'problem_id' => '3398', 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => 'Fussiness or Irritability'},
    {'problem_id' => '6556', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Fussiness or Irritability'},
    {'problem_id' => '6466', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Genital Injury'},
    {'problem_id' => '6465', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Genital Itching'},
    {'problem_id' => '6308', 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => 'Genitourinary Problem'},
    {'problem_id' => '6307', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Genitourinary Problem'},
    {'problem_id' => '3369', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'GI Bleed'},
    {'problem_id' => '6824', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'GI Tube Problem'},
    {'problem_id' => '3413', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Groin Pain'},
    {'problem_id' => '6836', 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Gynecology Problem'},
    {'problem_id' => '5188', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hand/Wrist/Finger Injury-Pain-Swelling'},
    {'problem_id' => '4782', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Head Injury (minor) with LOC'},
    {'problem_id' => '4783', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Head Injury (minor) without LOC'},
    {'problem_id' => '6470', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Head Swelling(s)/Mass'},
    {'problem_id' => '3454', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Headache'},
    {'problem_id' => '6726', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Headache - Re-evaluation'},
    {'problem_id' => '5345', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Headache - Recurrent'},
    {'problem_id' => '3320', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hearing Loss'},
    {'problem_id' => '3370', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Heartburn or Indigestion'},
    {'problem_id' => '6785', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hematuria'},
    {'problem_id' => '3371', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hemorrhoids'},
    {'problem_id' => '3429', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hepatitis A Exposure'},
    {'problem_id' => '3372', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hernia'},
    {'problem_id' => '3373', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hiccups'},
    {'problem_id' => '4986', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hip/Thigh Injury-Pain-Swelling'},
    {'problem_id' => '6474', 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Homicidal Ideation'},
    {'problem_id' => '3399', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hyperglycemia or Hypoglycemia (symptomatic)'},
    {'problem_id' => '3385', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hyperkalemia'},
    {'problem_id' => '3306', 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hypertension'},
    {'problem_id' => '3307', 'min_days' => '4384', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'Hypertension: Pregnant'},
    {'problem_id' => '3350', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hyperthermia or Hypothermia'},
    {'problem_id' => '3308', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hyperventilation'},
    {'problem_id' => '3482', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hypokalemia'},
    {'problem_id' => '3309', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Hypotension'},
    {'problem_id' => '5327', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Immunization'},
    {'problem_id' => '3492', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Incision & Drainage Re-evaluation'},
    {'problem_id' => '3415', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Incontinence'},
    {'problem_id' => '3408', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Indwelling Lines'},
    {'problem_id' => '6659', 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Infectious Exposure - needle stick'},
    {'problem_id' => '5488', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Infestations'},
    {'problem_id' => '3374', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ingested Foreign Body'},
    {'problem_id' => '3511', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ingestion - Overdose'},
    {'problem_id' => '971', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ingestion - Overdose  - NSAIDs'},
    {'problem_id' => '3515', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ingestion - Overdose  - Tricyclic Antidepressant'},
    {'problem_id' => '3512', 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ingestion - Overdose - Intentional'},
    {'problem_id' => '3352', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Inhalation Injury'},
    {'problem_id' => '3353', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Inhalation Injury c Dyspnea'},
    {'problem_id' => '3477', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Insomnia'},
    {'problem_id' => '5296', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Intoxication - ETOH'},
    {'problem_id' => '6459', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Involuntary Movement'},
    {'problem_id' => '3377', 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Jaundice - Adult'},
    {'problem_id' => '3378', 'min_days' => '1', 'max_days' => '56', 'female' => '-1', 'male' => '-1', 'description' => 'Jaundice - Neonatal'},
    {'problem_id' => '3379', 'min_days' => '57', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => 'Jaundice - Pediatric'},
    {'problem_id' => '3328', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Jaw Pain'},
    {'problem_id' => '5457', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Knee Injury-Pain-Swelling'},
    {'problem_id' => '3493', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Lab Draw'},
    {'problem_id' => '3463', 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'Labor'},
    {'problem_id' => '3442', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Laceration'},
    {'problem_id' => '3443', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Laceration - Multiple'},
    {'problem_id' => '6852', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Leg Edema'},
    {'problem_id' => '5347', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Leg Injury-Pain-Swelling'},
    {'problem_id' => '5489', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Leg Ulcers'},
    {'problem_id' => '6326', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Lip Swelling'},
    {'problem_id' => '3310', 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Major Hemoptysis'},
    {'problem_id' => '6435', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Malaise'},
    {'problem_id' => '3611', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Medical Problem - Major'},
    {'problem_id' => '3613', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Medical Problem - Minor'},
    {'problem_id' => '3488', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Medical Problem Re-evaluation'},
    {'problem_id' => '4323', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Medical Screen'},
    {'problem_id' => '3289', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Medication Administration'},
    {'problem_id' => '3401', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Medication Refill'},
    {'problem_id' => '5485', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Mouth Pain'},
    {'problem_id' => '4800', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'MSE Refusal'},
    {'problem_id' => '3438', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Multiple Musculoskeletal Pains-Swellings'},
    {'problem_id' => '3494', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Musculoskeletal Problem Re-evaluation'},
    {'problem_id' => '6486', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'MVC - major'},
    {'problem_id' => '6487', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'MVC - minor'},
    {'problem_id' => '6482', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Nail Avulsion'},
    {'problem_id' => '3332', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Nasal Drainage'},
    {'problem_id' => '3333', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Nasal Foreign Body'},
    {'problem_id' => '5437', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Nausea'},
    {'problem_id' => '3356', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Near Drowning'},
    {'problem_id' => '4787', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Neck Injury-Pain-Swelling'},
    {'problem_id' => '6309', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Neurologic Problem'},
    {'problem_id' => '3402', 'min_days' => '1', 'max_days' => '56', 'female' => '-1', 'male' => '-1', 'description' => 'Newborn Evaluation'},
    {'problem_id' => '5329', 'min_days' => '1', 'max_days' => '56', 'female' => '-1', 'male' => '-1', 'description' => 'Newborn Evaluation (complicated)'},
    {'problem_id' => '3331', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Nose Bleed'},
    {'problem_id' => '5395', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Nose Injury'},
    {'problem_id' => '6310', 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'OB Problem'},
    {'problem_id' => '6394', 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'OB Problem Re-evaluation'},
    {'problem_id' => '3416', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Oliguria or Anuria'},
    {'problem_id' => '5486', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Oral Lesions'},
    {'problem_id' => '1741', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Organophosphate Poisoning'},
    {'problem_id' => '3311', 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Palpitations'},
    {'problem_id' => '3455', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Paralysis'},
    {'problem_id' => '6801', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Paresthesia'},
    {'problem_id' => '3464', 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Pelvic Pain'},
    {'problem_id' => '5487', 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'Pelvic Pain - Post Abortion or Miscarriage'},
    {'problem_id' => '3432', 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Perineal or Perirectal Abscess'},
    {'problem_id' => '6712', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'PICC Line Problem'},
    {'problem_id' => '3312', 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Pleuritic Chest Pain'},
    {'problem_id' => '3403', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Polydipsia or Polyuria'},
    {'problem_id' => '4796', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Poor Nutritional Intake'},
    {'problem_id' => '3384', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Positive Culture'},
    {'problem_id' => '6485', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Post Surgery Problem'},
    {'problem_id' => '3495', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Post Test Re-evaluation'},
    {'problem_id' => '3417', 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => 'Priapism'},
    {'problem_id' => '3471', 'min_days' => '14611', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Prolapsed Uterus'},
    {'problem_id' => '3484', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Prolonged Prothrombin Time (PT)'},
    {'problem_id' => '6311', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Psychiatric Problem'},
    {'problem_id' => '6765', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Psychiatric Screening Exam'},
    {'problem_id' => '3478', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Psychotic Symptoms'},
    {'problem_id' => '5429', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Puncture Wound'},
    {'problem_id' => '5430', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Puncture Wound (minor)'},
    {'problem_id' => '3357', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Radiation Exposure'},
    {'problem_id' => '3504', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Rash'},
    {'problem_id' => '6400', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Rectal Bleed'},
    {'problem_id' => '3376', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Rectal Foreign Body'},
    {'problem_id' => '3383', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Rectal Pain'},
    {'problem_id' => '6303', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Respiratory Problem'},
    {'problem_id' => '6409', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Rib/Trunk Injury-Pain-Swelling'},
    {'problem_id' => '3452', 'min_days' => '169', 'max_days' => '2557', 'female' => '-1', 'male' => '-1', 'description' => 'Seizure - Febrile'},
    {'problem_id' => '3458', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Seizure - Prior Hx'},
    {'problem_id' => '6718', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Seizure Re-evaluation'},
    {'problem_id' => '6667', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Self Mutilation'},
    {'problem_id' => '6662', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Sepsis (possible)'},
    {'problem_id' => '3418', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Sexual Assault'},
    {'problem_id' => '5297', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Shoulder Injury-Pain-Swelling'},
    {'problem_id' => '3404', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Sickle Cell Pain'},
    {'problem_id' => '5469', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Skin Lesion Bleed'},
    {'problem_id' => '6294', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Skin Problem'},
    {'problem_id' => '6722', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Skin Problem - Simple'},
    {'problem_id' => '6653', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Speech Difficulty'},
    {'problem_id' => '3433', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'STD Exposure'},
    {'problem_id' => '6846', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Stoma Evaluation'},
    {'problem_id' => '5358', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Stool Worms'},
    {'problem_id' => '6427', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Stridor'},
    {'problem_id' => '3480', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Suicidal Ideation'},
    {'problem_id' => '3358', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Sunburn'},
    {'problem_id' => '3496', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Surgical Problem Re-evaluation'},
    {'problem_id' => '3497', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Suture Removal'},
    {'problem_id' => '6651', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Syncope/Near Syncope'},
    {'problem_id' => '3313', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Tachycardia'},
    {'problem_id' => '5456', 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => 'Tachypnea'},
    {'problem_id' => '6483', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Taser Injury'},
    {'problem_id' => '3419', 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => 'Testicular Pain'},
    {'problem_id' => '3485', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Throat Foreign Body'},
    {'problem_id' => '6432', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Throat Pain'},
    {'problem_id' => '6433', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Throat Pain (complicated)'},
    {'problem_id' => '3362', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Tick Removal'},
    {'problem_id' => '3321', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Tinnitus'},
    {'problem_id' => '6425', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Tongue Swelling (major)'},
    {'problem_id' => '6580', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Tongue Swelling (minor)'},
    {'problem_id' => '3510', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Toxic Inhalation'},
    {'problem_id' => '6312', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Toxicology Problem'},
    {'problem_id' => '3337', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Tracheostomy (Tube) Evaluation'},
    {'problem_id' => '4781', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Trauma - Major'},
    {'problem_id' => '5180', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Trauma - Minor - Multiple'},
    {'problem_id' => '6772', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Trauma - Screening Exam'},
    {'problem_id' => '3434', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Tuberculosis Exposure'},
    {'problem_id' => '3338', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Upper Respiratory Infection'},
    {'problem_id' => '3420', 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => 'Urethral Discharge'},
    {'problem_id' => '6764', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Urinary Catheter Check or Insertion'},
    {'problem_id' => '3421', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Urinary Retention'},
    {'problem_id' => '3466', 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Vaginal Bleed - Adult'},
    {'problem_id' => '3467', 'min_days' => '1', 'max_days' => '2557', 'female' => '-1', 'male' => '0', 'description' => 'Vaginal Bleed - Pediatric'},
    {'problem_id' => '3468', 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'Vaginal Bleed - Post Abortion or Miscarriage'},
    {'problem_id' => '3472', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Vaginal Bleed - Post Menopausal'},
    {'problem_id' => '3473', 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => 'Vaginal Bleed - Pregnant'},
    {'problem_id' => '6320', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Vaginal Discharge - Itching'},
    {'problem_id' => '3469', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Vaginal Foreign Body'},
    {'problem_id' => '5360', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => 'Vaginal Pain'},
    {'problem_id' => '3459', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Ventriculoperitoneal Shunt Malfunction'},
    {'problem_id' => '3324', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Vision Change'},
    {'problem_id' => '5436', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Vomiting'},
    {'problem_id' => '6411', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Vomiting (minor)'},
    {'problem_id' => '3405', 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Weakness'},
    {'problem_id' => '3406', 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Weight Loss or Anorexia'},
    {'problem_id' => '6472', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Wheezing (minor)'},
    {'problem_id' => '6819', 'min_days' => '4384', 'max_days' => '6209', 'female' => '-1', 'male' => '-1', 'description' => 'Wheezing - Adolescent'},
    {'problem_id' => '6818', 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Wheezing - Adult'},
    {'problem_id' => '3315', 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => 'Wheezing - Pediatric'},
    {'problem_id' => '3505', 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Withdrawal - Alcohol'},
    {'problem_id' => '3506', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Withdrawal - Drug'},
    {'problem_id' => '3508', 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Withdrawal - Opiate'},
    {'problem_id' => '6849', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Wound Drain Evaluation'},
    {'problem_id' => '5290', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Wound Infection (complicated)'},
    {'problem_id' => '3423', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Wound Infection (uncomplicated)'},
    {'problem_id' => '3498', 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => 'Wound Re-evaluation with or without Suture Removal'},
  ],


  PRESENTING_PROBLEMS_51 => [
    {'problem_id' => 4789, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abdomen Injury"},
    {'problem_id' => 3363, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abdominal Distention"},
    {'problem_id' => 3364, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abdominal Pain"},
    {'problem_id' => 3487, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abdominal Pain Re-evaluation"},
    {'problem_id' => 6315, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Abdominal Problem"},
    {'problem_id' => 6306, 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => "Abdominal Problem"},
    {'problem_id' => 6324, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abnormal Diagnostic Test"},
    {'problem_id' => 6578, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abnormal EKG"},
    {'problem_id' => 5427, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abrasion (complicated)"},
    {'problem_id' => 5385, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abrasion (minor)"},
    {'problem_id' => 5354, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abscess (complicated)"},
    {'problem_id' => 5355, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Abscess (simple)"},
    {'problem_id' => 3499, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Acne"},
    {'problem_id' => 3474, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Agitation or Violent Behavior"},
    {'problem_id' => 5341, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Allergic Reaction - Major"},
    {'problem_id' => 5338, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Allergic Reaction - Minor"},
    {'problem_id' => 3439, 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Altered Gait"},
    {'problem_id' => 3391, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Altered Mental Status"},
    {'problem_id' => 6559, 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => "Altered Mental Status"},
    {'problem_id' => 3460, 'min_days' => '4384', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "Amenorrhea"},
    {'problem_id' => 3392, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Anemia"},
    {'problem_id' => 3424, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Anthrax Exposure"},
    {'problem_id' => 3475, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Anxiety"},
    {'problem_id' => 3290, 'min_days' => '1', 'max_days' => '2557', 'female' => '-1', 'male' => '-1', 'description' => "Apnea - Pediatric"},
    {'problem_id' => 5195, 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Apnea Episode - Adult"},
    {'problem_id' => 5348, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Arm Injury-Pain-Swelling"},
    {'problem_id' => 6277, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Aspiration"},
    {'problem_id' => 3425, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Axilla Abscess"},
    {'problem_id' => 4790, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Back Injury-Pain-Swelling"},
    {'problem_id' => 3426, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Biologic Exposure"},
    {'problem_id' => 3359, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Bite - Bat, Marine or Venomous Snake"},
    {'problem_id' => 3360, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Bite - Cat, Dog, Snake or Other Animal"},
    {'problem_id' => 3361, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Bite - Human"},
    {'problem_id' => 4795, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Bite - Insect -  Uncomplicated"},
    {'problem_id' => 6404, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Bite - Insect -  Venomous"},
    {'problem_id' => 4794, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Bite/Sting - Ant, Bee or Spider"},
    {'problem_id' => 4826, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Blood Pressure Check"},
    {'problem_id' => 5333, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Body Aches (general)"},
    {'problem_id' => 3291, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Bradycardia"},
    {'problem_id' => 3461, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Breast Problem"},
    {'problem_id' => 6322, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Bruise(s) - Non Traumatic"},
    {'problem_id' => 3354, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Burn - Extensive"},
    {'problem_id' => 3355, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Burn - Localized"},
    {'problem_id' => 3489, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Burn Re-evaluation"},
    {'problem_id' => 5393, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Carbon Monoxide (CO) Exposure"},
    {'problem_id' => 3292, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cardiac and/or Respiratory  Arrest"},
    {'problem_id' => 3296, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cardiac Device Problem - AICD or Pacemaker"},
    {'problem_id' => 6467, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cardiac Problem"},
    {'problem_id' => 5191, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cast Re-evaluation"},
    {'problem_id' => 3490, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cast/Splint/Ortho Device Problem"},
    {'problem_id' => 3427, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cellulitis"},
    {'problem_id' => 3346, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Chemical Burn"},
    {'problem_id' => 5394, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Chemical Exposure"},
    {'problem_id' => 3297, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Chest Pain - Adult"},
    {'problem_id' => 3298, 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => "Chest Pain - Pediatric"},
    {'problem_id' => 3428, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Chicken Pox Exposure"},
    {'problem_id' => 6291, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Chills"},
    {'problem_id' => 5391, 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => "Choking - Pediatric"},
    {'problem_id' => 6678, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Clavicle Injury-Pain-Swelling"},
    {'problem_id' => 6665, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Coccyx Injury"},
    {'problem_id' => 3365, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Constipation"},
    {'problem_id' => 3299, 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cool Extremity"},
    {'problem_id' => 3300, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cough"},
    {'problem_id' => 6421, 'min_days' => '57', 'max_days' => '2557', 'female' => '-1', 'male' => '-1', 'description' => "Croup"},
    {'problem_id' => 5443, 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => "Cyanosis"},
    {'problem_id' => 3500, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Cyst"},
    {'problem_id' => 4827, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Death Services"},
    {'problem_id' => 3347, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Decompression Illness"},
    {'problem_id' => 6445, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Decreased Blood Sugar"},
    {'problem_id' => 6449, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Decreased Oxygen Level"},
    {'problem_id' => 3501, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Decubitus Ulcers"},
    {'problem_id' => 3394, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dehydration"},
    {'problem_id' => 3393, 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => "Dehydration - Infant"},
    {'problem_id' => 3462, 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "Delivery"},
    {'problem_id' => 5289, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dental Pain"},
    {'problem_id' => 5288, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dental Trauma"},
    {'problem_id' => 3476, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Depression"},
    {'problem_id' => 6455, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dialysis"},
    {'problem_id' => 6300, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dialysis Shunt Problem"},
    {'problem_id' => 3366, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Diarrhea - Adult"},
    {'problem_id' => 3367, 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => "Diarrhea - Pediatric"},
    {'problem_id' => 3334, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Difficulty Swallowing"},
    {'problem_id' => 3450, 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Diplopia"},
    {'problem_id' => 3610, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Direct Admit"},
    {'problem_id' => 6408, 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dizziness"},
    {'problem_id' => 5392, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Drug Screen"},
    {'problem_id' => 3302, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dyspnea - Adult"},
    {'problem_id' => 3303, 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => "Dyspnea - Pediatric"},
    {'problem_id' => 288, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dystonic Reaction"},
    {'problem_id' => 6297, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Dysuria / Frequency"},
    {'problem_id' => 6414, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ear Drainage"},
    {'problem_id' => 3317, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ear Foreign Body"},
    {'problem_id' => 3319, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ear Pain"},
    {'problem_id' => 6670, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ear Problem"},
    {'problem_id' => 6561, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ear Re-evaluation"},
    {'problem_id' => 3305, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Edema - Adult"},
    {'problem_id' => 3532, 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => "Edema - Pediatric"},
    {'problem_id' => 6403, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Elbow Injury-Pain-Swelling"},
    {'problem_id' => 6436, 'min_days' => '169', 'max_days' => '2557', 'female' => '-1', 'male' => '-1', 'description' => "Elbow Nursemaid\'s Injury"},
    {'problem_id' => 3348, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Electrical Burn/Injury"},
    {'problem_id' => 6441, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Electrical Exposure"},
    {'problem_id' => 6446, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Elevated Blood Sugar"},
    {'problem_id' => 3483, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Elevated Digoxin Level"},
    {'problem_id' => 3409, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Elevated Dilantin Level"},
    {'problem_id' => 6278, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Elopement"},
    {'problem_id' => 6304, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "ENT Problem"},
    {'problem_id' => 4791, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Extremity Injury-Pain-Swelling"},
    {'problem_id' => 3322, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Eye Abrasion, Burn, Pain or FB"},
    {'problem_id' => 4785, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Eye Injury"},
    {'problem_id' => 4784, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Eye Injury - Globe Puncture or Lac"},
    {'problem_id' => 6305, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Eye Problem"},
    {'problem_id' => 3491, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Eye Re-evaluation"},
    {'problem_id' => 3323, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Eye Redness or Drainage"},
    {'problem_id' => 4786, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Face Injury"},
    {'problem_id' => 6440, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Facial Droop"},
    {'problem_id' => 3325, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Facial Pain or Swelling"},
    {'problem_id' => 6331, 'min_days' => '57', 'max_days' => '27393', 'female' => '-1', 'male' => '-1', 'description' => "Fever"},
    {'problem_id' => 6238, 'min_days' => '27394', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Fever (age >75)"},
    {'problem_id' => 6239, 'min_days' => '27394', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Fever - Immunocompromised"},
    {'problem_id' => 6332, 'min_days' => '57', 'max_days' => '27393', 'female' => '-1', 'male' => '-1', 'description' => "Fever - Immunocompromised"},
    {'problem_id' => 5295, 'min_days' => '1', 'max_days' => '56', 'female' => '-1', 'male' => '-1', 'description' => "Fever - Neonatal"},
    {'problem_id' => 3412, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Flank Pain"},
    {'problem_id' => 6730, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Flu"},
    {'problem_id' => 3453, 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Focal Motor Weakness"},
    {'problem_id' => 5189, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Foot/Ankle/Toe Injury-Pain-Swelling"},
    {'problem_id' => 3349, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Frostbite or Nip"},
    {'problem_id' => 3398, 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => "Fussiness or Irritability"},
    {'problem_id' => 6556, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Fussiness or Irritability"},
    {'problem_id' => 6466, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Genital Injury"},
    {'problem_id' => 6465, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Genital Itching"},
    {'problem_id' => 6308, 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => "Genitourinary Problem"},
    {'problem_id' => 6307, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Genitourinary Problem"},
    {'problem_id' => 3369, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "GI Bleed"},
    {'problem_id' => 3368, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "GI Tube Problem"},
    {'problem_id' => 3413, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Groin Pain"},
    {'problem_id' => 5188, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hand/Wrist/Finger Injury-Pain-Swelling"},
    {'problem_id' => 4782, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Head Injury (minor) with LOC"},
    {'problem_id' => 4783, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Head Injury (minor) without LOC"},
    {'problem_id' => 6470, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Head Swelling(s)/Mass"},
    {'problem_id' => 3454, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Headache"},
    {'problem_id' => 6726, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Headache - Re-evaluation"},
    {'problem_id' => 5345, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Headache - Recurrent"},
    {'problem_id' => 3320, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hearing Loss"},
    {'problem_id' => 3370, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Heartburn or Indigestion"},
    {'problem_id' => 3414, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hematuria"},
    {'problem_id' => 3371, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hemorrhoids"},
    {'problem_id' => 3429, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hepatitis A Exposure"},
    {'problem_id' => 3372, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hernia"},
    {'problem_id' => 3373, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hiccups"},
    {'problem_id' => 4986, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hip/Thigh Injury-Pain-Swelling"},
    {'problem_id' => 6474, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Homicidal Ideation"},
    {'problem_id' => 3399, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hyperglycemia or Hypoglycemia (symptomatic)"},
    {'problem_id' => 3385, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hyperkalemia"},
    {'problem_id' => 3306, 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hypertension"},
    {'problem_id' => 3307, 'min_days' => '4384', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "Hypertension: Pregnant"},
    {'problem_id' => 3350, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hyperthermia or Hypothermia"},
    {'problem_id' => 3308, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hyperventilation"},
    {'problem_id' => 3482, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hypokalemia"},
    {'problem_id' => 3309, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Hypotension"},
    {'problem_id' => 5327, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Immunization"},
    {'problem_id' => 3492, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Incision & Drainage Re-evaluation"},
    {'problem_id' => 3415, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Incontinence"},
    {'problem_id' => 3408, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Indwelling Lines"},
    {'problem_id' => 6659, 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Infectious Exposure - needle stick"},
    {'problem_id' => 5488, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Infestations"},
    {'problem_id' => 3374, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ingested Foreign Body"},
    {'problem_id' => 3511, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ingestion - Overdose"},
    {'problem_id' => 971, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ingestion - Overdose  - NSAIDs"},
    {'problem_id' => 3515, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ingestion - Overdose  - Tricyclic Antidepressant"},
    {'problem_id' => 3512, 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ingestion - Overdose - Intentional"},
    {'problem_id' => 3352, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Inhalation Injury"},
    {'problem_id' => 3353, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Inhalation Injury c Dyspnea"},
    {'problem_id' => 3477, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Insomnia"},
    {'problem_id' => 5296, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Intoxication - ETOH"},
    {'problem_id' => 6459, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Involuntary Movement"},
    {'problem_id' => 3377, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Jaundice - Adult"},
    {'problem_id' => 3378, 'min_days' => '1', 'max_days' => '56', 'female' => '-1', 'male' => '-1', 'description' => "Jaundice - Neonatal"},
    {'problem_id' => 3379, 'min_days' => '57', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => "Jaundice - Pediatric"},
    {'problem_id' => 3328, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Jaw Pain"},
    {'problem_id' => 5457, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Knee Injury-Pain-Swelling"},
    {'problem_id' => 3493, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Lab Draw"},
    {'problem_id' => 3463, 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "Labor"},
    {'problem_id' => 3442, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Laceration"},
    {'problem_id' => 3443, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Laceration - Multiple"},
    {'problem_id' => 3533, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Leg Edema"},
    {'problem_id' => 5347, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Leg Injury-Pain-Swelling"},
    {'problem_id' => 5489, 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Leg Ulcers"},
    {'problem_id' => 6326, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Lip Swelling"},
    {'problem_id' => 3310, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Major Hemoptysis"},
    {'problem_id' => 6435, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Malaise"},
    {'problem_id' => 3611, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Medical Problem - Major"},
    {'problem_id' => 3613, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Medical Problem - Minor"},
    {'problem_id' => 3488, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Medical Problem Re-evaluation"},
    {'problem_id' => 4323, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Medical Screen"},
    {'problem_id' => 3289, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Medication Administration"},
    {'problem_id' => 3401, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Medication Refill"},
    {'problem_id' => 5485, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Mouth Pain"},
    {'problem_id' => 4800, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "MSE Refusal"},
    {'problem_id' => 3438, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Multiple Musculoskeletal Pains-Swellings"},
    {'problem_id' => 3494, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Musculoskeletal Problem Re-evaluation"},
    {'problem_id' => 6486, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "MVC - major"},
    {'problem_id' => 6487, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "MVC - minor"},
    {'problem_id' => 6482, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Nail Avulsion"},
    {'problem_id' => 3332, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Nasal Drainage"},
    {'problem_id' => 3333, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Nasal Foreign Body"},
    {'problem_id' => 5437, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Nausea"},
    {'problem_id' => 3356, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Near Drowning"},
    {'problem_id' => 4787, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Neck Injury-Pain-Swelling"},
    {'problem_id' => 6309, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Neurologic Problem"},
    {'problem_id' => 3402, 'min_days' => '1', 'max_days' => '56', 'female' => '-1', 'male' => '-1', 'description' => "Newborn Evaluation"},
    {'problem_id' => 5329, 'min_days' => '1', 'max_days' => '56', 'female' => '-1', 'male' => '-1', 'description' => "Newborn Evaluation (complicated)"},
    {'problem_id' => 3331, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Nose Bleed"},
    {'problem_id' => 5395, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Nose Injury"},
    {'problem_id' => 6310, 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "OB Problem"},
    {'problem_id' => 6394, 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "OB Problem Re-evaluation"},
    {'problem_id' => 3416, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Oliguria or Anuria"},
    {'problem_id' => 5486, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Oral Lesions"},
    {'problem_id' => 1741, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Organophosphate Poisoning"},
    {'problem_id' => 3311, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Palpitations"},
    {'problem_id' => 3455, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Paralysis"},
    {'problem_id' => 3456, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Paresthesia"},
    {'problem_id' => 3464, 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Pelvic Pain"},
    {'problem_id' => 5487, 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "Pelvic Pain - Post Abortion or Miscarriage"},
    {'problem_id' => 3432, 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Perineal or Perirectal Abscess"},
    {'problem_id' => 6712, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "PICC Line Problem"},
    {'problem_id' => 3312, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Pleuritic Chest Pain"},
    {'problem_id' => 3403, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Polydipsia or Polyuria"},
    {'problem_id' => 4796, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Poor Nutritional Intake"},
    {'problem_id' => 3384, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Positive Culture"},
    {'problem_id' => 6485, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Post Surgery Problem"},
    {'problem_id' => 3495, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Post Test Re-evaluation"},
    {'problem_id' => 3417, 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => "Priapism"},
    {'problem_id' => 3471, 'min_days' => '14611', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Prolapsed Uterus"},
    {'problem_id' => 3484, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Prolonged Prothrombin Time (PT)"},
    {'problem_id' => 6311, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Psychiatric Problem"},
    {'problem_id' => 6765, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Psychiatric Screening Exam"},
    {'problem_id' => 3478, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Psychotic Symptoms"},
    {'problem_id' => 5429, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Puncture Wound"},
    {'problem_id' => 5430, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Puncture Wound (minor)"},
    {'problem_id' => 3357, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Radiation Exposure"},
    {'problem_id' => 3504, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Rash"},
    {'problem_id' => 6400, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Rectal Bleed"},
    {'problem_id' => 3376, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Rectal Foreign Body"},
    {'problem_id' => 3383, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Rectal Pain"},
    {'problem_id' => 6303, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Respiratory Problem"},
    {'problem_id' => 6409, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Rib/Trunk Injury-Pain-Swelling"},
    {'problem_id' => 3452, 'min_days' => '169', 'max_days' => '2557', 'female' => '-1', 'male' => '-1', 'description' => "Seizure - Febrile"},
    {'problem_id' => 3458, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Seizure - Prior Hx"},
    {'problem_id' => 6718, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Seizure Re-evaluation"},
    {'problem_id' => 6667, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Self Mutilation"},
    {'problem_id' => 6662, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Sepsis (possible)"},
    {'problem_id' => 3418, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Sexual Assault"},
    {'problem_id' => 5297, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Shoulder Injury-Pain-Swelling"},
    {'problem_id' => 3404, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Sickle Cell Pain"},
    {'problem_id' => 5469, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Skin Lesion Bleed"},
    {'problem_id' => 6294, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Skin Problem"},
    {'problem_id' => 6722, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Skin Problem - Simple"},
    {'problem_id' => 6653, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Speech Difficulty"},
    {'problem_id' => 3433, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "STD Exposure"},
    {'problem_id' => 5358, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Stool Worms"},
    {'problem_id' => 6427, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Stridor"},
    {'problem_id' => 3480, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Suicidal Ideation"},
    {'problem_id' => 3358, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Sunburn"},
    {'problem_id' => 3496, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Surgical Problem Re-evaluation"},
    {'problem_id' => 3497, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Suture Removal"},
    {'problem_id' => 6651, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Syncope/Near Syncope"},
    {'problem_id' => 3313, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Tachycardia"},
    {'problem_id' => 5456, 'min_days' => '1', 'max_days' => '730', 'female' => '-1', 'male' => '-1', 'description' => "Tachypnea"},
    {'problem_id' => 6483, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Taser Injury"},
    {'problem_id' => 3419, 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => "Testicular Pain"},
    {'problem_id' => 3485, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Throat Foreign Body"},
    {'problem_id' => 6432, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Throat Pain"},
    {'problem_id' => 6433, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Throat Pain (complicated)"},
    {'problem_id' => 3362, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Tick Removal"},
    {'problem_id' => 3321, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Tinnitus"},
    {'problem_id' => 6425, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Tongue Swelling (major)"},
    {'problem_id' => 6580, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Tongue Swelling (minor)"},
    {'problem_id' => 3510, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Toxic Inhalation"},
    {'problem_id' => 6312, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Toxicology Problem"},
    {'problem_id' => 3337, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Tracheostomy (Tube) Evaluation"},
    {'problem_id' => 4781, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Trauma - Major"},
    {'problem_id' => 5180, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Trauma - Minor - Multiple"},
    {'problem_id' => 6772, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Trauma - Screening Exam"},
    {'problem_id' => 3434, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Tuberculosis Exposure"},
    {'problem_id' => 3338, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Upper Respiratory Infection"},
    {'problem_id' => 3420, 'min_days' => '1', 'max_days' => '46355', 'female' => '0', 'male' => '-1', 'description' => "Urethral Discharge"},
    {'problem_id' => 6764, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Urinary Catheter Check or Insertion"},
    {'problem_id' => 3421, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Urinary Retention"},
    {'problem_id' => 3466, 'min_days' => '2558', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Vaginal Bleed - Adult"},
    {'problem_id' => 3467, 'min_days' => '1', 'max_days' => '2557', 'female' => '-1', 'male' => '0', 'description' => "Vaginal Bleed - Pediatric"},
    {'problem_id' => 3468, 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "Vaginal Bleed - Post Abortion or Miscarriage"},
    {'problem_id' => 3472, 'min_days' => '6210', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Vaginal Bleed - Post Menopausal"},
    {'problem_id' => 3473, 'min_days' => '2558', 'max_days' => '20088', 'female' => '-1', 'male' => '0', 'description' => "Vaginal Bleed - Pregnant"},
    {'problem_id' => 6320, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Vaginal Discharge - Itching"},
    {'problem_id' => 3469, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Vaginal Foreign Body"},
    {'problem_id' => 5360, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '0', 'description' => "Vaginal Pain"},
    {'problem_id' => 3459, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Ventriculoperitoneal Shunt Malfunction"},
    {'problem_id' => 3324, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Vision Change"},
    {'problem_id' => 5436, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Vomiting"},
    {'problem_id' => 6411, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Vomiting (minor)"},
    {'problem_id' => 3405, 'min_days' => '731', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Weakness"},
    {'problem_id' => 3406, 'min_days' => '169', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Weight Loss or Anorexia"},
    {'problem_id' => 6472, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Wheezing (minor)"},
    {'problem_id' => 3314, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Wheezing - Adult"},
    {'problem_id' => 3315, 'min_days' => '1', 'max_days' => '4383', 'female' => '-1', 'male' => '-1', 'description' => "Wheezing - Pediatric"},
    {'problem_id' => 3505, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Withdrawal - Alcohol"},
    {'problem_id' => 3506, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Withdrawal - Drug"},
    {'problem_id' => 3508, 'min_days' => '4384', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Withdrawal - Opiate"},
    {'problem_id' => 5290, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Wound Infection (complicated)"},
    {'problem_id' => 3423, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Wound Infection (uncomplicated)"},
    {'problem_id' => 3498, 'min_days' => '1', 'max_days' => '46355', 'female' => '-1', 'male' => '-1', 'description' => "Wound Re-evaluation with or without Suture Removal"},
  ],
};

use constant {
  ALL_PROBLEMS => [
    @{PRESENTING_PROBLEMS_52()},
    @{PRESENTING_PROBLEMS_51()},
  ],
};


