# Automated tests for EMR/XML.pm
use strict;
use Test::Exception;
use Test::More 'no_plan';

use_ok('IBEX::AlgMed');
use_ok('IBEX::DB');
use_ok('IBEX::EMR::XML');
use_ok('IBEX::Medication');
use_ok('IBEX::Results::ProcessResultsFiles');
use_ok('IBEX::Utils');
use_ok('Data::Dumper');
use_ok('TestMethods');
use_ok('XML::Simple');

require_ok("lib31.ibx");
require_ok("lib34.ibx");

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $db = IBEX::DB->create();
my $site = 255;
my $cutoff_ibex = '20500101000000';
my $timestamp = IBEX::Time::timestamp();
my $user = 1;
my $test_file = 'emr_xml.xml';
my $test_medrec = 'EMR_XML_TEST';
my $test_acctnum = 'abcz09178';
my $test_org = $db->select_row('SELECT * FROM org WHERE site=?', $site);
my $root = $test_org->{'root'} || $db->select_row('SELECT root FROM org WHERE site=?', 1)->{'root'};

# Create one test patient in pat and hst to guarantee that we have some patients
my $pat = get_test_patient({'site' => $site});
my $hst = get_test_patient({'site' => $site}, 1);

my @chart_data;
while(<DATA>) {
  push(@chart_data, $_);
}
foreach($pat, $hst) {
  my $ibex = $_->get_field('ibex');
  my $EMR = IBEX::EMR->new($site, $ibex, {'for_writing' => 1});
  my $chart_file = $EMR->{'emr_file'};
  my $chart_dir = $chart_file;
  $chart_dir =~ s/\d{14}.*$//;
  IBEX::Utils::create_directory($chart_dir);
  open my $chart_fh, '>', $chart_file;
  print $chart_fh @chart_data;
  close $chart_fh;
}

my %account_nums;## keep track of account numbers so we don't get duplicates

my @hst_pats;
while (my $res = $db->select_rows('SELECT TOP 20 * FROM hst WHERE site=? AND ibex<? ORDER BY ibex DESC', $site, $cutoff_ibex)) {
  my $account_num = $res->{'acctnum'};
  if ($account_num =~ /\S/) {
    next if $account_nums{$account_num};
    $account_nums{$account_num} = 1;
  }
  push(@hst_pats, $res);
}

my @all_pats;
while (my $res = $db->select_rows('SELECT TOP 20 * FROM pat WHERE site=? AND ibex<?', $site, $cutoff_ibex)) {
  my $account_num = $res->{'acctnum'};
  if ($account_num =~ /\S/) {
    next if $account_nums{$account_num};
    $account_nums{$account_num} = 1;
  }
  push(@all_pats, $res);
}

my @original_charts;
foreach(@all_pats, @hst_pats) {
	my $EMR = IBEX::EMR->new($site, $_->{'ibex'}, {'for_writing' => 1});
  my $chart_file = $EMR->{'emr_file'};
  if (-e $chart_file) {
    open my $chart_fh, '<', $chart_file;
    my @chart_lines = <$chart_fh>;
    close $chart_fh;
    push(@original_charts, {'file' => $chart_file, 'lines' => \@chart_lines});
  } else {
    my $dir = $chart_file;
    $dir =~ s/\d{14}\.txt$//;
    IBEX::Utils::create_directory($dir);
    open my $chart_fh, '>', $chart_file;
    print $chart_fh @chart_data;
    close $chart_fh;
    push(@original_charts, {'file' => $chart_file, 'lines' => []});
  }
}

my @columns = (qw(root anyname1 anyname2 anyname3 anyname4 anyname5 anyname6
                 anyname7 anyname8 admitcs exitcs paycs concs racecs langcs
                 ttrancs dtrancs urgcs anycs1 anycs2 anycs3 anycs4 anycs5
                 anycs6 anycs7 anycs8 admdoc attdoc refdoc callbackcs vscs
                 nctcs site name ethnicitycs
                ));

# Test constructor
my $failed_ref = undef;
my $XML = IBEX::EMR::XML->new('a');
ok(ref($XML) eq $failed_ref, 'Constructor failed with incorrect parameters');
like(IBEX::EMR::XML::get_last_error(), qr/\S/, "Package errors set");

$XML = IBEX::EMR::XML->new($user, 'a');
ok(ref($XML) eq $failed_ref, 'Constructor failed with incorrect parameters');
like(IBEX::EMR::XML::get_last_error(), qr/\S/, "Package errors set");

$XML = IBEX::EMR::XML->new('a', $site);
ok(ref($XML) eq $failed_ref, 'Constructor failed with incorrect parameters');
like(IBEX::EMR::XML::get_last_error(), qr/\S/, "Package errors set");

$XML = IBEX::EMR::XML->new($user, $site*100);
ok(ref($XML) eq $failed_ref, 'Constructor failed with incorrect parameters');
like(IBEX::EMR::XML::get_last_error(), qr/\S/, "Package errors set");

$XML = IBEX::EMR::XML->new($user, $site, 'a');
ok(ref($XML) eq 'IBEX::EMR::XML', 'Constructor worked without correct DB');
isa_ok($XML->{'db'}, 'IBEX::DB', 'DB handle was created when not provided');

$XML = IBEX::EMR::XML->new($user, $site, 'a', []);
ok(ref($XML) eq $failed_ref, 'Constructor failed with incorrect parameters');
like(IBEX::EMR::XML::get_last_error(), qr/\S/, "Package errors set");

# Test org information hash creation from nothing provided
$XML = IBEX::EMR::XML->new($user, $site, $db);
foreach (@columns) {
  ok(exists($XML->{'org'}->{$site}->{$_}), 'Necessary column value was looked up in org: ' . $_);
}

# Make sure all patients we're testing have necessary test data
#
# TODO: Check for this data in the output
my %timers;
my $sql = 'SELECT TOP 1 * FROM trx WHERE TYPE=? AND site<>?';
foreach my $type ('R', 'S', 'T') {
  $timers{$type} = $db->select_row($sql, $type, $site);
}

my (@active_meds, @inactive_meds);
my $med_sql = "SELECT TOP 1 * FROM med WHERE site<>? AND status=? AND ibex<? ORDER BY ibex DESC";
my $med_details_sql = 'SELECT * FROM med_details WHERE losecs=? AND site=? AND ibex=?';
my $active_med = $db->select_row($med_sql, $site, IBEX::Medication::ACTIVE(), $cutoff_ibex);
while(my $res = $db->select_rows($med_details_sql, @{$active_med}{'losecs','site','ibex'})) {
  push(@active_meds, $res);
}
my $inactive_med = $db->select_row($med_sql, $site, IBEX::Medication::INACTIVE(), $cutoff_ibex);
while(my $res = $db->select_rows($med_details_sql, @{$inactive_med}{'losecs','site','ibex'})) {
  push(@inactive_meds, $res);
}

my %orders;
my $sql = '"SELECT TOP 1 * FROM trx WHERE site<>? AND type=? AND status<>? AND service=?';
foreach my $service (200, 210, 230) {
  $orders{$service} = $db->select_row($sql, 'Q', 'I', $service);
}

my %docs;
my $sql = "SELECT TOP 10 * FROM trx WHERE site<>? AND (type=? OR (type=? AND alienkey LIKE '%pdf') OR (type=? AND alienkey NOT LIKE '%pdf')) AND status<>?";
while (my $res = $db->select_rows($sql, $site, 'D', 'I', 'I', 'I')) {
  unless(ref($docs{$res->{'type'}}) eq ref {}) {
    $docs{$res->{'name'}} = $res;
  }
}

my (%prescriptions);
my $sql = 'SELECT TOP 10 * FROM rx WHERE site<>? AND status=?';
while (my $res = $db->select_rows($sql, $site, 'A')) {
  $prescriptions{$res->{'name'}} = $res;
}
my $sql = 'SELECT TOP 1 * FROM rx WHERE site<>? AND status=?';
my $res = $db->select_row($sql, $site, 'I');
$prescriptions{$res->{'name'}} = $res;

