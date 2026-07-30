# Simple automated tests to check the html output of ibex1u.ibx

use strict;
use lib '..';
use Test::More 'no_plan';
use TestMethods;
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('Data::Dumper');
use_ok('Test::WWW::Mechanize');

$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $site = 255;
my $username = 'RR';
my $password = '1';

use constant MULTUM => TestMethods::MULTUM_DRUG_DB_TYPE();

my $db = IBEX::DB->allocate();
$db->execute('UPDATE org SET frmcs=? where site=?', $site, $site);

my $db_vendor = drug_db_info();

# Base URL of screen
my $base_url = 'ibex1u.ibx?';

my $mech =  Test::WWW::Mechanize->new(autocheck => 1, stack_depth => 5);
# Cannot test if we can't log in to the site...
exit unless(site_login($mech, $site, $username, $password));

my $name = $db_vendor eq MULTUM ? 'Carbapenems' : 'Beta Lactam Antibiotic';
my $code = 1;
my $url = $base_url . "l=$code&name=$name";
fetch_page($mech, $url);
my $info = $mech->content;
like ( $info, qr[\Q<title>Picis $name</title>\E], '(class) title - OK' );
like ( $info, qr[\Q<SPAN CLASS="title_info2">Class</SPAN>\E], '(class) hierachy highlight - OK' );
like ( $info, qr[\Qclassification of drugs <!-- class, category, combination drug, drug -->\E], '(class) description - OK' );

$name = 'Penicillins';
$code = $db_vendor eq MULTUM ? 3 : 476;
$url = $base_url . "c=$code&name=$name";
fetch_page($mech, $url);
my $info = $mech->content;
like ( $info, qr[\Q<title>Picis $name</title>\E], '(category) title - OK' );
like ( $info, qr[\Q<SPAN CLASS="title_info2">Category</SPAN>\E], '(category) hierachy highlight - OK' );
like ( $info, qr[\Qcategory of drugs <!-- class, category, combination drug, drug -->\E], '(category) description - OK' );

$name = $db_vendor eq MULTUM ? 'Comtrex Allergy Sinus' : 'Comtrex Tab';
$code = $db_vendor eq MULTUM ? 'd03320' : 'L000386';
$url = $base_url . "d=$code&name=$name";
fetch_page($mech, $url);
my $info = $mech->content;
like ( $info, qr[\Q<title>Picis $name</title>\E], '(combination drug) title - OK' );
like ( $info, qr[\Q<SPAN CLASS="title_info2">Combination Drug</SPAN>\E], '(combination drug) hierachy highlight - OK' );
like ( $info, qr[\Qcombination drug <!-- class, category, combination drug, drug -->\E], '(combination drug) description - OK' );

$name = $db_vendor eq MULTUM ? 'Tylenol' : "Tylenol Children's";
$code = $db_vendor eq MULTUM ? 'd00049' : 'L001866';
$url = $base_url . "d=$code&name=$name";
fetch_page($mech, $url);
my $info = $mech->content;
like ( $info, qr[\Q<title>Picis $name</title>\E], '(drug) title - OK' );
like ( $info, qr[\Q<SPAN CLASS="title_info2">Drug</SPAN>\E], '(drug) hierachy highlight - OK' );
like ( $info, qr[\s{3}\Qdrug <!-- class, category, combination drug, drug -->\E], '(drug) description - OK' );

$url = $base_url . "d2=$code&name=$name";
fetch_page($mech, $url);
my $info = $mech->content;
like ( $info, qr[\Q<title>Picis $name</title>\E], '(d2) title - OK' );
like ( $info, qr[\Q<SPAN CLASS="title_info2">Drug</SPAN>\E], '(d2) hierachy highlight - OK' );
like ( $info, qr[\s{3}\Qdrug <!-- class, category, combination drug, drug -->\E], '(d2) description - OK' );
