use strict;
use Test::More 'no_plan';

use IBEX::DB;
use TestMethods;

require_ok('lib12.ibx');

my $idb = IBEX::DB::opendb_DBI;

isa_ok($idb, 'DBI::db', 'DBI database object created: ' . ref($idb));
$idb = IBEX::DB->allocate($idb);
ok(ref($idb) eq 'IBEX::DB' && !$idb->is_DBI(), '$idb uses DBI');


my $site = 255;
my $mnemonic = 'lib12^queries&test_mnemonic/with-special|chars';
my $description = 'lib12 queries test description';
my $displaytype = 'text';
my $req = 'Y';
my $status = 'A';
my $display_on_chart = 'Y';

my $testhash = {
                 site             => $site,
                 mnemonic         => $mnemonic,
                 description      => $description,
                 displaytype      => $displaytype,
                 req              => $req,
                 status           => $status,
                 display_on_chart => $display_on_chart,
                 ord_or_adreq     => IBEX::OE::ADMISSION_REQUEST_QUERY_ID()
};

## Call IBEX::OE::save_query_info with out database handle
ok(IBEX::OE::save_query_info('', $testhash), 'True returned with no DBI');

test_execution();

## Call IBEX::OE::save_query_info with database handle
$req = 'N';
$display_on_chart = 'N';

$testhash = {
                 site             => $site,
                 mnemonic         => $mnemonic,
                 description      => $description,
                 displaytype      => $displaytype,
                 req              => $req,
                 status           => $status,
                 display_on_chart => $display_on_chart,
                 ord_or_adreq     => IBEX::OE::ADMISSION_REQUEST_QUERY_ID()
};

ok(IBEX::OE::save_query_info($idb, $testhash), 'True returned with DBI');

test_execution();

sub test_execution {
  my $results =
    $idb->select_row(
'SELECT mnemonic, site, description, displaytype, req, status, ord_or_adreq FROM query_info WHERE site = ? AND mnemonic = ?',
    $site, $mnemonic
    );

  ok(
      $results->{'mnemonic'} eq $mnemonic &&
        $results->{'site'} == $site &&
        $results->{'description'} eq $description &&
        $results->{'displaytype'} eq $displaytype &&
        $results->{'req'}         eq $req &&
        $results->{'status'}      eq $status,
      'Values properly inserted'
  );

  delete_values( $idb, $mnemonic, $site );

##check to make sure not setting one of the 4 requierd fields returns nothing
  check_empty_hash_value( $idb, $testhash, 'site' );
  check_empty_hash_value( $idb, $testhash, 'mnemonic' );
  check_empty_hash_value( $idb, $testhash, 'description' );
  check_empty_hash_value( $idb, $testhash, 'displaytype' );
  check_empty_hash_value( $idb, $testhash, 'req' );           ##should be required for Admission Request

  $testhash->{'ord_or_adreq'} = IBEX::OE::ORDER_QUERY_ID();
  check_empty_hash_value( $idb, $testhash, 'req', 1 )
    ;    ##req is required, but only used by Admission Request, so it should be set otherwise
  delete_values( $idb, $mnemonic, $site );

  check_empty_hash_value( $idb, $testhash, 'status', 1 )
    ;    ##status is required in the database, but should default in the routine

  my $newdesc = 'new description for lib12 queries';
  $testhash->{'description'} = $newdesc;
  IBEX::OE::save_query_info( $idb, $testhash );    ##this is doing an update because we didn't delete the last insert

  my $result =
    $idb->select_row( 'SELECT description FROM query_info WHERE site = ? AND mnemonic = ?', $site, $mnemonic );
  is( $result->{'description'}, $newdesc, 'Description properly updated' );

##let's make a nice, long instruction
  $testhash->{'instruction'} = <<END;
I met a traveller from an antique land
Who said:—Two vast and trunkless legs of stone
Stand in the desert. Near them on the sand,
Half sunk, a shatter'd visage lies, whose frown
And wrinkled lip and sneer of cold command
Tell that its sculptor well those passions read
Which yet survive, stamp'd on these lifeless things,
The hand that mock'd them and the heart that fed.
And on the pedestal these words appear:
"My name is Ozymandias, king of kings:
Look on my works, ye mighty, and despair!"
Nothing beside remains: round the decay
Of that colossal wreck, boundless and bare,
The lone and level sands stretch far away.
END

  $testhash->{'position'} =
    167;  ##picked a random number for the position, and made it one that should be big enough that it's not the default
  IBEX::OE::save_query_info( $idb, $testhash );
  $result =
    $idb->select_row( 'SELECT instruction, position FROM query_info WHERE mnemonic = ? AND site = ?', $mnemonic,
                      $site );
  is( $result->{'instruction'}, $testhash->{'instruction'}, 'Instruction updated properly' );
  ok( $result->{'position'} == $testhash->{'position'}, 'Position was properly updated' );

  $testhash->{'ord_or_adreq'} =
    'B';    ##let's give it a value that the system shouldn't create, and make sure it adjusts it
  check_empty_hash_value( $idb, $testhash, 'position', 1 )
    ; ##we checked it with setting a position for the update, but now we need to check it with no position for the update

  $result = $idb->select_row( 'SELECT ord_or_adreq, position FROM query_info WHERE mnemonic = ? AND site = ?',
                              $mnemonic, $site );
  is( $result->{'ord_or_adreq'}, IBEX::OE::ORDER_QUERY_ID(), "Invalid ord_or_adreq defaults to 'O'" );
  ok( $result->{'position'} == $testhash->{'position'}, 'Position was properly updated' );
  delete_values( $idb, $mnemonic, $site );
  ok( $idb->execute( 'DELETE FROM query_info WHERE site = ? AND mnemonic = ?', $site, $mnemonic ),
      'insert values deleted' );
}

sub check_empty_hash_value {
  my ($db_handle, $hash, $value_to_empty, $true_or_false) = @_;
  my $restore = $hash->{$value_to_empty};##save the value so we can restore it
  $hash->{$value_to_empty} = '';
  if ($true_or_false) {##should get a true returned from the insert
    ok(IBEX::OE::save_query_info($db_handle, $hash), "True returned with no $value_to_empty");
  }
  else {##should return false
    ok(!IBEX::OE::save_query_info($db_handle, $hash), "False returned with no $value_to_empty");
  }
  $hash->{$value_to_empty} = $restore;
}

sub delete_values {
  my ($idb, $del_mnemonic, $del_site) = @_;
  ok($idb->execute( 'DELETE FROM query_info WHERE mnemonic = ? AND site = ?', $del_mnemonic, $del_site ), 'Deleted insert values');
}