my %allergies;
my $sql = 'SELECT TOP 100 * FROM alg WHERE site<>? AND status=?';
foreach my $status ('A', 'I') {
  while(my $res = $db->select_rows($sql, $site, $status)) {
    $res->{'name'} .= ' XML test';
    next if exists $allergies{$res->{'name'}};
    $allergies{$res->{'name'}} = $res;
  }
}
$sql = 'SELECT TOP 100 * FROM alg WHERE site<>? AND actionstatus=?';
foreach my $actionstatus ('C', 'U', 'R') {
  while(my $res = $db->select_rows($sql, $site, $actionstatus)) {
    $res->{'name'} .= ' XML test';
    next if exists $allergies{$res->{'name'}};
    $allergies{$res->{'name'}} = $res;
  }
}

my $image = $db->select_row('SELECT TOP 1 * FROM trx');
$image->{'site'} = $site;
$image->{'type'} = 'K';
$image->{'status'} = 'A';
$image->{'alienkey'} = 1;
$image->{'losecs'} = 48348;

# Test data for results
my $lab_test_name = 'BASIC METABOLIC PANEL';
my $rad_test_name = 'CT - ABDOMEN PELVIS';
my $results_table = IBEX::Results::ProcessResultsFiles::RESULTS_TABLE();
my @results_data = get_results_data();

my ($assigned_data, $tbl);
foreach my $test_patient (@all_pats, @hst_pats) {
  my $pat = $test_patient->{'ibex'};

  # Timers
  my $sql = 'SELECT count(*) AS cnt FROM trx WHERE type=? AND site=? AND ibex=?';
  foreach (keys(%timers)) {
    my $res = $db->select_row($sql, $_, $site, $pat);
    unless($res->{'cnt'}) {
      insert_data($db, $site, $pat, 'trx', $timers{$_});
    }
  }

  # Medications
  my $sql = 'SELECT count(*) AS cnt FROM med WHERE ibex=? AND site=? AND status=?';
  my $res = $db->select_row($sql, $pat, $site, IBEX::Medication::ACTIVE());
  unless($res->{'cnt'}) {
    insert_data($db, $site, $pat, 'med', $active_med);
    foreach(@active_meds) {
      insert_data($db, $site, $pat, 'med_details', $_);
    }
  }
  my $res = $db->select_row($sql, $pat, $site, IBEX::Medication::INACTIVE());
  unless($res->{'cnt'}) {
    insert_data($db, $site, $pat, 'med', $inactive_med);
    foreach(@inactive_meds) {
      insert_data($db, $site, $pat, 'med_details', $_);
    }
  }

  # Orders
  my $sql = 'SELECT count(*) AS cnt FROM trx WHERE type=? AND service=? AND site=? AND ibex=?';
  foreach (keys(%orders)) {
    my $res = $db->select_row($sql, 'Q', $_, $site, $pat);
    unless($res->{'cnt'}) {
      insert_data($db, $site, $pat, 'trx', $orders{$_});
    }
  }

  # Documents
  my $sql = 'SELECT count(*) AS cnt FROM trx WHERE type=? AND name=? AND site=? AND ibex=?';
  foreach(values(%docs)) {
    my $res = $db->select_row($sql, @{$_}{'type','name'}, $site, $pat);
    unless($res->{'cnt'}) {
      insert_data($db, $site, $pat, 'trx', $_);
    }
  }

  # Images
  my $sql = 'SELECT * FROM trx WHERE type=? AND status=? AND site=? AND ibex=?';
  my $res = $db->select_row($sql, 'K', 'A', $site, $pat);
  if($res->{'ibex'}) {
    $image = $res;
  } else {
    insert_data($db, $site, $pat, 'trx', $image);
  }

  # Prescriptions
  my $sql = 'SELECT count(*) AS cnt FROM rx WHERE AND site=? AND ibex=?';
  my $res = $db->select_row($sql, $site, $pat);
  unless($res->{'cnt'} > int((keys %prescriptions) / 2)) {
    foreach(values(%prescriptions)) {
      insert_data($db, $site, $pat, 'rx', $_);
    }
  }

  # Set medrec and account number for a test patient
  unless($assigned_data) {
    $tbl = 'pat';
    my $res = $db->select_row("SELECT * FROM $tbl WHERE ibex=?", $pat);
    unless ($res->{'site'}) {
      $tbl = 'hst';
      $res = $db->select_row("SELECT * FROM $tbl WHERE ibex=?", $pat);
    }
    $db->execute("UPDATE $tbl SET medrec=?, acctnum=? WHERE ibex=?", $test_medrec, $test_acctnum, $pat);
    $assigned_data = \%{$test_patient};
    $test_patient->{'acctnum'} = $test_acctnum;
    $test_patient->{'medrec'} = $test_medrec;
  }

  # Results
  if ($test_patient->{'acctnum'} =~ /\S/) {
    next unless ($test_patient->{'ibex'} gt $test_org->{'firstnct'});
    $test_patient->{'test_results'} = 1;
    require DBI;
    my $dbh = DBI->connect("dbi:ODBC:ibex", undef, undef, {'PrintError' => 0});
    foreach my $col (
      {'name' => 'loinc', 'type' => 'varchar(20)'},
      {'name' => 'tests_loinc', 'type' => 'varchar(200)'},) {
      my $sql = 'SELECT TOP 1 ' . $col->{'name'} . " FROM $results_table";
      my $res = $db->select_row($sql);
      unless(keys %{$res}) {
        $dbh->do("ALTER TABLE $results_table ADD $col->{'name'} $col->{'type'}");
      }
    }
    $dbh->do("ALTER TABLE $results_table ALTER column tests_result varchar(200)");
    $dbh->disconnect;
    foreach(@results_data) {
      $_->{'account_number'} = $test_patient->{'acctnum'};
      $test_patient->{'test_results'} = 0 unless insert_data($db, $site, $test_patient->{'ibex'}, $results_table, $_);
    }
  }

  # Allergies
  foreach(values(%allergies)) {
    insert_data($db, $site, $pat, 'alg', $_);
  }
}

my @list = grep { $_->{'medrec'} ne $assigned_data->{'medrec'} } (reverse @hst_pats);
$db->execute('UPDATE hst SET medrec=? WHERE ibex=?', '', $list[0]->{'ibex'});
$db->execute('UPDATE hst SET site=? WHERE ibex=?', 0, $list[1]->{'ibex'});

# Make sure custom code retrieval from other sites works properly
foreach(1..8) {
  set_field('org', "site=$site", 'anycs' . $_, $site);
  set_field('org', "site=$site", 'anyname' . $_, 'Custom Code ' . $_);
}
my $org = $db->select_row("SELECT * FROM org WHERE site=$site");
$XML = IBEX::EMR::XML->new($user, $site, $db, {'org' => $org});

foreach(1..8) {
  my $other_site = 3;
  my $col = 'anyname' . $_;
  my $anyname = 'OS custom code ' . $_;
  set_field('org', "site=$other_site", 'anycs' . $_, $other_site);
  set_field('org', "site=$other_site", 'anyname' . $_, $anyname);
  $org->{'anycs' . $_} = $other_site;

  $XML = IBEX::EMR::XML->new($user, $site, $db, {'org' => $org});
  is($XML->{'org'}->{$site}->{$col}, $anyname, 'Correct custom code for anycs' . $_ . ' (' . $anyname . ') retrieved from shared site');
  $org->{'anycs' . $_} = $site;
}

