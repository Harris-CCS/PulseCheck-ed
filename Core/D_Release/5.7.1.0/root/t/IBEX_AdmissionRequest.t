####################################################################
#                                                                  #
#                  IBEX_AdmissionRequest.t                         #
#                                                                  #
#   This program uses the Test::More module to test various        #
#   methods in the IBEX::AdmissionRequest package.                 #
#                                                                  #
#   This also performs cursory tests on the super class,           #
#   IBEX::FormCommons, by virtue of using the super class          #
#                                                                  #
#   R. Rarey  06/02/2008                                           #
#                                                                  #
####################################################################

use Test::More 'no_plan';
use TestMethods;

use strict;
use_ok('IBEX::DB');
use_ok('IBEX::Time');
use_ok('IBEX::DataItems');

require_ok('lib19.ibx');

my $SITE = 1;
my $class = 'IBEX::AdmissionRequest';

# Cannot continue if we can't get an AdmissionRequest object or the database
# handle...
unless(use_ok($class)) {
  diag("Failed trying to use $class.  That shouldn't happen!");
  exit;
}

my $DB = IBEX::DB->create();
unless(isa_ok($DB, 'IBEX::DB', "Got Database handle")) {
  diag("Could not connect to the database.  Cannot continue.");
  exit;
}
my @attributes_list = qw(pat org data_items drs);

# Test creation without any arguments
my $AdmissionRequest = IBEX::AdmissionRequest->new();
isa_ok($AdmissionRequest, $class, "Got AdmissionRequest object without DB passed");

# Make sure all attributes set based on arguments provided are hash refs when
# arguments are not provided
foreach(@attributes_list) {
  isa_ok($AdmissionRequest->{$_}, ref {}, "Attribute $_");
  ok(!keys(%{$AdmissionRequest->{$_}}), "Attribute $_ is empty");
}

# Test creation with a DB handle argument
$AdmissionRequest = IBEX::AdmissionRequest->new($DB);
isa_ok($AdmissionRequest, $class, "Got AdmissionRequest object with DB passed");
is($AdmissionRequest->{'db'}, $DB, "AdmissionRequest object DB handle set correctly");

my %DRS = %{$DB->select_row("SELECT top 1 * FROM DRS WHERE site=$SITE AND status='A'")};
ok(keys(%DRS), "Got a DRS entry to use");

my %ORG = %{$DB->select_row("SELECT * FROM org WHERE site=$SITE")};
ok(keys(%ORG), "Got an ORG entry to use");

my $di_obj = IBEX::DataItems->new({'site'=>$SITE, 'db'=>$DB, 'page'=>IBEX::DataItems::ADMISSION_REQUEST()});
ok(UNIVERSAL::isa($di_obj, 'IBEX::DataItems'), "Got data items");
my $data_items = $di_obj->get_hash();
ok(keys %{$data_items}, "Data items for Admission Request are defined within package");

my %PAT = %{$DB->select_row("SELECT top 1 * FROM PAT WHERE site=$SITE")};
ok(keys(%PAT), "Got a PAT entry to use");

my %object_attributes = (
  'data_items' => $data_items,
  'org'        => \%ORG,
  'drs'        => \%DRS,
  'pat'        => \%PAT,
);

foreach my $cur_attrib (keys(%object_attributes)) {
  my @valid_arguments   = map { ($_ eq $cur_attrib ? $object_attributes{$_} : undef) } @attributes_list;
  my @invalid_arguments = map { ($_ eq $cur_attrib ? [] : undef) } @attributes_list;

  $AdmissionRequest = IBEX::AdmissionRequest->new($DB, @invalid_arguments);
  ok((ref $AdmissionRequest->{$cur_attrib} eq ref {} && keys(%{$AdmissionRequest->{$cur_attrib}}) == 0), "Invalid $cur_attrib object converted to empty hash ref");

  $AdmissionRequest = IBEX::AdmissionRequest->new($DB, @valid_arguments);
  is($AdmissionRequest->{$cur_attrib}, $object_attributes{$cur_attrib}, "$cur_attrib object reference set correctly");
}

# Initial setup complete, start testing very basic functionality...  Mostly
# stuff handled by the super class
ok(keys(%IBEX::AdmissionRequest::display_name), "Display names for Admission Request fields are defined within package");

$AdmissionRequest = IBEX::AdmissionRequest->new();

$AdmissionRequest->set_org(\%ORG);
is($AdmissionRequest->{'org'}, \%ORG, "ORG properly set in object");

$AdmissionRequest->set_pat(\%PAT);
is($AdmissionRequest->{'pat'}, \%PAT, "PAT properly set in object");

$AdmissionRequest->set_drs(\%DRS);
is($AdmissionRequest->{'drs'}, \%DRS, "DRS properly set in object");

