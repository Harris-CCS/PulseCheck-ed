# Automated tests for IBEX::AJAX/lib26.ibx
#
# R. Rarey, 05/05/09
use strict;

use Test::More 'no_plan';
require_ok('lib26.ibx');
use_ok('IBEX::DB');
use_ok('IBEX::AlgMed');
use_ok('TestMethods');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my @inserts;
my $SITE     = 255;
my $IDB      = IBEX::DB->create();

my $out = redirect_stdout();
IBEX::AJAX::ibex_super_search();
my $ss_results = ${$out};

my $out2 = redirect_stdout();
ibex_super_search();
my $ss_results_exported = ${$out2};
is( $ss_results, $ss_results_exported, 'Super search code can be retrieved' );

like( $ss_results, qr/^<script type="text\/javascript">/i, 'Code starts off properly' );
like( $ss_results, qr/var /,                               'Code has some variables' );
like( $ss_results, qr/function /,                          'Code has some functions' );
like( $ss_results, qr/document\.form/,                     'Code is accessing forms' );
like( $ss_results, qr/document\.getElements?By/,           'Code is accessing elements' );
like( $ss_results, qr/<\/script>$/i,                       'Code ends properly' );

my %params = ( 'query_url' => 'localhost/ajax.ibx?q=', );
foreach my $param (qw(search_box search_box_width search_box_value hidden_field ajax_iframe search_indicator_span 
                     search_indicator_content hidden_field_value debug_mode function maxlength)) {
  $params{$param} = $param;
  my $result = IBEX::AJAX::load_auto_search_template(%params);
  check_load_results( $result, \%params );
}

my $result = IBEX::AJAX::load_auto_search_template(%params);
my %populate_hash = ();

$params{'hashref'} = undef;
isa_ok( IBEX::AJAX::load_auto_search_template(%params), ref {}, 'Returned a hash ref when proper hash ref not provided' );

$params{'hashref'} = [];
isa_ok( IBEX::AJAX::load_auto_search_template(%params), ref {}, 'Returned a hash ref when proper hash ref not provided' );

$params{'hashref'} = \%populate_hash;
IBEX::AJAX::load_auto_search_template(%params);
is_deeply( \%populate_hash, $result, 'load_auto_search_template properly populated a provided hash' );

my @escape_tests = ( 'KJADH', '!@#$%^&*', '~JY~(*&$M *O&$', '""DLKSJSD', '{})(*)', '\<>|,./|', '*KJBN*687651', );

foreach my $t (@escape_tests) {
  my $result = $t;
  $result =~ tr/|^"//d;

  is( IBEX::AJAX::escape_super_search($t), $result, 'escape_super_search returned expected result' );
}

# Test build_json_list
my @cat_list = ( 1, 2, 3, 4, 5, 6, 7, 8, 9, 0 );

my $route =   {
  'type'   => 'AC',
  'site'   => $SITE,
  'id'     => 'CS_RTE',
  'status' => 'A',
  'name'   => 'CS The Route Name',
  'misc'   => 'CS Route Desc',
  'misc2'  => '001',
};
my $unit = {
  'type'   => 'BE',
  'site'   => $SITE,
  'id'     => 'CS_UNID',
  'status' => 'A',
  'name'   => 'CS The Unit Name',
  'misc'   => 'CS Unit Desc',
  'misc2'  => '003',
};
my $schedule = {
  'type'   => 'BS',
  'site'   => $SITE,
  'id'     => 'CS_SCHD',
  'status' => 'A',
  'name'   => 'CS The Schedule Name',
  'misc'   => 'CS Schedule Desc',
  'misc2'  => '003',
};
@inserts = ($route, $unit, $schedule);
foreach(@inserts) {
  table_insert('idx', $_);
}
set_field('org', "site=$SITE", {'medroutecs' => $SITE, 'medunitcs' => $SITE, 'medschdcs' => $SITE});

my $route_list = IBEX::AJAX::build_json_list([IBEX::AlgMed::get_medication_route_options($SITE, $IDB)]);
my $exp_list = build_list($route);
ok(index($route_list, $exp_list) > -1, $route_list . " contains expected '$exp_list'");

my $unit_list = IBEX::AJAX::build_json_list([IBEX::AlgMed::get_medication_unit_options($SITE, $IDB)]);
my $exp_list = build_list($unit);
ok(index($unit_list, $exp_list) > -1, $unit_list . " contains expected '$exp_list'");

my $medschd_list = IBEX::AJAX::build_json_list([IBEX::AlgMed::get_medication_schedule_options($SITE, $IDB)]);
my $exp_list = build_list($schedule);
ok(index($medschd_list, $exp_list) > -1, $medschd_list . " contains expected '$exp_list'");

my $cat_list = IBEX::AJAX::build_json_list(\@cat_list);
is( $cat_list, '[1,2,3,4,5,6,7,8,9,0]', $cat_list . ' matches expected' );

sub build_list {
  my $data = shift;
  
  return '{' . join(',', map { '"' . $_ . '":"' . $data->{$_} . '"' } ('name','id')) . '}';
}

sub cleanup {
  return unless $IDB;
  foreach(@inserts) {
    $IDB->execute('DELETE FROM idx WHERE type=? AND name=? AND site=?', @{$_}{'type','name','site'});
  }
}

sub check_load_results {
  my( $result, $params ) = @_;

  foreach ( keys( %{$result} ) ) {
    like( $_, qr/^lib26_/, 'Key has correct name prefix' );
    my $param_key = $_;
    $param_key =~ s/^lib26_//;
    if ( defined $params->{$param_key} ) {
      is( $result->{$_}, $params->{$param_key}, 'Provided parameter ' . $param_key . ' was set correctly' );
    }
  }

  unless ( $params->{'search_box_width'} ) {
    is( $result->{'lib26_search_box_width'}, '200px', 'Default width set' );
  }
  unless ( $params->{'search_box'} ) {
    is( $result->{'lib26_search_box'}, 'auto_search_results', 'Default search box name set' );
  }
  unless ( $params->{'ajax_iframe'} ) {
    is( $result->{'lib26_ajax_iframe'}, 'auto_search_ajax', 'Default iframe name set' );
  }
}