# Test addition of new items to org information hash when only a partial
# information hash is provided to the constructor
my $i;
foreach (@columns) {
  my @partial_list = @columns[0..$i];
  my @remaining_list = @columns[$i+1..$#columns];

  my $org = $db->select_row('SELECT ' . join(',',@partial_list) . ' FROM org WHERE site=?', $site);
  $XML = IBEX::EMR::XML->new($user, $site, $db, {'org' => $org});
  my $partial_count = 0;
  foreach(@partial_list) {
    $partial_count++ if exists $XML->{'org'}->{$site}->{$_};
  }
  is($partial_count, scalar @partial_list, 'All expected columns still present in org');
  my $remaining_count = 0;
  foreach(@remaining_list) {
    $remaining_count++ if exists $XML->{'org'}->{$site}->{$_};
  }
  is($remaining_count, scalar @remaining_list, 'All expected column values looked up in org');
  $i++;
}

# Make sure drug_categories is populated from constructor
ok(ref $XML->{'drug_categories'} eq ref {} && %{$XML->{'drug_categories'}}, 'Multum categories are present');

# Make sure nothing comes back from _make_tag_and_attribs when invalid params
# are passed to it.
my $ret_val = $XML->_make_tag_and_attribs('blah', 'a',' ','c');
is($ret_val, '<blah>', 'Correct tag creation from incomplete attributes list');

$XML = IBEX::EMR::XML->new($user, $site, $db, {'patient_list' => {}});
ok(ref $XML->{'patient_list'} ne ref [], 'Patient list in incorrect format accomplishes nothing');

my @patient_list = ('a', $all_pats[0]->{'ibex'}, 'b', '389alkdjas');
$XML = IBEX::EMR::XML->new($user, $site, $db, {'patient_list' => \@patient_list});

my @stored_patients = @{$XML->{'patient_list'}};
ok((!grep { $_ !~ /^\d{14}$/ } @stored_patients), 'Only stored patients with 14-digit ibex numbers');

$XML->add_to_patient_list(map { $_->{'ibex'} } @all_pats);
my @new_stored_patients = @{$XML->{'patient_list'}};
ok((@stored_patients != @new_stored_patients || $stored_patients[0] != $new_stored_patients[0]), 'Set new patient list correctly');
ok((!grep { $_ !~ /^\d{14}$/ } @new_stored_patients), 'Only stored patients with 14-digit ibex numbers');

$XML->add_to_patient_list('a');
my @newer_stored_patients = @{$XML->{'patient_list'}};
ok($newer_stored_patients[-1] eq $new_stored_patients[-1], 'Adding non-ibex number format items to the patient list failed');

$XML->add_to_patient_list(map { $_->{'ibex'} } @hst_pats);
my @hst_patients_included = @{$XML->{'patient_list'}};
foreach my $hst_pat (@hst_pats) {
  ok((grep {$_ eq $hst_pat->{'ibex'}} @hst_patients_included), "Added history patient $hst_pat->{'ibex'}");
}

$XML->process_patients();
ok($XML->{'patient_count'} > 0, 'Patient count has been set');

# Test images with http/https with and without hosts
my $iXML = IBEX::EMR::XML->new($user, $site, $db, {'org' => $org});
my $ipath = $db->select_row('SELECT scanroot FROM org WHERE site=?', $site)->{'scanroot'};
unless ($ipath =~ /\S/) {
  $ipath = $root . '\\images';
  $db->execute('UPDATE org SET scanroot=? WHERE site=?', $ipath, $site);
}
$ipath .= '\\' . IBEX::IMAGES::get_date_path($hst_pats[-1]->{'ibex'});
IBEX::Utils::create_directory($ipath);
my $jn = $hst_pats[-1]->{'ibex'} . $image->{'losecs'} . '.' . sprintf('%03d', ($image->{'alienkey'} || 1)) . '.jpg';
unless (-e $ipath . '\\' . $jn) {
  open my $f, '>', $ipath . '\\' . $jn;
  print $f 'Test';
  close $f;
}

my $out = redirect_stdout();
$ENV{'HTTP_HOST'} = '';
$iXML->add_to_patient_list($hst_pats[-1]->{'ibex'});
$iXML->output();
ok(${$out}!~ /ibex23\.mpex/, 'Output does not contain image viewing link');

my $out = redirect_stdout();
$ENV{'SERVER_PROTOCOL'} = 'HTTP/1.0';
$iXML->add_to_patient_list($hst_pats[-1]->{'ibex'});
$iXML->output();
ok(${$out} !~ /ibex23\.mpex/, 'Output does not contain image viewing link');

my $out = redirect_stdout();
$ENV{'HTTP_HOST'} = 'localhost';
$iXML->add_to_patient_list($hst_pats[-1]->{'ibex'});
$iXML->output();
like(${$out}, qr/http:\/\/localhost\/ibex23\.mpex/, 'Output contains image viewing link with proper protocol');

my $out = redirect_stdout();
$ENV{'SERVER_PROTOCOL'} = 'HTTPS/1.0';
$iXML->add_to_patient_list($hst_pats[-1]->{'ibex'});
$iXML->output();
like(${$out}, qr/https:\/\/localhost\/ibex23\.mpex/, 'Output contains image viewing link with proper protocol');

my $EMR = IBEX::EMR->new($site, $hst_pats[-1]->{'ibex'});
my $nct = $EMR->{'emr_file'};
my $has_form;
open my $fh, '<', $nct;
foreach(<$fh>) {
  if (/FORM\|CALL BACK\|ibex/) {
    $has_form = 1;
    last;
  }
}
close($fh);

unless ($has_form) {
  open my $fh, '>>', $nct;
  print $fh IBEX::Time::timestamp() . ':' . $user . '|20|FORM|CALL BACK|ibex=' . $hst_pats[-1]->{'ibex'} . '&print=c&formname=CALL+BACK+Form&%5EH=+&%5ECMD+Instructions%3A=asdfasdf&%5EH=+&%5ECAllergies%3A=&%5EH=+&%5ECMedicaltion+Orders%3A=&%5EH=+&%5EH=+&%5EH=+&%5EH=+&%5EH=MD+Signature%3A_________________________________&%5EH=+&%5EH=+&%5EH=Date%3A_______________&%5EH=+&%5EH=Time%3A_______________+&%5EH=+&%5EH=+&%5EH=+&%5EH=Contact+Attempt%3A&%5EH=+&%5EH=+&%5ECDate%3A=&%5ECTime%2FResponse%3A=&%5ECRN%3A=&%5EH=+&%5EH=RN+Signature%3A___________________________&%5EH=+&%5EH=+&%5ECDate%3A=&%5ECTime%2FResponse%3A=&%5ECRN%3A=&%5EH=+&%5EH=RN+Signature%3A___________________________&%5EH=+&%5EH=+&%5ECDate%3A=&%5ECTime%2FResponse%3A=&%5ECRN%3A=&%5EH=+&%5EH=RN+Signature%3A___________________________&%5EH=+&%5EH=+&%5ECDate%3A=&%5ECTime%2FResponse%3A=&%5ECRN%3A=&%5EH=+&%5EH=RN+Signature%3A___________________________&%5EH=+&%5EH=+&%5EH=+&%5EH=Phone+numbers%3A&%5ECHome%3A=&%5EH=+&%5ECWork%3A=&%5EH=+&%5ECNotes%2FConslusion%3A=&%5EH=+&%5EH=+&%5ECPatient+name%3A=&%5EH=+&%5ECMR+%23%3A=&%5ECDOB%3A=&%5EH=+&%5ECSeen%3A=&%5ECAcct%23%3A=&%5EH=+&%5EH=+&%5EH=+&%5EH=+&%5EH=RN+Signature%3A_________________________________&%5EH=DUMMY&prn=110&copies=1' . "\n";
  close($fh);
}

# Test output
my $out = redirect_stdout();
$XML->output();

like(${$out}, qr/\S/, 'Got XML output');
ok(${$out} !~ /Content\-type/, 'No Content-type header without REQUEST_METHOD');
ok(${$out} !~ /Cache\-Control/, 'No Cache-control header without REQUEST_METHOD');
ok($XML->{'patient_count'} == 0, 'Patient count was reset after output() was called');
ok(scalar(@{$XML->{'XML'}}) == 0, 'Object\'s XML was cleared after output() was called');

# Test XML::Simple hashref output

# Minimal valid tag testing. 5l test should handle this fully
my %valid = ('content' => 1);
open my $schema, '<', $test_org->{'root'} . '\\root\\t\\ibex5l.xsd';
while (<$schema>) {
  if (/xs:(?:element|attribute) (?:name|ref)="([^"]+)\"/) {
    $valid{$1}++;
  }
}
close($schema);

foreach my $pat (@all_pats, @hst_pats) {
  foreach my $tbl ('alg', 'med') {
    while (my $res = $db->select_rows("SELECT DISTINCT name FROM $tbl WHERE ibex=?", $pat->{'ibex'})) {
      $valid{$res->{'name'}}++;
    }
  }
}

$ENV{'REQUEST_METHOD'} = 'GET';
my $out = redirect_stdout();
$XML->add_to_patient_list(map { $_->{'ibex'} } (@all_pats, @hst_pats));
$XML->output();
like(${$out}, qr/\S/, 'Got XML output');
like(${$out}, qr/Content\-type/, 'Content-type header with REQUEST_METHOD');
like(${$out}, qr/Cache\-Control/, 'Cache-control header with REQUEST_METHOD');
ok($XML->{'patient_count'} == 0, 'Patient count was reset after output() was called');
ok(scalar(@{$XML->{'XML'}}) == 0, 'Object\'s XML was cleared after output() was called');