$AdmissionRequest->set_data_items($data_items);
is($AdmissionRequest->{'data_items'}, $data_items, "Data items properly set in object");

$AdmissionRequest->set_data_items($ORG{'data_items'});
ok(!keys(%{$AdmissionRequest->{'data_items'}}), "Data items were cleared when invalid");

$AdmissionRequest->set_data_items($data_items);

isa_ok($AdmissionRequest->{'usr_grid'}, 'IBEX::Permission', "IBEX::Permission permissions grid was created for us");
my $oldgrid = $DRS{'grid'};
delete($DRS{'grid'});

$AdmissionRequest->set_drs(\%DRS);
ok(ref($AdmissionRequest->{'usr_grid'}) ne 'IBEX::Permission', "IBEX::Permission permissions grid was removed when DRS did not have it");

# Test get_db_value.  This should be callable from an object instance or
# directly, even though one is not really different from the other.
my $test_value = ['A','B','C'];
my $expected_db_value = join('|',@{$test_value});
is(IBEX::AdmissionRequest::get_db_value($test_value), $expected_db_value, "Got correct database value from direct call");
is($AdmissionRequest->get_db_value($test_value), $expected_db_value, "Got correct database value from object instance");
is(IBEX::AdmissionRequest::get_db_value($expected_db_value), $expected_db_value, "Got correct database value from direct call");
is($AdmissionRequest->get_db_value($expected_db_value), $expected_db_value, "Got correct database value from object instance");

# Need to do something here to create a patient in the admission_request
# table and populate one of each type of query for them, using existing
# query information but setting them up programatically.
# Yes, this is internal to the package but I am using it here anyway.  Boo hoo.
my %query_info = %{$AdmissionRequest->_get_all_queries()};
unless(ok(keys(%query_info), "Found query information to use for testing")) {
  diag("Did not find query information.  Lots of tests are about to fail");
}

#my %seen_types = map { $_=> 0} qw(text other number email instruction code cbxset dateonly number time timeonly);
#my %queries;
#foreach(@query_info) {
# $seen_types{$_->{'displaytype'}}++;
#}
#foreach(keys(%seen_types)) {
# unless ($seen_types{$_} > 0) {
#   print "Need info for type $_\n";
# }
#}
#use Data::Dumper;
#print Dumper(@query_info) . "\n";

# Test _check_required method
my $method_name = 'method_name';

eval { $AdmissionRequest->_check_required($method_name) };
ok(!$@, "No die output when no attributes are required for $method_name");

eval { $AdmissionRequest->_check_required($method_name, 'blah') };
my $err = $@;
like($err, qr/blah.*\Q$method_name()/, "_check_required die output contains necessary information");

foreach(@attributes_list) {
  eval { $AdmissionRequest->_check_required($method_name, $_) };
  ok(!$@, "No die output when required attributes exist");

  $AdmissionRequest->{$_} = [];
  eval { $AdmissionRequest->_check_required($method_name, $_) };
  my $err = $@;
  like($err, qr/\Q$_\E.*\Q$method_name()/, "_check_required dies when attribute exists but is not a hash/object ref");
}

my $org = {'site' => 255, 'opts' => 'W' x 220, 'root' => $ORG{'root'}};
my $IBEX = IBEX::Time::timestamp();
substr($org->{'opts'}, 204, 1, 'I');

IBEX::AdmissionRequest::NEW_ORDER();
IBEX::AdmissionRequest::CANCEL_ORDER();
IBEX::AdmissionRequest::UPDATE_ORDER();

$AdmissionRequest->{'org'} = $org;
$AdmissionRequest->{'pat'} = {'ibex' => $IBEX};

# Start off with the required directory structure to be sure that it is created
my $dir = $ORG{'root'} . '\\link\\adm\\' . $org->{'site'};
rmdir($dir);
ok(!-d $dir, "$ORG{'root'}\\link\\adm\\$org->{'site'} directory does not exist");

# Called without valid org provided, should fail over to stored.
my $request_id = 1234;
$AdmissionRequest->interface_queue(IBEX::AdmissionRequest::NEW_ORDER(), $request_id, $IBEX, []);
ok(-e $dir . '\\' . IBEX::AdmissionRequest::NEW_ORDER() . '_' . $IBEX, "New order queue file was created");
cmp_ok( get_admission_request_id($dir . '\\' . IBEX::AdmissionRequest::NEW_ORDER() . '_' . $IBEX), '==', $request_id, 'Queue file contains request id' );
unlink($dir . '\\' . IBEX::AdmissionRequest::NEW_ORDER() . '_' . $IBEX);

