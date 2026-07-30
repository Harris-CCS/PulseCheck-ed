use strict;
use Test::More 'no_plan';

use IBEX::DB;
use TestMethods;

require_ok('lib12.ibx');

my $idb = IBEX::DB::opendb_DBI;

isa_ok( $idb, 'DBI::db', 'DBI database object created: ' . ref($idb) );
$idb = IBEX::DB->allocate($idb);
ok( ref($idb) eq 'IBEX::DB' && !$idb->is_DBI(), '$idb uses DBI' );

my $site             = 255;
my $mnemonic         = 'lib12^queries&test_mnemonic/with-special|chars';
my $default_value    = 'text';
my $req              = 'Y';
my $new_code         = 'lib12Test';
my $display_on_chart = 'Y';
my $gotmeditech     = 'N';

my $testhash = {
                 site             => $site,
                 mnemonic         => $mnemonic,
                 svccode          => $new_code,
                 req              => $req,
                 defvalue         => $default_value,
                 display_on_chart => $display_on_chart,
};

## Call IBEX::OE::save_query_info with out database handle
ok( IBEX::OE::save_query_defaults( '', $testhash, $gotmeditech ), 'True returned with no database' );

test_execution($new_code, $site, $mnemonic, $display_on_chart, $default_value, $req, $idb );

## Call IBEX::OE::save_query_info with database handle
$req              = 'N';
$display_on_chart = 'N';

$testhash = {
              site             => $site,
              mnemonic         => $mnemonic,
              svccode          => $new_code,
              req              => $req,
              defvalue         => $default_value,
              display_on_chart => $display_on_chart,
};
ok( IBEX::OE::save_query_defaults( $idb, $testhash, $gotmeditech ), 'True returned with DBI' );

test_execution($new_code, $site, $mnemonic, $display_on_chart, $default_value, $req, $idb);

## Call IBEX::OE::save_query_info with database handle and no site
$testhash = {
              site             => '',
              mnemonic         => $mnemonic,
              svccode          => $new_code,
              req              => $req,
              defvalue         => $default_value,
              display_on_chart => $display_on_chart,
};
ok( !IBEX::OE::save_query_defaults( $idb, $testhash, $gotmeditech ), 'False returned with DBI and no site' );

## Call IBEX::OE::save_query_info with database handle and no svccode

$testhash = {
              site             => $site,
              mnemonic         => $mnemonic,
              svccode          => '',
              req              => $req,
              defvalue         => $default_value,
              display_on_chart => $display_on_chart,
};
ok( !IBEX::OE::save_query_defaults( $idb, $testhash, $gotmeditech ), 'False returned with DBI and no svccode' );

## Call IBEX::OE::save_query_info with database handle and no mnemonic
$testhash = {
              site             => $site,
              mnemonic         => '',
              svccode          => $new_code,
              req              => $req,
              defvalue         => $default_value,
              display_on_chart => $display_on_chart,
};
ok( !IBEX::OE::save_query_defaults( $idb, $testhash, $gotmeditech ), 'False returned with DBI and no mnemonic' );

delete_values( $idb, $mnemonic, $site, $new_code );

sub test_execution {
  my( $new_code, $site, $mnemonic, $display_on_chart, $default_value, $req, $idb ) = @_;

  my $results =
    $idb->select_row(
'SELECT mnemonic, site, svccode, display_on_chart, defvalue, req, femaledefault, maledefault FROM query_defaults WHERE svccode = ? AND site = ? AND mnemonic = ?',
    $new_code, $site, $mnemonic );

  ok(
      $results->{'mnemonic'} eq $mnemonic &&
        $results->{'site'} == $site &&
        $results->{'display_on_chart'} eq $display_on_chart &&
        $results->{'defvalue'}         eq $default_value &&
        $results->{'svccode'}          eq $new_code &&
        $results->{'femaledefault'}    eq '' &&
        $results->{'maledefault'}      eq '' &&
        $results->{'req'}              eq $req,
      'Values properly inserted'
  );
}

sub delete_values {
  my( $idb, $del_mnemonic, $del_site, $del_svccode ) = @_;

  ok(
      $idb->execute(
                     'DELETE FROM query_defaults WHERE svccode = ? AND mnemonic = ? AND site = ?',
                     $del_svccode, $del_mnemonic, $del_site
      ),
      'Deleted insert values'
  );
}