delete $ENV{'REQUEST_METHOD'};

$Data::Dumper::Indent = 1;
my %dumped;
my @dumped_lines;
my $regex = qr/'[a-z][a-z0-9_]+' =>/;
my $capturing_regex = qr/'([a-z][a-z0-9_]+)' =>/;
my $invalid;
my $tested_allergies;
foreach(@all_pats, @hst_pats) {
  my $this_invalid;
  my $XMLSimple = XML::Simple->new();
  $XML->add_to_patient_list($_->{'ibex'});
  my $XMLOut;
  eval {
    $XMLOut = $XML->output($XMLSimple);
  };
  if ($@) {
    diag("XML::Simple object error on output for patient $_->{'ibex'}: $@");
    $invalid++;
    $XML->add_to_patient_list($_->{'ibex'});
    $XMLOut = redirect_stdout();
    $XML->output();
    push(@dumped_lines, ${$XMLOut});
    next;
  }
  ok(%{$XMLOut}, 'Got XML output for ' . $_->{'ibex'});
  my @pat_dumped_lines = grep { $regex } split(/\n+/, Dumper($XMLOut));
  foreach(@pat_dumped_lines) {
    $_ =~ $capturing_regex;

    my $tag = $1;
    next if $dumped{$tag} || ($tag !~ /\S/);
    unless(ok($valid{$tag}, 'Name/attribute seems valid for XML output: "' . $tag . '"')) {
      $this_invalid++;
    }
    $dumped{$tag}++;
  }
  $invalid += $this_invalid;
  if ($this_invalid) {
    push(@dumped_lines, @pat_dumped_lines);
  }

  # Test allergies/current meds stuff
  unless($tested_allergies) {
    foreach my $name (sort { lc $a cmp lc $b } keys %allergies) {
      next unless $name =~ /\S/;
      my $res = {};
      my $c = $XMLOut->{'ibex_medical_chart'};
      if ($allergies{$name}->{'type'} eq 'A') {
        if (ref $c->{'known_allergies'}->{'allergies'} eq ref []) {
          $res = (grep { $_->{'name'} eq $name } @{$c->{'known_allergies'}->{'allergy'}})[0];
        } else {
          $res = $c->{'known_allergies'}->{'allergy'}->{$name};
        }
        # Output should only show non-Unconfirmed allergies
        if ($allergies{$name}->{'actionstatus'} ne 'U') {
          ok($res, "Found allergy node for entry '$name'");
          if ($allergies{$name}->{'status'} eq 'I') {
            unless(ok($res->{'is_inactive'}, "Inactive allergy entry '$name' is marked as inactive")) {
              diag(Dumper($res));
            }
          }
          is($res->{'actionstatus'}, $allergies{$name}->{'actionstatus'}, "Found expected <actionstatus> for '$name'");
          is($res->{'actionstatus_description'}, IBEX::AlgMed::get_status_description($allergies{$name}->{'actionstatus'}), "Found expected <actionstatus_description> for '$name'");
        # Make sure unconfirmed entries are not included
        } else {
          ok(!$res, "Did not find allergy node for unconfirmed entry '$name'");
          next;
        }
      } else {
        # Output contains all kinds of current medications entries
        if (ref $c->{'current_medications'}->{'medication'} eq ref []) {
          $res = (grep { $_->{'name'} eq $name } @{$c->{'current_medications'}->{'medication'}})[0];
        } else {
          $res = $c->{'current_medications'}->{'medication'}->{$name};
        }
        ok(keys %{$res}, "Found current meds node for '$name'");
      }

      foreach my $tag (qw(rxcui ndc entered_name entered_drug_id vendor vendor_oid)) {
        check_xml($name, $tag, "$allergies{$name}->{$tag}", $res);
      }

      # Check parent information for allergies/lack of this information for current meds
      foreach my $tag (qw(parent_name parent_id parent_vendor parent_rxcui entered_parent_name entered_parent_id)) {
        my $match = $allergies{$name}->{'type'} eq 'A' ? "$allergies{$name}->{$tag}" : undef;
        my $should_not_find = $allergies{$name}->{'type'} eq 'A' ? 0 : 1;
        check_xml($name, $tag, $allergies{$name}->{$tag}, $res, $should_not_find);
      }
    }
    $tested_allergies = 1;
  }

  $XML->add_to_patient_list($_->{'ibex'});
  my $test_out;
  $XML->output(\$test_out);
  like($test_out, qr/\S/, "XML output written to scalar when provided with reference");
}

# Test results output - only get patients who have account numbers and have the 'test_results' flag set
foreach(@all_pats, @hst_pats) {
  next unless $_->{'acctnum'} =~ /\S/ && $_->{'test_results'};
  my $ibex = $_->{'ibex'};
  my $EMR = IBEX::EMR->new($site, $ibex);
  my $chart_file = $EMR->{'emr_file'};
  next unless -e $chart_file;

  my $XMLSimple = XML::Simple->new();
  $XML->add_to_patient_list($ibex);

  my @posted_lines = (25, 30, 31);

  # Test output without results posted to the chart - should get a count of 0
  $db->execute("DELETE FROM " . IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE() . " WHERE ibex=? AND site=? AND line_num IN(" . join(',', @posted_lines) . ')', $ibex, $site);

  my $XMLOut;
  eval {
    $XMLOut = $XML->output($XMLSimple);
  };
  if ($@) {
    diag("XML::Simple object error on output for patient $ibex: $@");
    $invalid++;
    $XML->add_to_patient_list($ibex);
    $XMLOut = redirect_stdout();
    $XML->output();
    push(@dumped_lines, ${$XMLOut});
    next;
  }

  ok(%{$XMLOut}, 'Got XML output without results for ' . $ibex);
  next if (exists $XMLOut->{'ibex_medical_chart'}->{'chart'}->{'error'});
  ok(exists $XMLOut->{'ibex_medical_chart'}->{'results'}, 'results node exists');
  is($XMLOut->{'ibex_medical_chart'}->{'results'}->{'count'}, 0, 'results count is 0');

  # Now write posted results to the chart and get the XML output again - should get a count
  foreach my $num (@posted_lines) {
    my $data = {'site' => $site, 'ibex' => $ibex, 'line_num' => $num, 'order_number' => ''};
    insert_data($db, $site, $ibex, IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE(), $data);
  }

  $XML->add_to_patient_list($ibex);
  my $XMLOut;
  eval {
    $XMLOut = $XML->output($XMLSimple);
  };
  if ($@) {
    diag("XML::Simple object error on output for patient $ibex: $@");
    $invalid++;
    $XML->add_to_patient_list($ibex);
    $XMLOut = redirect_stdout();
    $XML->output();
    push(@dumped_lines, ${$XMLOut});
    next;
  }

  my $cnt = $db->select_row("SELECT count(*) AS cnt FROM ibex_archive..$results_table where ibex=?", $ibex)->{'cnt'};
  next if $cnt;

  ok(%{$XMLOut}, 'Got XML output that may have results for ' . $ibex);
  ok(exists $XMLOut->{'ibex_medical_chart'}->{'results'}, 'results node exists');
  is($XMLOut->{'ibex_medical_chart'}->{'results'}->{'count'}, 2, 'results count is 2');
  my $results = $XMLOut->{'ibex_medical_chart'}->{'results'}->{'result'};
  ok(exists $results->{$lab_test_name}, "$lab_test_name result found for $ibex");
  ok(exists $results->{$lab_test_name}->{'test'}->{'POTASSIUM'}, "$lab_test_name POTASSIUM result found for $ibex");
  ok(keys %{$results->{$lab_test_name}->{'test'}->{'POTASSIUM'}}, "$lab_test_name POTASSIUM result has subnodes for $ibex");
  ok(exists $results->{$lab_test_name}->{'test'}->{'SODIUM'}, "$lab_test_name SODIUM result found for $ibex");
  ok(keys %{$results->{$lab_test_name}->{'test'}->{'SODIUM'}}, "$lab_test_name SODIUM result has subnodes for $ibex");
  ok(exists $results->{$rad_test_name}, "$rad_test_name result found for $ibex");
  ok(exists $results->{$rad_test_name}->{'test'}->{'text'}, "$rad_test_name result text found for $ibex");

  $db->execute("DELETE FROM " . IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE() . " WHERE ibex=? AND site=? AND line_num IN(" . join(',', @posted_lines) . ')', $ibex, $site);
}