# Called without org provided, shoudl fail over to stored.
$AdmissionRequest->interface_queue(IBEX::AdmissionRequest::NEW_ORDER(), $request_id, $IBEX);
ok(-e $dir . '\\' . IBEX::AdmissionRequest::NEW_ORDER() . '_' . $IBEX, "New order queue file was created");
cmp_ok( get_admission_request_id($dir . '\\' . IBEX::AdmissionRequest::NEW_ORDER() . '_' . $IBEX), '==', $request_id, 'Queue file contains request id' );
unlink($dir . '\\' . IBEX::AdmissionRequest::NEW_ORDER() . '_' . $IBEX);

# Called without pat or ibex.
my %pat = %{$AdmissionRequest->{'pat'}};
$AdmissionRequest->{'pat'} = undef;
$AdmissionRequest->interface_queue(IBEX::AdmissionRequest::CANCEL_ORDER(), $request_id, undef, []);
ok(-e $dir . '\\' . IBEX::AdmissionRequest::CANCEL_ORDER() . '_', "Cancel order queue file was created");
cmp_ok( get_admission_request_id($dir . '\\' . IBEX::AdmissionRequest::CANCEL_ORDER() . '_' ), '==', $request_id, 'Queue file contains request id' );
unlink($dir . '\\' . IBEX::AdmissionRequest::CANCEL_ORDER() . '_');
$AdmissionRequest->{'pat'} = \%pat;

# Called without ibex number provided, should fail over to stored.
$AdmissionRequest->interface_queue(IBEX::AdmissionRequest::CANCEL_ORDER(), $request_id, undef, $org);
ok(-e $dir . '\\' . IBEX::AdmissionRequest::CANCEL_ORDER() . '_' . $IBEX, "Cancel order queue file was created");
cmp_ok( get_admission_request_id($dir . '\\' . IBEX::AdmissionRequest::CANCEL_ORDER() . '_' . $IBEX), '==', $request_id, 'Queue file contains request id' );
unlink($dir . '\\' . IBEX::AdmissionRequest::CANCEL_ORDER() . '_' . $IBEX);

# Should not create queue file when site is not using an interface
substr($AdmissionRequest->{'org'}->{'opts'}, 204, 1, 'W');
$AdmissionRequest->interface_queue(IBEX::AdmissionRequest::UPDATE_ORDER(), $request_id, $IBEX, $org);
ok(!-e $dir . '\\' . IBEX::AdmissionRequest::UPDATE_ORDER() . '_' . $IBEX, "Update order queue file was not created when the site does not use an interface");

# Try with a standard call.
substr($AdmissionRequest->{'org'}->{'opts'}, 204, 1, 'I');
IBEX::AdmissionRequest::interface_queue(IBEX::AdmissionRequest::UPDATE_ORDER(), $request_id, $IBEX, $org);
ok(-e $dir . '\\' . IBEX::AdmissionRequest::UPDATE_ORDER() . '_' . $IBEX, "Update order queue file was created");
cmp_ok( get_admission_request_id($dir . '\\' . IBEX::AdmissionRequest::UPDATE_ORDER() . '_' . $IBEX), '==', $request_id, 'Queue file contains request id' );
unlink($dir . '\\' . IBEX::AdmissionRequest::UPDATE_ORDER() . '_' . $IBEX);

is($AdmissionRequest->get_display_value(), undef, 'This does not do anything yet');

# Test _find_id_from_ibex_number
my @tests;
my $sql = "SELECT id,ibex FROM admission_request WHERE site=$SITE AND status IN ('P','A')";
while (my $res = $DB->select_rows($sql)) {
  push(@tests, [$res->{'id'}, $res->{'ibex'}]);
}
my @ibex_numbers = @tests;
push(@tests,
  ['200807060504',   '200807060504'],
  ['abcdefghijklmn', 'abcdefghijklmn'],
  ['99999999999999', '99999999999999'],
);

foreach(@tests) {
  my $res = $AdmissionRequest->_find_id_from_ibex_number($_->[1]);
  is($res, $_->[0], 'Found correct id from ibex number');
}

# Test get_column_type
@tests = (
  [IBEX::AdmissionRequest::TIME(),     undef],
  [IBEX::AdmissionRequest::DATEONLY(), undef],
  [IBEX::AdmissionRequest::NUMBER(),   $IBEX::GRID::NUMERIC],
  [IBEX::AdmissionRequest::TIMEONLY(), $IBEX::GRID::CHAR],
  ['A',                                $IBEX::GRID::CHAR],
  ['1',                                $IBEX::GRID::CHAR],
  [undef,                              $IBEX::GRID::CHAR],
);

foreach(@tests) {
  my $res = IBEX::AdmissionRequest::get_column_type($_->[0]);
  is($res, $_->[1], 'Got correct column type');
}