if ($invalid) {
  diag("Errors encountered. Dumping output XML to file EMR_XML.debug for investigation");
  open my $f, '>', 'EMR_XML.debug';
  print $f join("\n", @dumped_lines) . "\n";
  close $f;
}

# Staff lookup
is($XML->_staff_lookup(-1)->{'first'}, '', 'Lookup on DB invalid drs entry returned expected result');
is($XML->_staff_lookup(0)->{'first'}, 'System', 'Lookup on missing drs entry returned expected result');
is($XML->_staff_lookup(1)->{'num'}, '1', 'Lookup on valid drs entry returned expected result');

sub check_xml {
  my $name = shift;
  my $tag = shift;
  my $match = shift;
  my $xml = shift;
  my $should_not_find = shift;

  if ($match =~ /\S/) {
    is($xml->{$tag}, $match, "Found expected node value for '$name' -> $tag");
  } elsif (defined $match) {
    ok(ref $xml->{$tag} eq ref {} && !keys(%{$xml->{$tag}}), "Found empty node for '$name' -> $tag");
  } elsif ($should_not_find) {
    unless(ok(!exists $xml->{$tag}, "Did not find node for '$name' -> $tag")) {
      diag("'$name', '$tag', '$match'");
      diag(Dumper($xml));
      exit;
    }
  }
}

sub cleanup {
  if ($db) {
    if ($assigned_data) {
      $db->execute("UPDATE $tbl SET medrec=?,acctnum=? WHERE ibex=?", @{$assigned_data}{'medrec','acctnum','ibex'});
    }
    $db->execute("UPDATE hst SET site=? WHERE ibex=?", $site, $list[1]->{'ibex'});

    $db->execute('DELETE FROM rx WHERE site=?', $site);
    my $match_ts = substr($timestamp, 0, 10);
    foreach my $test_patient (@all_pats, @hst_pats) {
      $db->execute("DELETE FROM trx WHERE ibex=? AND sysdate LIKE '$match_ts%'", $test_patient->{'ibex'});
      next unless $test_patient->{'acctnum'} =~ /\S/ && $test_patient->{'test_results'};
      foreach my $result_line (@results_data) {
        $db->execute("DELETE FROM $results_table WHERE ibex=? AND site=? AND account_number=? AND line_num=?", @{$test_patient}{'ibex','site','acctnum'}, $result_line->{'line_num'});
      }
      foreach(values(%allergies)) {
        $db->execute('DELETE FROM alg WHERE name=? AND site=?', $_->{'name'}, $test_patient->{'site'});
      }
    }
  }

  # Restore original charts
  foreach(@original_charts) {
    open my $chart, '>', $_->{'file'};
    print $chart @{$_->{'lines'}};
    close $chart;
  }
}