# Test _get_mnemonics
my @depts;
my $sql = "SELECT DISTINCT dept FROM query_depts WHERE site=$SITE";
while(my $res = $DB->select_rows($sql)) {
  push(@depts, $res->{'dept'});
}
foreach(@depts) {
  my $mnemonics = IBEX::AdmissionRequest::_get_mnemonics($DB, $SITE, $_);
  isa_ok($mnemonics, ref [], '_get_mnemonics return is correct type');
  foreach(@{$mnemonics}) { 
    my $res = $DB->select_row("SELECT req,ord_or_adreq,status FROM query_info WHERE site=$SITE AND mnemonic=? AND ord_or_adreq=?", $_, 'A');
    isnt($res->{'req'}, 'A', 'Mnemonic "' . $_ . '" has correct req value in DB');
    is($res->{'ord_or_adreq'}, 'A', 'Mnemonic "' . $_ . '" has correct ord_or_adreq value in DB');
    is($res->{'status'}, 'A', 'Mnemonic "' . $_ . '" has correct status value in DB');
  }
}

# Test _create_codeset_cache
my ($expected_cs_cache, $expected_type_cache) = ({}, {});
$AdmissionRequest->{'org'} = \%ORG;
my $sql = "SELECT name,id,type FROM ord_codes WHERE type in (SELECT typeid FROM ord_code_set WHERE site=$ORG{'admcs'} AND status='A' AND flag='A') AND status='A'";
while (my $res = $DB->select_rows($sql)) {
  $expected_cs_cache->{ $res->{'type'} }->{ $res->{'id'} } = $res->{'name'};
}
$sql = "SELECT typeid, name FROM ord_code_set WHERE site=$ORG{'admcs'} AND status='A' AND flag='A'";
while (my $res = $DB->select_rows($sql)) {
  $expected_type_cache->{ $res->{'name'} } = $res->{'typeid'};
}

$expected_cs_cache = undef unless keys(%{$expected_cs_cache});
$expected_type_cache = undef unless keys(%{$expected_type_cache});

my ($cs_cache, $type_cache) = $AdmissionRequest->_create_codeset_cache();
is_deeply($cs_cache, $expected_cs_cache, 'Got correct code cache');
is_deeply($type_cache, $expected_type_cache, 'Got correct type cache');

# Test _get_queries
my (%entry_queries, %update_queries, %pending_queries);
foreach my $dept (@depts) {
  my $queries = IBEX::AdmissionRequest::_get_queries($DB, $SITE, $dept);
  isa_ok($queries, ref [], '_get_queries return is correct type');
  foreach my $query (@{$queries}) {
    my $sql =
      "SELECT req,ord_or_adreq,status,displaytype," .
      join(',', IBEX::AdmissionRequest::QUERY_INFO_COLS()) .
      " FROM query_info WHERE site=$SITE AND mnemonic in (SELECT mnemonic FROM query_depts WHERE site=$SITE AND dept='$dept') AND req<>'A' AND ord_or_adreq='A' AND status='A' ORDER BY position";
    my ($position, $i);
    while (my $res = $DB->select_rows($sql)) {
      if($dept eq IBEX::AdmissionRequest::ENTRY_DISPLAY()) {
        $entry_queries{$query->{'mnemonic'}}++;
      } elsif ($dept eq IBEX::AdmissionRequest::UPDATE_DISPLAY()) {
        $update_queries{$query->{'mnemonic'}}++;
      } elsif ($dept eq IBEX::AdmissionRequest::PENDING_DISPLAY()) {
        $pending_queries{$query->{'mnemonic'}}++;
      }
      ok($res->{'position'} >= $position, 'Results are ordered by position');
      if ($query->{'column_type'}) {
        my $column_type = IBEX::AdmissionRequest::get_column_type($res->{'displaytype'});
        if ($column_type) {
          unless ($query->{'column_type'} =~ /[TN]/) {
            is($column_type, $query->{'column_type'}, 'Got correct display type');
          }
        }
      }
      unless ($i) {
        foreach(IBEX::AdmissionRequest::QUERY_INFO_COLS()) {
          ok(defined $res->{$_}, "Pulled requested column '$_'");
        }
      }
      isnt($res->{'req'}, 'A', 'Query has correct req value in DB');
      is($res->{'ord_or_adreq'}, 'A', 'Query has correct ord_or_adreq value in DB');
      is($res->{'status'}, 'A', 'Query has correct status value in DB');
      $position = $res->{'position'};
      $i++;
    }
  }
}