sub get_results_data {
  return (
    {
      'source' => 'RAD',
      'ordering_provider_lname' => '',
      'status' => undef,
      'segment' => 'MSH',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => undef,
      'tests_name' => undef,
      'tests_link' => undef,
      'tests_comment' => undef,
      'specimen_date' => '201108220955',
      'line_num' => '1',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => '201108220955',
      'message_type' => 'ORU',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => undef,
      'ordering_provider_lname' => undef,
      'status' => undef,
      'segment' => 'PID',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => undef,
      'tests_name' => undef,
      'tests_link' => undef,
      'tests_comment' => undef,
      'specimen_date' => '201108220955',
      'line_num' => '2',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => undef,
      'tests_date' => '201108220955',
      'message_type' => undef,
      'tests_range' => undef,
      'name' => undef,
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => undef,
    },
    {
      'source' => undef,
      'ordering_provider_lname' => undef,
      'status' => undef,
      'segment' => 'PV1',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => undef,
      'tests_name' => undef,
      'tests_link' => undef,
      'tests_comment' => undef,
      'specimen_date' => '201108220955',
      'line_num' => '3',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => undef,
      'tests_date' => '201108220955',
      'message_type' => undef,
      'tests_range' => undef,
      'name' => undef,
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => undef,
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => 'RE',
      'segment' => 'ORC',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => undef,
      'tests_name' => undef,
      'tests_link' => undef,
      'tests_comment' => undef,
      'specimen_date' => '201108220955',
      'line_num' => '4',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => '201108220955',
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '172',
      'status' => '',
      'segment' => 'OBR',
      'tests_loinc' => '',
      'tests_text' => '',
      'tests_result' => '',
      'status_description' => undef,
      'tests_name' => '',
      'tests_link' => '',
      'tests_comment' => '',
      'specimen_date' => undef,
      'line_num' => '5',
      'tests_units' => '',
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => 'X364541-2',
      'tests_date' => '201108220955',
      'message_type' => '',
      'tests_range' => '',
      'name' => $rad_test_name,
      'loinc' => undef,
      'tests_status' => '',
      'tests_flag' => '',
      'ordering_provider_fname' => 'MYERS',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '6',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'CT ABDOMEN PELVIS',
      'tests_result' => 'CT ABDOMEN PELVIS',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '7',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'HISTORY:   ABDOMINAL PAIN',
      'tests_result' => 'HISTORY:   ABDOMINAL PAIN',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '8',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'FINDINGS:',
      'tests_result' => 'FINDINGS:',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '9',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'There is enlargement of the right psoas muscle (left side of the image).',
      'tests_result' => 'There is enlargement of the right psoas muscle (left side of the image).',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '10',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'There is a septated 2.0 cm hypodense area with an enhancing margin in the medial aspect of the right',
      'tests_result' => 'There is a septated 2.0 cm hypodense area with an enhancing margin in the medial aspect of the right',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '11',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'psoas muscle (arrow).  This finding is consistent with a ',
      'tests_result' => 'psoas muscle (arrow).  This finding is consistent with a ',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '12',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'psoas abscess.  There is a small amount of edema of the adjacent retroperitoneal fat.',
      'tests_result' => 'psoas abscess.  There is a small amount of edema of the adjacent retroperitoneal fat.',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '13',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'No other abnormalities are seen.',
      'tests_result' => 'No other abnormalities are seen.',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '14',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'The appendix is filled with barium and appears normal.',
      'tests_result' => 'The appendix is filled with barium and appears normal.',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '15',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '16',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'IMPRESSION: An abscess in the medial aspect of the right psoas muscle with diffuse ',
      'tests_result' => 'IMPRESSION: An abscess in the medial aspect of the right psoas muscle with diffuse ',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '17',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'enlargement of the muscle.  The abscess is situated ',
      'tests_result' => 'enlargement of the muscle.  The abscess is situated ',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => 'TX',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '18',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'just inferior to the lower pole of the right kidney. ',
      'tests_result' => 'just inferior to the lower pole of the right kidney. ',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => 'TX',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '19',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'Status: P',
      'tests_result' => 'Status: P',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => 'TX',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '20',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => '<a href="/rmi/images/ext_link_ct.jpg" target="_blank">Click to view</a></td>',
      'tests_result' => '<a href="/rmi/images/ext_link_ct.jpg" target="_blank">Click to view</a></td>',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => 'TX',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '21',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => undef,
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '22',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => 'TX',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '23',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'Interpreted by Doogie Howser, M.D.',
      'tests_result' => 'Interpreted by Doogie Howser, M.D.',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => 'TX',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '24',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'P',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => 'Status: P',
      'tests_result' => 'Status: P',
      'status_description' => '',
      'tests_name' => 'REPORT',
      'tests_link' => 'TX',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '25',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => undef,
      'message_type' => '',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => 'LAB',
      'ordering_provider_lname' => '',
      'status' => undef,
      'segment' => 'MSH',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => undef,
      'tests_name' => undef,
      'tests_link' => undef,
      'tests_comment' => undef,
      'specimen_date' => '201108220955',
      'line_num' => '26',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => '201108220955',
      'message_type' => 'ORU',
      'tests_range' => undef,
      'name' => '',
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
    {
      'source' => undef,
      'ordering_provider_lname' => undef,
      'status' => undef,
      'segment' => 'PID',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => undef,
      'tests_name' => undef,
      'tests_link' => undef,
      'tests_comment' => undef,
      'specimen_date' => '201108220955',
      'line_num' => '27',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => undef,
      'tests_date' => '201108220955',
      'message_type' => undef,
      'tests_range' => undef,
      'name' => undef,
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => undef,
    },
    {
      'source' => undef,
      'ordering_provider_lname' => undef,
      'status' => undef,
      'segment' => 'PV1',
      'tests_loinc' => undef,
      'tests_text' => undef,
      'tests_result' => undef,
      'status_description' => undef,
      'tests_name' => undef,
      'tests_link' => undef,
      'tests_comment' => undef,
      'specimen_date' => '201108220955',
      'line_num' => '28',
      'tests_units' => undef,
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => undef,
      'tests_date' => '201108220955',
      'message_type' => undef,
      'tests_range' => undef,
      'name' => undef,
      'loinc' => undef,
      'tests_status' => undef,
      'tests_flag' => undef,
      'ordering_provider_fname' => undef,
    },
    {
      'source' => '',
      'ordering_provider_lname' => undef,
      'status' => '',
      'segment' => 'OBR',
      'tests_loinc' => '',
      'tests_text' => '',
      'tests_result' => '',
      'status_description' => 'F',
      'tests_name' => '',
      'tests_link' => '',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '29',
      'tests_units' => '',
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '17',
      'tests_date' => '201108220955',
      'message_type' => '',
      'tests_range' => '',
      'name' => $lab_test_name,
      'loinc' => undef,
      'tests_status' => '',
      'tests_flag' => '',
      'ordering_provider_fname' => undef,
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => '148',
      'tests_result' => '148',
      'status_description' => '',
      'tests_name' => 'SODIUM',
      'tests_link' => 'NM',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '30',
      'tests_units' => 'MMOL/L',
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => '201108220955',
      'message_type' => '',
      'tests_range' => '133-145',
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'F',
      'tests_flag' => 'H',
      'ordering_provider_fname' => '',
    },
    {
      'source' => '',
      'ordering_provider_lname' => '',
      'status' => '',
      'segment' => 'OBX',
      'tests_loinc' => undef,
      'tests_text' => '3.8',
      'tests_result' => '3.8',
      'status_description' => '',
      'tests_name' => 'POTASSIUM',
      'tests_link' => 'NM',
      'tests_comment' => '',
      'specimen_date' => '201108220955',
      'line_num' => '31',
      'tests_units' => 'MMOL/L',
      'observation_date' => '201108220955',
      'line_feed' => '~',
      'order_number' => '',
      'tests_date' => '201108220955',
      'message_type' => '',
      'tests_range' => '3.3-5.1',
      'name' => '',
      'loinc' => undef,
      'tests_status' => 'F',
      'tests_flag' => undef,
      'ordering_provider_fname' => '',
    },
  );
}

# TODO: Once 5l is changed, make sure it passes 5l tests.
our %default_table_data;
sub insert_data {
  my ($db, $site, $ibex, $table, $vals) = @_;

  my %inserts = %{$vals};
  $inserts{'site'} = $site;
  $inserts{'ibex'} = $ibex;

  # Figure out names of columns in the table, delete insert keys that do not
  # have column names present in the table, and use existing data to fill in
  # columns that have not had data provided.
  unless(exists $default_table_data{$table}) {
    $default_table_data{$table} = $db->select_row("SELECT TOP 1 * FROM $table");
  }

  my %table_data = %{$default_table_data{$table}};
  if (%table_data) {
    foreach(keys(%inserts)) {
      delete $inserts{$_} unless exists $table_data{$_};
    }
  }
  @table_data{keys %inserts} = values %inserts;

  delete $table_data{'num'} if $table eq 'alg';
  delete $table_data{'id'}  if $table_data{'id'};
  delete $table_data{'sysdate'} if $table eq 'trx';

  my $line = (caller())[2];
  unless(%table_data) {
    _insert_error({'data' => \%table_data, 'table' => $table, 'line' => $line, 'site' => $site, 'ibex' => $ibex, 'error' => '', 'text' => 'No test values provided to insert'});
    return 0;
  }

  my $sql = "INSERT INTO $table (" . join(',',keys(%table_data)) . ') VALUES (' . join(',', map { '?' } values(%table_data)) . ')';
  $db->execute("SET IDENTITY_INSERT $table ON") if $table eq 'rx';
  $db->execute($sql, values(%table_data));
  $db->execute("SET IDENTITY_INSERT $table OFF") if $table eq 'rx';
  my $err = $db->error();

  # Don't care about duplicate errors - because that implies we have the necessary data already
  if ($err && $err !~ /insert duplicate/i) {
    _insert_error({'data' => \%table_data, 'table' => $table, 'line' => $line, 'site' => $site, 'ibex' => $ibex, 'error' => $err});
    return 0;
  }

  return 1;
}

sub _insert_error {
  my $params = shift;

  my $text = $params->{'text'} ||
             "Could not insert test data into ibex.." . $params->{'table'} .
             " for patient " . $params->{'ibex'} . " on site " . $params->{'site'};

  diag("Test data error encountered!");
  diag("  $text");
  diag("  Error: " . $params->{'error'}) if $params->{'error'};
  diag("  Called from line " . $params->{'line'});
  diag("  Data:\n" . Dumper($params->{'data'})) if %{$params->{'data'}};

  return;
}

__DATA__
20070104093844:658:|1|TRIAGE|ADMISSION|^sURGENCY:^TRIAGEHEADER6=Urgent&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=Holding
20070104093844:658:|1|TRIAGE|PATIENT|^sNAME:=Med Reconciliation&^sLANGUAGE:=English
20070104093844:658:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20070104093845
20070104093844:658|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20070104093900:658::::::::3014|216|CURRENT MEDICATIONS|Aspirin|^c=10 mg Oral 1 to 2 times a day.
20070104094000:658::::::::3015|216|CURRENT MEDICATIONS|Ephedrine Sulfate|^c=50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.
20070104094100:658::::::::3016|216|CURRENT MEDICATIONS|Lac-Dose|^c=5 mg Oral 4 times a day (after meals and at bedtim.
20070104094200:658::::::::3017|216|CURRENT MEDICATIONS|Topical Rubbing Alcahol|
20070104094300:658::::::::3018|216|CURRENT MEDICATIONS|Coricidin|^c=1 LOZ Oral 2 to 4 times a day.
20070104094417:658|-1|||6
20070104094417:658::::::::3016|216|CURRENT MEDICATIONS|Lac-Dose|^c=5 mg Oral 4 times a day (after meals and at bedtim. stopped taking
20070104094447:658|-1|||9
20070104094447:658::::::::3016|216|CURRENT MEDICATIONS|Lac-Dose|^c=5 mg Oral 4 times a day (after meals and at bedtim. needs to refill
20070104094636:658::::::::3018|218|MEDICATION RECONCILIATION|Coricidin - Stop taking this medication|^m=STOP&^c=1 LOZ Oral 2 to 4 times a day
20070104094636:658::::::::3015|218|MEDICATION RECONCILIATION|Ephedrine Sulfate - Change the frequency|^m=CHANGES&^c=50 mg Oral 2 times a day (with meals), Last Taken: Breakfast
20070104094636:658::::::::3016|218|MEDICATION RECONCILIATION|Lac-Dose - Continue as prescribed|^m=CONT&^c=Refill ASAP<LF>5 mg Oral 4 times a day (after meals and at bedtim
20070104094636:658::::::::3017|218|MEDICATION RECONCILIATION|Topical Rubbing Alcahol|^m= &^U=(No Reconciliation Information)
20070104094636:658::::::::3014|218|MEDICATION RECONCILIATION|Aspirin - Continue as prescribed|^m=CONT&^c=10 mg Oral 1 to 2 times a day
20070104094636:658|218|MEDICATION RECONCILIATION|ADDITIONAL NOTES|^c=Nothing unusual&^d=Reviewed with Primary Care Physician
20070104094756:658|19|ALLERGY||^C=nuts, Tigan
20070104094951:948:620|210|MEDICATION SERVICE|Proventil|^s=Order: Proventil : 1 puff(s) : Nebulizer<LF>Notes: Note <LF>Ordered: Thu Jan 04 2007 09:49<LF>Ordered by: Joe Doctor<LF>Entered by: Joseph Toth Thu Jan 04 2007 09:49
20070104094951:948:620:|210|MEDICATION SERVICE|Proventil|^s=Order: Proventil : 1 puff(s) : Nebulizer<LF>Notes: Note <LF>Ordered: Thu Jan 04 2007 09:49<LF>Ordered by: Joe Doctor<LF>Entered by: Joseph Toth Thu Jan 04 2007 09:49 <LF>Documented as given by: Joseph Toth Thu Jan 04 2007 09:50 <LF>Patient, Medication, Dose, Route and Time verified prior to administration.<LF>With oxygen
20070104095026:658|-1|||18
20070104095120:658:1563|15|PRESCRIPTION|Dynabac|^s=Enteric Coated Tablet : 250 mg : Oral=Quantity: ***1*** Unit: 1 mg Route: Oral Schedule: once (at bedtime) Dispense: ***10***
20070104095327:658|19|ALLERGY||^C=Lovenox - Questionable
20070104095714:658|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>PRESCRIPTIONS<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR>Ephedrine Sulfate<BR>50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR>Aspirin<BR>10 mg Oral 1 to 2 times a day.<BR>Lac-Dose<BR>5 mg Oral 4 times a day (after meals and at bedtim.<BR>Refill ASAP<BR><BR>STOP TAKING THIS MEDICATION<BR>Coricidin<BR>1 LOZ Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070104095737:658|5|ADMIN|CHART VIEW|
20070104095849:658|5|ADMIN|CHART VIEW|
20070104100151:658|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>PRESCRIPTIONS<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR>Ephedrine Sulfate<BR>50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR>Aspirin<BR>10 mg Oral 1 to 2 times a day.<BR>Lac-Dose<BR>5 mg Oral 4 times a day (after meals and at bedtim.<BR>Refill ASAP<BR><BR>STOP TAKING THIS MEDICATION<BR>Coricidin<BR>1 LOZ Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070104100152:658|-1|||22
20070104100218:658|5|ADMIN|CHART VIEW|
20070104101229:658|5|ADMIN|CHART VIEW|
20070104101303:658|5|ADMIN|CHART VIEW|
20070104112110:658|5|ADMIN|CHART VIEW|
20070104112421:658|5|ADMIN|CHART VIEW|
20070104112500:658|5|ADMIN|CHART VIEW|
20070104112615:658|5|ADMIN|CHART VIEW|
20070104112615:658|5|ADMIN|CHART VIEW|
20070104113110:658|5|ADMIN|CHART VIEW|
20070104113328:658::::::::3017|218|MEDICATION RECONCILIATION|Topical Rubbing Alcahol|^m= &^U=(No Reconciliation Information)
20070104113328:658|-1|||14
20070104115439:658|17|INSTRUCTION|DISCHARGE|^s= ABDOMINAL PAIN
20070104115439:658|-1|||25
20070104130332:839|5|ADMIN|CHART VIEW|
20070104131132:688|5|ADMIN|CHART VIEW|
20070104145230:839|5|ADMIN|CHART VIEW|
20070104145322:839|5|ADMIN|CHART VIEW|
20070104145447:839|17|INSTRUCTION|DISCHARGE|^s= ASCITES (ABDOMINAL FLUID)
20070104145447:839|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>MEDICAL INSTRUCTIONS<BR><BR>ASCITES (ABDOMINAL FLUID)<BR>You have been diagnosed with ascites.<BR><BR>Ascites is a build-up of fluid made by the liver that collects in the abdominal cavity.  <BR><BR>Your ascites is chronic (from an ongoing problem).  It is essential that you follow up with your doctor so that your medication can be adjusted or so your doctor can make arrangements to have the fluid drained.<BR><BR>YOU SHOULD RETURN TO THE EMERGENCY DEPARTMENT IMMEDIATELY IF ANY OF THE FOLLOWING OCCUR:<BR><BR>- Fever (temperature of over 100.5 F) or shaking chills.<BR><BR>- Vomiting.<BR><BR>- Abdominal pain.<BR><BR>- Difficulty breathing.<BR><BR><BR>PRESCRIPTIONS<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING MEDICAL INSTRUCTIONS WERE GIVEN<BR>ASCITES (ABDOMINAL FLUID)<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR>Ephedrine Sulfate<BR>Change the frequency<BR>50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR>Aspirin<BR>Continue as prescribed<BR>10 mg Oral 1 to 2 times a day.<BR>Lac-Dose<BR>Continue as prescribed<BR>5 mg Oral 4 times a day (after meals and at bedtim.<BR>Refill ASAP<BR><BR>STOP TAKING THIS MEDICATION<BR>Coricidin<BR>Stop taking this medication<BR>1 LOZ Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070104145447:839|-1|||36
20070104145504:839|5|ADMIN|CHART VIEW|
20070104145611:839|5|ADMIN|CHART VIEW|
20070104145633:839|7|ADMIN|CHART PRINT|
20070104145633:839|7|ADMIN|CHART PRINT|
20070104145641:839|5|ADMIN|CHART VIEW|
20070104145754:839|17|INSTRUCTION|DISCHARGE|^s= ASCITES (ABDOMINAL FLUID)
20070104145754:839|17|INSTRUCTION|SPECIAL|^s=test
20070104145754:839|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>SPECIAL INSTRUCTIONS<BR>test<BR><BR><BR>MEDICAL INSTRUCTIONS<BR><BR>ASCITES (ABDOMINAL FLUID)<BR>You have been diagnosed with ascites.<BR><BR>Ascites is a build-up of fluid made by the liver that collects in the abdominal cavity.  <BR><BR>Your ascites is chronic (from an ongoing problem).  It is essential that you follow up with your doctor so that your medication can be adjusted or so your doctor can make arrangements to have the fluid drained.<BR><BR>YOU SHOULD RETURN TO THE EMERGENCY DEPARTMENT IMMEDIATELY IF ANY OF THE FOLLOWING OCCUR:<BR><BR>- Fever (temperature of over 100.5 F) or shaking chills.<BR><BR>- Vomiting.<BR><BR>- Abdominal pain.<BR><BR>- Difficulty breathing.<BR><BR><BR>PRESCRIPTIONS<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING SPECIAL INSTRUCTIONS WERE GIVEN<BR>test<BR><BR><BR>THE FOLLOWING MEDICAL INSTRUCTIONS WERE GIVEN<BR>ASCITES (ABDOMINAL FLUID)<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR>Ephedrine Sulfate<BR>Change the frequency<BR>50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR>Aspirin<BR>Continue as prescribed<BR>10 mg Oral 1 to 2 times a day.<BR>Lac-Dose<BR>Continue as prescribed<BR>5 mg Oral 4 times a day (after meals and at bedtim.<BR>Refill ASAP<BR><BR>STOP TAKING THIS MEDICATION<BR>Coricidin<BR>Stop taking this medication<BR>1 LOZ Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070104145755:839|-1|||41
20070104145755:839|-1|||42
20070104145844:839|5|ADMIN|CHART VIEW|
20070105094459:878:87278|210|MEDICATION SERVICE|Aspirin|^s=Order: Aspirin : 325 mg : Oral<LF>Ordered: Fri Jan 05 2007 09:44<LF>Ordered by: KHALED M ABDELHAMID MD<LF>Entered by: Tereza Garcia Fri Jan 05 2007 09:44
20070105094459:878:87278:|210|MEDICATION SERVICE|Aspirin|^s=Order: Aspirin : 325 mg : Oral<LF>Ordered: Fri Jan 05 2007 09:44<LF>Ordered by: KHALED M ABDELHAMID MD<LF>Entered by: Tereza Garcia Fri Jan 05 2007 09:44 <LF>Documented as given by: Tereza Garcia Fri Jan 05 2007 09:45 <LF>Patient, Medication, Dose, Route and Time verified prior to administration.
20070105094512:839|-1|||52
20070105094517:995|9|ADMIN|PATIENT DATA CHANGE|^s=  Attending changed from (none) to Ray Rarey (Phys)
20070105094741:839:87145|15|PRESCRIPTION|Albuterol Sulfate|^s=Aerosol : 90 Mcg/Inh : Inhalation=Quantity: ***2*** Unit: puff Route: Inhalation Schedule: every 4 hours Dispense: ***1***
20070108104217:995|9|ADMIN|PATIENT DATA CHANGE|^s=  Primary Nurse changed from (none) to Robert Hilgart Rn
20070109114418:658|5|ADMIN|CHART VIEW|
20070109114908:1256:439905|210|MEDICATION SERVICE|Alinia|^s=Order: Alinia : 100 mg/5 ml : Intervenous<LF>Repeat: 3<LF>Ordered: Tue Jan 09 2007 11:49<LF>Ordered by: Joe Toth, MD<LF>Entered by: Joseph Toth Tue Jan 09 2007 11:49
20070109114934:1256:440283|210|MEDICATION SERVICE|Protostat|^s=Order: Protostat : 1 : Intravenous<LF>Repeat: 11<LF>Ordered: Tue Jan 09 2007 11:49<LF>Ordered by: Joe Toth, MD<LF>Entered by: Joseph Toth Tue Jan 09 2007 11:49
20070109114908:1256:439905:::::20070109114955:658|210|MEDICATION SERVICE|(CANCELLED) Alinia|^s=Order: Alinia : 100 mg/5 ml : Intervenous<LF>Repeat: 3<LF>Ordered: Tue Jan 09 2007 11:49<LF>Ordered by: Joe Toth, MD<LF>Entered by: Joseph Toth Tue Jan 09 2007 11:49 <LF>Cancelled by: Joseph Toth. Tue Jan 09 2007 11:49<LF>&^U=Cancel reason: Symptoms resolved
20070109114955:658|-1|||58
20070109115124:1256|5|ADMIN|CHART VIEW|
20070109115148:1256|5|ADMIN|CHART VIEW|
20070109115148:1256|5|ADMIN|CHART VIEW|
20070109115148:1256|5|ADMIN|CHART VIEW|
20070109115238:1256|5|ADMIN|CHART VIEW|
20070109115250:1256|5|ADMIN|CHART VIEW|
20070109115250:1256|5|ADMIN|CHART VIEW|
20070109115250:1256|5|ADMIN|CHART VIEW|
20070109115514:1256|5|ADMIN|CHART VIEW|
20070109115520:1256|5|ADMIN|CHART VIEW|
20070109115520:1256|5|ADMIN|CHART VIEW|
20070109115520:1256|5|ADMIN|CHART VIEW|
20070109115723:1256|5|ADMIN|CHART VIEW|
20070109115742:1256|5|ADMIN|CHART VIEW|
20070109115742:1256|5|ADMIN|CHART VIEW|
20070109115742:1256|5|ADMIN|CHART VIEW|
20070109115810:1256|5|ADMIN|CHART VIEW|
20070109120023:1256|5|ADMIN|CHART VIEW|
20070109120031:1256|5|ADMIN|CHART VIEW|
20070109120031:1256|5|ADMIN|CHART VIEW|
20070109120031:1256|5|ADMIN|CHART VIEW|
20070109120417:1256|7|ADMIN|CHART PRINT|
20070109120645:1256|5|ADMIN|CHART VIEW|
20070109120703:1256|5|ADMIN|CHART VIEW|
20070109120744:1256|5|ADMIN|CHART VIEW|
20070109120753:1256|7|ADMIN|CHART PRINT|
20070109120826:1256|7|ADMIN|CHART PRINT|
20070109120856:1256|7|ADMIN|CHART PRINT|
20070109121030:1256|5|ADMIN|CHART VIEW|
20070109121036:1256|7|ADMIN|CHART PRINT|
20070109121036:1256|7|ADMIN|CHART PRINT|
20070109121036:1256|7|ADMIN|CHART PRINT|
20070109121326:1256|5|ADMIN|CHART VIEW|
20070109121330:1256|5|ADMIN|CHART VIEW|
20070109121330:1256|5|ADMIN|CHART VIEW|
20070109121330:1256|5|ADMIN|CHART VIEW|
20070109121643:1256|5|ADMIN|CHART VIEW|
20070109121650:1256|5|ADMIN|CHART VIEW|
20070109121650:1256|5|ADMIN|CHART VIEW|
20070109121650:1256|5|ADMIN|CHART VIEW|
20070109121751:1256|5|ADMIN|CHART VIEW|
20070109121757:1256|5|ADMIN|CHART VIEW|
20070109121757:1256|5|ADMIN|CHART VIEW|
20070109121757:1256|5|ADMIN|CHART VIEW|
20070131162502:995|5|ADMIN|CHART VIEW|
20070131162521:995:2357319&:::::::::|211|CALL BACK|CALL BACK|^SStatus:=Open&^SReason:=Routine
20070131162521:995::::::::::|211|CALL BACK|FOLLOW UP|^D=Patient improving&^D=Patient asymptomatic
20070202152853:93|17|INSTRUCTION|SPECIAL|^s=test
20070202152853:93|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR>Attending Physician/Resident(s)<BR>- Rarey (Phys), Ray<BR>Primary Nurse(s)<BR>- Hilgart Rn, Robert<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>SPECIAL INSTRUCTIONS<BR>test<BR><BR><BR>PRESCRIPTIONS<BR><BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR><BR>Albuterol Sulfate : Aerosol : 90 Mcg/Inh : Inhalation<BR>Dispense: 1, Quantity: 2, Schedule: every 4 hours<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>Header<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR>Attending Physician/Resident(s)<BR>- Rarey (Phys), Ray<BR>Attending Nurse(s)<BR>- Hilgart Rn, Robert<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING SPECIAL INSTRUCTIONS WERE GIVEN<BR>test<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR><BR>Albuterol Sulfate : Aerosol : 90 Mcg/Inh : Inhalation<BR>Dispense: 1, Quantity: 2, Schedule: every 4 hours<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR>Header<BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>KNOWN ALLERGIES<BR>Lovenox - Questionable<BR>nuts<BR>Tigan<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Aspirin  325 milligram(s) Oral<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR><BR>Ephedrine Sulfate<BR>Change the frequency<BR>50 milligram(s) Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR><BR>Aspirin<BR>Continue as prescribed<BR>10 milligram(s) Oral 1 to 2 times a day.<BR><BR>Lac-Dose<BR>Continue as prescribed<BR>5 milligram(s) Oral 4 times a day (after meals and at bedtim. needs to refill.<BR>Refill ASAP.<BR><BR>STOP TAKING THIS MEDICATION<BR><BR>Coricidin<BR>Stop taking this medication<BR>1 lozenge Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR><BR>Albuterol Sulfate<BR>1 x 90 Mcg/Inh, Inhalation, every 4 hours<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070202152854:93|-1|||48
20070202152854:93|-1|||49
20070202152854:93|-1|||50
20070202152910:93|5|ADMIN|CHART VIEW|
20070202152921:93|5|ADMIN|CHART VIEW|
20070202153023:93|5|ADMIN|CHART VIEW|
20070208150731:93|5|ADMIN|CHART VIEW|
20070208150814:93|5|ADMIN|CHART VIEW|
20070208150842:93|5|ADMIN|CHART VIEW|
200702121051:93|9|ADMIN|PATIENT DATA CHANGE|^s=Primary nurse changed from Hilgart Rn Robert to Ahlborn Cathy
20070212105339:93|9|ADMIN|PATIENT DATA CHANGE|^s=Gender: Unknown
20070212105413:93|9|ADMIN|PATIENT DATA CHANGE|^s=Admitting Doctor: Teset Admit&^s=Referring Doctor: Test Refer&^s=Family Doctor: Test Family
20070212105536:93|9|ADMIN|PATIENT DATA CHANGE|^s=Withdraw Consent: Y&^s=Domestic Violence 1: number four&^s=Changed 1: number eleven&^s=Custom Code 3: number eight&^s=customized 45: number eighteen&^s=New115: red5&^s=customized 65: Jacket&^s=testing color5: Test 1&^s=Tetanus in last 5: No tetanus in 5 yrs.
20070212105839:93|16|DISPOSITION|PATIENT|^s=Disposition:     Home&^s=Condition: Guarded
20070222150843:995|16|DISPOSITION|PATIENT|^s=Complaint: Back Pain&^s=Remove from ER
20070222150844:995|7|ADMIN|CHART PRINT|
20070222150844:995|7|ADMIN|CHART PRINT|
20070921134150:1|5|ADMIN|CHART VIEW|^C=XML view
20070921134153:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20090417113343:1|5|ADMIN|CHART VIEW|^C=XML view
20100721094526:1|5|ADMIN|CHART VIEW|^C=XML view
20100722083150:1|5|ADMIN|CHART VIEW|^C=XML view