# Test individual query type and mnemonic retrieval (they user _get_queries and _get_mnemonics)
my $entry_queries = IBEX::AdmissionRequest::get_entry_queries($DB, $ORG{'admcs'});
my $entry_queries_oo = $AdmissionRequest->get_entry_queries();
is_deeply($entry_queries, $entry_queries_oo, 'Standard and OO call got same results');
foreach(@{$entry_queries}) {
  ok($entry_queries{$_->{'mnemonic'}}, 'Got valid entry query');
}

my $entry_query_mnemonics = IBEX::AdmissionRequest::get_entry_query_mnemonics($DB, $ORG{'admcs'});
my $entry_query_mnemonics_oo = $AdmissionRequest->get_entry_query_mnemonics();
is_deeply($entry_query_mnemonics, $entry_query_mnemonics_oo, 'Standard and OO call got same results');

my $update_queries = IBEX::AdmissionRequest::get_update_queries($DB, $ORG{'admcs'});
my $update_queries_oo = $AdmissionRequest->get_update_queries();
is_deeply($update_queries, $update_queries_oo, 'Standard and OO call got same results');
foreach(@{$update_queries}) {
  ok($update_queries{$_->{'mnemonic'}}, 'Got valid update query');
}

my $update_query_mnemonics = IBEX::AdmissionRequest::get_update_query_mnemonics($DB, $ORG{'admcs'});
my $update_query_mnemonics_oo = $AdmissionRequest->get_update_query_mnemonics();
is_deeply($update_query_mnemonics, $update_query_mnemonics_oo, 'Standard and OO call got same results');

my $pending_queries = IBEX::AdmissionRequest::get_pending_queries($DB, $ORG{'admcs'});
my $pending_queries_oo = $AdmissionRequest->get_pending_queries();
is_deeply($pending_queries, $pending_queries_oo, 'Standard and OO call got same results');
foreach(@{$pending_queries}) {
  ok($pending_queries{$_->{'mnemonic'}}, 'Got valid pending query');
}

# TODO: These tests depend too much on database content.  They should be
# improved

# Test get_saved_queries
foreach(@ibex_numbers, ['18700301123459', '18700301123459']) {
  my $queries = $AdmissionRequest->get_saved_queries($_->[1]);
  isa_ok($queries, ref {}, "Got hash ref back for saved queries with $_->[1]");
}
isa_ok($AdmissionRequest->get_saved_queries(''), ref {}, 'Got hash ref back for invalid input');
ok(keys(%{$AdmissionRequest->get_saved_queries('')}) == 0, 'Hash for invalid input is empty');

# Test convert_to_report/printing_display
my (%entry_info, %update_info, %pending_info);
foreach(@{$entry_queries}) {
  $entry_info{$_->{'mnemonic'}} = $_;
}
foreach(@{$update_queries}) {
  $update_info{$_->{'mnemonic'}} = $_;
}
foreach(@{$pending_queries}) {
  $pending_info{$_->{'mnemonic'}} = $_;
}

foreach(@ibex_numbers) {
  my $ibex = $_->[1];
  my $saved_queries = $AdmissionRequest->get_saved_queries($ibex);

  # TODO: There is a bug in IBEX::AdmissionRequest here where it's getting a
  # list reference back from _get_all_queries and then storing it in a spot
  # used as a hash ref later in the code, which causes it to fail at runtime.
  # This code currently works in PulseCheck because query info is provided to
  # these convert calls by the calling code.
  # my $test_saved_entry_display_queries = $AdmissionRequest->convert_to_reporting_display($saved_queries, undef);
  # $AdmissionRequest->{'org'}->{'admcs'} = 1;
  # $AdmissionRequest->{'query_info'} = undef;
  # my $test_saved_entry_display_queries_2 = $AdmissionRequest->convert_to_reporting_display($saved_queries, undef);

  my $saved_entry_reporting_display_queries = $AdmissionRequest->convert_to_reporting_display($saved_queries, \%entry_info);
  my $saved_entry_printing_display_queries = $AdmissionRequest->convert_to_printing_display($saved_queries, \%entry_info);

  my $saved_update_reporting_display_queries = $AdmissionRequest->convert_to_reporting_display($saved_queries, \%update_info);
  my $saved_update_printing_display_queries = $AdmissionRequest->convert_to_printing_display($saved_queries, \%update_info);

  my $saved_pending_reporting_display_queries = $AdmissionRequest->convert_to_reporting_display($saved_queries, \%pending_info);
  my $saved_pending_printing_display_queries = $AdmissionRequest->convert_to_printing_display($saved_queries, \%pending_info);

  # TODO: Add specific tests for each query type
  foreach my $e (keys(%entry_info)) {
    my $saved_entry_r = (grep { $_->{'mnemonic'} eq $e } values(%{$saved_entry_reporting_display_queries}))[0];
    my $saved_entry_p = (grep { $_->{'mnemonic'} eq $e } values(%{$saved_entry_printing_display_queries}))[0];
    if (defined $saved_entry_r) {
      isa_ok($saved_entry_r, ref {}, 'Found entry value in reporting');
    }
    if (defined $saved_entry_p) {
      isa_ok($saved_entry_p, ref {}, 'Found entry value in display');
    }
  }

  foreach my $u (keys(%update_info)) {
    my $saved_update_r = (grep { $_->{'mnemonic'} eq $u } values(%{$saved_update_reporting_display_queries}))[0];
    my $saved_update_p = (grep { $_->{'mnemonic'} eq $u } values(%{$saved_update_printing_display_queries}))[0];
    if (defined $saved_update_r) {
      isa_ok($saved_update_r, ref {}, 'Found update value in reporting');
    }
    if (defined $saved_update_p) {
      isa_ok($saved_update_p, ref {}, 'Found update value in display');
    }
  }

  foreach my $p (keys(%pending_info)) {
    my $saved_pending_r = (grep { $_->{'mnemonic'} eq $p } values(%{$saved_pending_reporting_display_queries}))[0];
    my $saved_pending_p = (grep { $_->{'mnemonic'} eq $p } values(%{$saved_pending_printing_display_queries}))[0];
    if (defined $saved_pending_r) {
      isa_ok($saved_pending_r, ref {}, 'Found pending value in reporting');
    }

    if (defined $saved_pending_p) {
      isa_ok($saved_pending_p, ref {}, 'Found pending value in display');
    }
  }

  foreach(keys(%{$saved_entry_reporting_display_queries})) {

  }
}

$ORG{'site'} = 255;
my @results;
my $sql = "SELECT * FROM admission_request WHERE site=255";
while(my $res = $DB->select_rows($sql)) {
  push(@results, $res);
}

# Test update_admission_request_admit_info
foreach my $res (@results) {
  $PAT{'ibex'} = $res->{'ibex'};

  my $table = $DB->select_row("SELECT ibex FROM pat WHERE ibex=?", $PAT{'ibex'})->{'ibex'} ? 'pat' : 'hst';
  if ($table eq 'hst') {
    my $ibex = $DB->select_row("SELECT ibex FROM hst WHERE ibex=$PAT{'ibex'} AND site=255")->{'ibex'};
    next unless $ibex =~ /\S/;
  }
  my $info = $DB->select_row("SELECT admitroom,admitarea FROM $table WHERE site=255 AND ibex=$PAT{'ibex'}");
  my $table_room = $info->{'admitroom'};
  my $table_area = $info->{'admitarea'};
  my $room = 'NEW';

  my %default = %{$res};
  my $id = delete $default{'id'};
  $room = reverse($room) if ($table_room eq $room || $default{'admitroom'} eq $room);

  # Only C and I should update the assign date
  foreach my $setting ('C', 'I', 'B') {
    substr($ORG{'opts'}, 204, 1, $setting);
    my $Adm2 = IBEX::AdmissionRequest->new($DB, \%PAT, \%ORG, $data_items, \%DRS);

    # OO call test without admit room, but with admit area.
    $Adm2->update_admission_request_admit_info({'admitarea' => 'A'}, \%ORG, $default{'ibex'});
    my $result = $DB->select_row("SELECT * FROM admission_request WHERE site=255 AND id=$id");
    my $tbl_result = $DB->select_row("SELECT admitroom,admitarea FROM $table WHERE ibex=$PAT{'ibex'} AND site=255");
    if ($result->{'status'} eq 'P' && $setting =~ /[CI]/) {
      is($tbl_result->{'admitroom'}, '', 'Admit room blanked out when not provided');
      is($result->{'assign_date_time'}, 'NULL', 'Admit room assign date/time blanked out when admin room not provided');
      is($tbl_result->{'admitarea'}, 'A', 'Admit area set when provided w/ admission request');
    } else {
      is($tbl_result->{'admitarea'}, 'A', 'Admit area set when provided w/o admission request');
    }

    # OO call test with admit room.
    $Adm2->update_admission_request_admit_info({'admitroom' => $room}, \%ORG, $default{'ibex'});

    my $result = $DB->select_row("SELECT * FROM admission_request WHERE site=255 AND id=$id");
    my $tbl_result = $DB->select_row("SELECT admitroom FROM $table WHERE ibex=$PAT{'ibex'} AND site=255");

    if ($setting =~ /[CI]/ && $default{'status'} eq 'P') {
      is($result->{'admitroom'}, $room, 'Admit room was updated from OO call for ' . $default{'ibex'});
    } else {
      isnt($result->{'admitroom'}, $room, 'Admit room was updated from OO call for ' . $default{'ibex'});
    }
    is($tbl_result->{'admitroom'}, $room, "Admit room was updated in $table from OO call for $default{'ibex'}");

    # Do update again and make sure assign_date_time is not changed when already present
    my $new_time = '123456789012';
    $DB->execute("UPDATE admission_request SET assign_date_time='$new_time' WHERE site=255 AND id=$id");
    $Adm2->update_admission_request_admit_info({'admitroom' => $room}, \%ORG, $default{'ibex'});

    my $result = $DB->select_row("SELECT * FROM admission_request WHERE site=255 AND id=$id");
    my $tbl_result = $DB->select_row("SELECT admitroom FROM $table WHERE ibex=$PAT{'ibex'} AND site=255");
    if ($setting =~ /[CI]/ && $default{'status'} eq 'P') {
      is($result->{'admitroom'}, $room, 'Admit room remained after OO call for ' . $default{'ibex'});
      is($result->{'assign_date_time'}, $new_time, 'Assign date/time remained after OO call for ' . $default{'ibex'});
    }
    is($tbl_result->{'admitroom'}, $room, "Admit room remained in $table from OO call for $default{'ibex'}");

    # Roll back changes
    my @params = values(%default);
    my @cols = keys(%default);
    my $str = join(',', map { "$_=?" } @cols);
    $DB->execute("UPDATE admission_request SET $str WHERE site=255 AND id=$id", @params);
    $DB->execute("UPDATE $table SET admitroom=?,admitarea=? WHERE site=255 AND ibex=$PAT{'ibex'}", $table_room, $table_area);
    my $result = $DB->select_row("SELECT admitroom,admitarea FROM admission_request WHERE site=255 AND id=$id");
    is($result->{'admitroom'}, $default{'admitroom'}, 'Admit room was restored in admission_request');
    is($result->{'admitarea'}, $default{'admitarea'}, 'Admit area was restored in admission_request');
    my $result = $DB->select_row("SELECT admitroom,admitarea FROM $table WHERE site=255 AND ibex=$PAT{'ibex'}");
    is($result->{'admitroom'}, $table_room, "Admit room was restored in $table");
    is($result->{'admitarea'}, $table_area, "Admit area was restored in $table");

    # Standard call test
    IBEX::AdmissionRequest::update_admission_request_admit_info({'admitroom' => $room}, \%ORG, $default{'ibex'});

    my $result = $DB->select_row("SELECT * FROM admission_request WHERE site=255 AND id=$id");
    my $tbl_result = $DB->select_row("SELECT admitroom FROM $table WHERE ibex=$PAT{'ibex'} AND site=255");

    if ($setting =~ /[CI]/ && $default{'status'} eq 'P') {
      is($result->{'admitroom'}, $room, 'Admit room was updated from standard call for ' . $default{'ibex'});
    } else {
      isnt($result->{'admitroom'}, $room, 'Admit room was updated from standard call for ' . $default{'ibex'});
    }
    is($tbl_result->{'admitroom'}, $room, "Admit room was updated in $table from standard call for $default{'ibex'}");

    # Roll back changes
    $DB->execute("UPDATE admission_request SET $str WHERE site=255 AND id=$id", @params);
    $DB->execute("UPDATE $table SET admitroom='$table_room' WHERE site=255 AND ibex=$PAT{'ibex'}");
    my $result = $DB->select_row("SELECT admitroom FROM admission_request WHERE site=255 AND id=$id");
    is($result->{'admitroom'}, $default{'admitroom'}, 'Admit room was restored in admission_request');
    my $result = $DB->select_row("SELECT admitroom FROM $table WHERE site=255 AND ibex=$PAT{'ibex'}");
    is($result->{'admitroom'}, $table_room, "Admit room was restored in $table");
  }
}

# Test provider_fax, which is not responsible for modifying data in
# admission_request, so it's a bit simpler.
$ORG{'faxsite'} = 1;
my @fax_entries;
my $sql = "SELECT TOP 2 * FROM fax WHERE site=? AND LTRIM(RTRIM(last+first))=''";
while(my $res = $DB->select_rows($sql, $ORG{'faxsite'})) {
  push(@fax_entries, $res);
}
$sql = "SELECT TOP 2 * FROM fax WHERE site=? AND last+first>' '";
while(my $res = $DB->select_rows($sql, $ORG{'faxsite'})) {
  push(@fax_entries, $res);
}
my $Adm2 = IBEX::AdmissionRequest->new($DB, \%PAT, \%ORG, $data_items, \%DRS);
my $prev;
my $trx_sql = "SELECT count(*) AS cnt FROM trx WHERE type=? AND service=? AND site=? AND ibex=?";
$DB->execute('DELETE FROM trx where type=? AND service=? AND site=? AND ibex=?', IBEX::AdmissionRequest::FAX_TRX_TYPE(), IBEX::AdmissionRequest::FAX_TRX_SERVICE(), 255, $PAT{'ibex'});
foreach my $fax (@fax_entries, {'name' => 'Foo'}, {'num' => 12389471234987}, {'name' => 'Bar'}, {'name' => 'Bar'}) {
  foreach my $doc_type ('att','adm','ref') {
    my $trx_result;
    my $name = $fax->{'last'} . ', ' . $fax->{'first'};
    $name = $fax->{'addr1'} unless $name =~ /\w/;
    
    my $PCD = {
      'name' => $name,
      'num'  => $fax->{'num'},
      'type' => $doc_type,
      'prev' => ($prev ? $prev->{'name'} : undef),
      'id'   => 'Q',
    };

    # Test OO call
    my $initial_count = $DB->select_row($trx_sql, IBEX::AdmissionRequest::FAX_TRX_TYPE(), IBEX::AdmissionRequest::FAX_TRX_SERVICE(), 255, $PAT{'ibex'})->{'cnt'};
    my $trx = $Adm2->provider_fax($PCD);
    ok($trx>0||!defined $trx, 'trx return from OO call');
    if ($PCD->{'num'} || $PCD->{'prev'}) {
      my $new_count = $DB->select_row($trx_sql, IBEX::AdmissionRequest::FAX_TRX_TYPE(), IBEX::AdmissionRequest::FAX_TRX_SERVICE(), 255, $PAT{'ibex'})->{'cnt'};
      if ($initial_count > 0) {
        cmp_ok($new_count, '>=', $initial_count, "Fax trx entry updated");
      } else {
        is($new_count, $initial_count+1, "Fax trx entry count remained the same");
      }
      $trx_result = $PCD->{'num'};
    } 

    if ($trx_result && $trx) {
      my $trx_sql2 = "SELECT * FROM trx WHERE type=? AND service=? AND site=? AND ibex=? AND losecs=?";
      my $trx_hash = $DB->select_row($trx_sql2, IBEX::AdmissionRequest::FAX_TRX_TYPE(), IBEX::AdmissionRequest::FAX_TRX_SERVICE(), 255, $PAT{'ibex'}, $trx);
      is($trx_hash->{'name'}, $name, 'Got expected trx.name value');
      is($trx_hash->{'tid'}, $doc_type, 'Got expected trx.tid value');
      is($trx_hash->{'service'}, IBEX::AdmissionRequest::FAX_TRX_SERVICE(), 'Got expected trx.service value');
      is($trx_hash->{'type'}, IBEX::AdmissionRequest::FAX_TRX_TYPE(), 'Got expected trx.type value');
      is($trx_hash->{'alienkey'}, $fax->{'num'}, 'Got expected trx.alienkey value');
      is($trx_hash->{'riskred'}, 'FUD', 'Got expected trx.riskred value');
    }

    # Test standard call
    $initial_count = $DB->select_row($trx_sql, IBEX::AdmissionRequest::FAX_TRX_TYPE(), IBEX::AdmissionRequest::FAX_TRX_SERVICE(), 255, $PAT{'ibex'})->{'cnt'};
    my $trx = IBEX::AdmissionRequest::provider_fax(\%ORG, $PAT{'ibex'}, $PCD);
    ok(!defined $trx, 'trx return from standard call');
    if ($PCD->{'num'} || $PCD->{'prev'})  {
      my $new_count = $DB->select_row($trx_sql, IBEX::AdmissionRequest::FAX_TRX_TYPE(), IBEX::AdmissionRequest::FAX_TRX_SERVICE(), 255, $PAT{'ibex'})->{'cnt'};
      if ($initial_count > 0) {
        cmp_ok($new_count, '==', $initial_count, "Fax trx entry updated");
      } else {
        is($new_count, $initial_count, "Fax trx entry count remained the same");
      }
    }

    if ($trx_result) {
      is($trx->{'name'}, undef, 'Got expected trx.name value');
      is($trx->{'tid'}, undef, 'Got expected trx.tid value');
      is($trx->{'service'}, undef, 'Got expected trx.service value');
      is($trx->{'type'}, undef, 'Got expected trx.type value');
      is($trx->{'alienkey'}, undef, 'Got expected trx.alienkey value');
      is($trx->{'riskred'}, undef, 'Got expected trx.riskred value');
    }
  }
  $prev = $fax;
}

sub get_admission_request_id {
  my $trigger_file = shift;

  my $fh;
  if (! open( $fh, '<', $trigger_file ) ) {
    return;
  }
  
   # Read first line of trigger file and find admission request id
  my $admission_request_id = <$fh>;
  chomp($admission_request_id);
  close $fh;
  
  return $admission_request_id;
}
