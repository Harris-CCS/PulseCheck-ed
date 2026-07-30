# Automated tests for IBEX::FinalDiagnosis
#
# R. Rarey 03/24/09

use strict;
use Test::More 'no_plan';
use Test::Exception;
use TestMethods;

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::FinalDiagnosis');
use_ok('IBEX::HTML::TEMPLATE');
use_ok('IBEX::Permission');
use_ok('IBEX::Time');
use_ok('IBEX::Utils');
use_ok('Data::Dumper');
require_ok('lib34.ibx');

my $DB = IBEX::DB->create();
my $SITE = get_test_site();
my $trxdate = IBEX::Time::timestamp_no_seconds();
my $trxname = 'IBEX_FinalDiagnosis Test';

# Create test patients
my $pat_ibex = IBEX::Time::timestamp();
my $hst_ibex = substr(IBEX::Time::subtract_days(10), 0, 8) . '115959';

my $test_pat = get_test_patient({'ibex' => $pat_ibex, 'site' => $SITE})->get_all_fields();
my $test_hst = get_test_patient({'ibex' => $hst_ibex, 'site' => $SITE}, 1)->get_all_fields();

my $pat_EMR = IBEX::EMR->new($SITE, $pat_ibex, {'for_writing' => 1});
my $hst_EMR = IBEX::EMR->new($SITE, $hst_ibex, {'for_writing' => 1});
my $pat_chart_file = $pat_EMR->{'emr_file'}; #IBEX::CHART::get_chart_file($SITE, $pat_ibex);
my $hst_chart_file = $hst_EMR->{'emr_file'}; #IBEX::CHART::get_chart_file($SITE, $hst_ibex);

foreach my $chart ($pat_chart_file, $hst_chart_file) {
  next if (-e $chart);
  my $dir = $chart;
  $dir =~ s/\d{14}\.txt$//;
  IBEX::Utils::create_directory($dir);
  
  open my $c, '>', $chart;
  close $c;
}

# Get org information
my $org = $DB->select_row("SELECT * FROM org WHERE site=$SITE");

# Get user information
my $drs = $DB->select_row('SELECT * FROM drs WHERE num=?', get_test_user($SITE));
our $USER = $IBEX::AUTH::USER = $drs->{'num'};
$IBEX::AUTH::MasterPage->user($USER);

# Start off with Exclude permission for Final Diagnosis
substr($drs->{'grid'}, 70, 0, 'X');

chdir('..');

my $template = IBEX::HTML::TEMPLATE::create('IBEX_FinalDiagnosis.tmpl');

my $fd_pat = IBEX::FinalDiagnosis->new('db'=>$DB, 'pat'=>$test_pat, 'org'=>$org, 'drs'=>$drs);
my $fd_hst = IBEX::FinalDiagnosis->new({'pat'=>$test_hst, 'org'=>$org, 'drs'=>$drs});
is(ref $fd_pat, 'IBEX::FinalDiagnosis', 'Created new IBEX::FinalDiagnosis object with current patient');
is(ref $fd_pat, 'IBEX::FinalDiagnosis', 'Created new IBEX::FinalDiagnosis object with archive patient');

$template->param( $fd_pat->setup_fd_template() );
#IBEX::FinalDiagnosis::setup_fd_template($GRID, $template);
my $res = Dumper($template->{'param_map'}->{'write_mode'});
unlike($res, qr/\$\w+\s+=\s+1/, "Write mode flag not set on template from IBEX::Permission object");

my $res = Dumper($template->{'param_map'}->{'search_entry'});
my $element_id = $fd_pat->get_element_id(IBEX::FinalDiagnosis::PRIMARY());
like($res, qr/"$element_id"/, "Primary diagnosis search appears to exist in tmpl var");
$element_id .= '_code';
like($res, qr/"$element_id"/, "Primary diagnosis code field appears to exist in tmpl var");
$element_id .= '_system';
like($res, qr/"$element_id"/, "Primary diagnosis code system field appears to exist in tmpl var");

foreach(1..4) {
  my $element_id = $fd_pat->get_element_id(IBEX::FinalDiagnosis::ADDITIONAL(),$_);
  like($res, qr/"$element_id"/, "Additional diagnosis $_ search appears to exist in tmpl var");
  $element_id .= '_code';
  like($res, qr/"$element_id"/, "Additional diagnosis $_ code field appears to exist in tmpl var");
  $element_id .= '_system';
  like($res, qr/"$element_id"/, "Additional diagnosis $_ code system field appears to exist in tmpl var");
}

my $param_hash = $fd_pat->setup_fd_template();
isnt($param_hash->{'write_mode'}, 1, "Write mode flag not set on param hash from IBEX::Permission object");

$param_hash = {};

# Change to write permission for Final Diagnosis
substr($drs->{'grid'}, 70, 0, 'W');
$fd_pat->drs($drs);

my $param_hash = $fd_pat->setup_fd_template();
is($param_hash->{'write_mode'}, 1, "Write mode flag set");

my $res = Dumper($param_hash->{'search_entry'});
my $element_id = $fd_pat->get_element_id(IBEX::FinalDiagnosis::PRIMARY());
like($res, qr/"$element_id"/, "Primary diagnosis search appears to exist in param hash");
$element_id .= '_code';
like($res, qr/"$element_id"/, "Primary diagnosis code field appears to exist in param hash");
$element_id .= '_system';
like($res, qr/"$element_id"/, "Primary diagnosis code system field appears to exist in param hash");

foreach(1..4) {
  my $element_id = $fd_pat->get_element_id(IBEX::FinalDiagnosis::ADDITIONAL(),$_);
  like($res, qr/"$element_id"/, "Additional diagnosis $_ search appears to exist in tmpl var");
  $element_id .= '_code';
  like($res, qr/"$element_id"/, "Additional diagnosis $_ code field appears to exist in tmpl var");
  $element_id .= '_system';
  like($res, qr/"$element_id"/, "Additional diagnosis $_ code system field appears to exist in tmpl var");
}

# Remove all final diagnoses currently associated with this patient
$DB->execute("DELETE FROM trx WHERE type='Q' AND service IN(200,201,203) AND ibex IN('$test_pat->{ibex}', '$test_hst->{ibex}')");

# Give this patient some known final diagnoses.
$fd_pat->_fd_trx({'type'=>200, 'description' => "$trxname 200"});
$fd_pat->_fd_trx({'type'=>201, 'description' => "$trxname 201"});
$fd_pat->_fd_trx({'type'=>203, 'description' => "$trxname 203"});

my $param_hash = $fd_pat->setup_fd_template();

my $res = Dumper($param_hash);
like($res, qr/$trxname 200/, "Found final diagnosis in param hash");
like($res, qr/$trxname 201/, "Found final diagnosis in param hash");
like($res, qr/$trxname 203/, "Found final diagnosis in param hash");

# Add another 203.  It should not show up in the results.
$fd_pat->_fd_trx({'type'=>203, 'description' => "$trxname 203"});
my $param_hash = $fd_pat->setup_fd_template();
my $res = Dumper($param_hash);
my $count;
$count++ while ($res =~ /$trxname 203/gm);
ok($count == 1, "Only found one instance of repeated FD 203 in output");

# Add another 203 that matches the name and alienkey for 201.  We should still only
# see one "$trxname 201"
$fd_pat->_fd_trx({'type'=>203, 'description' => "$trxname 201"});
my $param_hash = $fd_pat->setup_fd_template();
my $res = Dumper($param_hash);
my $count;
$count++ while ($res =~ /$trxname 201/gm);
ok($count == 1, "Only found one instance of repeated FD 201 in output");

# Remove the first 203 and repeat the last test to test duplicate removal in a
# different way.
$DB->execute("DELETE FROM trx WHERE site=$SITE AND type='Q' AND service='203' AND trxname='$trxname 203'");
my $param_hash = $fd_pat->setup_fd_template();
my $res = Dumper($param_hash);
my $count;
$count++ while ($res =~ /$trxname 201/gm);
ok($count == 1, "Only found one instance of repeated FD 201 in output");

# Add a few more 200s with the same name/alienkey as a 201 that already
# exists.  Make sure they are skipped.
$fd_pat->_fd_trx({'type'=>201, 'description' => "$trxname 201"});
$fd_pat->_fd_trx({'type'=>200, 'description' => "$trxname 203"});

# Add a duplicate 200.  Should not show up in the results.
$fd_pat->_fd_trx({'type'=>200, 'description' => "$trxname 201"});
$fd_pat->_fd_trx({'type'=>201, 'description' => "$trxname 201"});

my $param_hash = $fd_pat->setup_fd_template();
my $res = Dumper($param_hash);
my $count;
$count++ while ($res =~ /$trxname 203/gm);
ok($count == 1, "Only found one instance of repeated FD 203 in output");

my %count;
foreach(@{$param_hash->{'additional_diagnoses'}}, $param_hash->{'prime_diag'}) {
  my $name = ref $_ ? $_->{'diagnosis_name'} : $_;
  my $value = ref $_ ? $_->{'diagnosis_value'} : $_;
  $count{$name}++;
  ok(($name =~ /\S/ && $value =~ /\S/), "Got correct, non-blank FD values in param hash");
}
foreach(keys(%count)) {
  ok($count{$_} == 1, "Did not record a duplicate FD");
}
ok(keys(%count) == 3, "Recorded all 3 expected FDs");

# Test get_diagnoses
my $diagnoses = $fd_pat->get_diagnoses('losecs'=>1);

foreach my $diagnosis (@{$diagnoses}) {
  ok((grep { $diagnosis->{'description'} eq $_ } keys %count), "Proper return value from get_diagnoses");
}

is($diagnoses->[0]->{'description'}, "$trxname 201", "Returned correct primary diagnosis name");
is($diagnoses->[0]->{'code'}, '', "Failed over to blank for alienkey in primary diagnosis code");

$DB->execute("DELETE FROM trx WHERE site=$SITE and type='Q' AND service='201' AND name='$trxname 201'");
$fd_pat->_fd_trx({'type'=>201, 'description' => "$trxname 201", 'code'=>'1000'});
$diagnoses = $fd_pat->get_diagnoses('losecs'=>1);
is($diagnoses->[0]->{'description'}, "$trxname 201", "Still have correct primary diagnosis name");
is($diagnoses->[0]->{'code'}, 1000, "Got correct primary diagnosis code (alienkey)");

# Test create_fd_chart_string

# Empty primary name fails over to "None"
my $return_string = join('&', map { $_->get_text() } @{$fd_pat->create_fd_chart_string([])});
is($return_string, '^UPRIMARY:=None', "Created correct chart line for empty FD");

# Provided primary name writes correctly
$return_string = join('&', map { $_->get_text() } @{$fd_pat->create_fd_chart_string([{'type'=>201,'description'=>'Blah'}])});
is($return_string, '^UPRIMARY:=Blah', "Created correct chart line for provided FD");

# Sending nothing calls get_diagnoses and uses those values
$return_string = join('&', map { $_->get_text() } @{$fd_pat->create_fd_chart_string()});
is($return_string, '^UPRIMARY:=IBEX_FinalDiagnosis Test 201&^UADDITIONAL:=IBEX_FinalDiagnosis Test 200, IBEX_FinalDiagnosis Test 201, IBEX_FinalDiagnosis Test 203', "Created correct chart line without providing FDs");

# Test _write_fd_to_chart
my @current_pat_lines = get_chart_lines($pat_chart_file);
my @current_hst_lines = get_chart_lines($hst_chart_file);

# Send an FD and request that the file be closed when finished.
my $ret = $fd_pat->write_fd_to_chart([{'type'=>201,'description'=>'Blah'}]);

# Make sure the expected line wrote to the file.
my $last_line = get_last_line($pat_chart_file);
like($last_line, qr/^\d{14}:$USER.*\|18\|DIAGNOSIS\|FINAL\|\^UPRIMARY:=Blah/, "Found expected line written to chart file");


# Send an FD and request that the file handle be returned when finished.
my $ret = $fd_pat->write_fd_to_chart([{'type'=>201,'description'=>'Boo!'}]);

# Make sure the expected line wrote to the file.
my $last_line = get_last_line($pat_chart_file);
like($last_line, qr/^\d{14}:$USER.*\|18\|DIAGNOSIS\|FINAL\|\^UPRIMARY:=Boo!/, "Found expected line written to chart file");

# Save diagnoses to the chart

my @diagnoses;
while (my $res = $DB->select_rows("SELECT alienkey as code, service as type,name as description,losecs from trx WHERE status='A' and ibex=$test_pat->{'ibex'} AND type='Q' AND service IN('200','201','203')")) {
  if ($res->{'type'} == 201) {
    unshift @diagnoses, $res;
  } else {
    push @diagnoses, $res;
  }
}
$diagnoses[-1]->{'code'} = '99.1';

my $primary = $diagnoses[0];
my %start_primary = %{$primary};

# Expected success
ok($ret = $fd_pat->save_diagnoses(\@diagnoses), 'save_diagnoses returns successful');

$last_line = get_last_line($pat_chart_file);
like($last_line, qr/^\d{14}:$USER.*\|18\|DIAGNOSIS\|FINAL\|\^UPRIMARY:=$primary->{'description'}/, "Found expected line written to chart file");

$primary->{'code'} = '100';
delete $primary->{'losecs'};
ok($ret = $fd_pat->save_diagnoses(\@diagnoses), 'save_diagnoses returns successful');
$last_line = get_last_line($pat_chart_file);
like($last_line, qr/^\d{14}:$USER.*\|18\|DIAGNOSIS\|FINAL\|\^UPRIMARY:=$primary->{'description'}/, "Found expected line written to chart file");
my $res = $DB->select_row("SELECT alienkey FROM trx WHERE status='A' AND ibex='$test_pat->{ibex}' AND service=201 and type='Q'");

is($res->{'alienkey'}, $primary->{'code'}, 'trx.alienkey was set correctly');

my @trx;
while(my $res = $DB->select_rows("SELECT name,service,status,alienkey,losecs FROM trx WHERE type='Q' AND service IN('200','201','203') AND ibex='$test_pat->{ibex}'")) {
  push(@trx, $res);
}
ok($fd_pat->remove_diagnosis($primary), 'Remove primary diagnosis');
$last_line = get_last_line($pat_chart_file);
unless(like($last_line, qr/^\d{14}:$USER.*\|18\|DIAGNOSIS\|FINAL\|\Q^UPRIMARY:=None&^UADDITIONAL:=/, "Found expected line written to chart file")) {
  diag("TRX entries before call to save_diagnoses():");
  diag(Dumper(\@trx));
  diag("\nSent to save_diagnoses():");
  diag(Dumper(\@diagnoses));
}

$DB->execute("UPDATE trx SET service=201 WHERE ibex='$test_pat->{ibex}' AND type='Q' AND service=200 AND status='A'");

$primary->{'losecs'} = '';
my $ret = $fd_pat->save_diagnoses(\@diagnoses);
$last_line = get_last_line($pat_chart_file);
like($last_line, qr/^\d{14}:$USER.*\|18\|DIAGNOSIS\|FINAL\|\^UPRIMARY:=$primary->{'description'}/, "Found expected line written to chart file");

# Repeat without a DB - should allocate automatically
# TODO: Bug in IBEX::FinalDiagnosis.  When it allocates internally, it needs
# to set the 'db' attribute on the object with the new db handle.
#$fd_pat->{'db'} = undef;
#$ret = $fd_pat->save_diagnoses($primary, \@additional);

# Rewrite the chart with its old contents
open my $f, '>', $pat_chart_file;
print $f @current_pat_lines, "\n";
close $f;

# Now test the hst patient
$DB->execute("UPDATE hst SET diagnosis='' WHERE ibex='$test_hst->{ibex}' AND site=$SITE");
$primary = \%start_primary;
$ret = $fd_hst->save_diagnoses(\@diagnoses);
$last_line = get_last_line($hst_chart_file);
like($last_line, qr/^\d{14}:$USER.*\|18\|DIAGNOSIS\|FINAL\|\^UPRIMARY:=$primary->{'description'}/, "Found expected line written to chart file for hst patient");
my $diag = $DB->select_row("SELECT diagnosis FROM hst WHERE ibex='$test_hst->{ibex}' AND site=$SITE")->{'diagnosis'};
is($diag, $primary->{'description'}, 'Diagnosis was set in hst');

$DB->execute("UPDATE hst SET diagnosis='' WHERE ibex='$test_hst->{ibex}' AND site=$SITE");
$primary = shift @{$fd_hst->get_diagnoses()};
ok($fd_hst->remove_diagnosis($primary), 'remove primary diagnosis');
$last_line = get_last_line($hst_chart_file);
like($last_line, qr/^\d{14}:$USER.*\|18\|DIAGNOSIS\|FINAL\|\^UPRIMARY:=None/, "Found expected line written to chart file for hst patient");
$diag = $DB->select_row("SELECT diagnosis FROM hst WHERE ibex='$test_hst->{ibex}' AND site=$SITE")->{'diagnosis'};
ok($diag !~ /\S/, 'Diagnosis was not set in hst');

sub cleanup {
  if ($DB) {
    # Delete the final diagnoses we added.
    $DB->execute("DELETE FROM trx WHERE site=$SITE AND type='Q' AND service IN(200,201,203) AND name LIKE '$trxname%'");  
  }
  
  # Rewrite the charts with their old content
  if (@current_pat_lines) {
    open my $cf, '>', $pat_chart_file;
    print $cf @current_pat_lines;
    close $cf;
  }
  unlink $pat_chart_file unless -s $pat_chart_file;
  
  if (@current_hst_lines) {
    open my $cf, '>', $hst_chart_file;
    print $cf @current_hst_lines;
    close $cf;  
  }
  unlink $hst_chart_file unless -s $hst_chart_file;
}

sub get_chart_lines {
  my $chart_file = shift;
  
  open my $f, '<', $chart_file;
  my @lines = <$f>;
  close $f;

  return @lines;
}

sub get_last_line {
  my $chart_file = shift;
  
  my @lines = get_chart_lines($chart_file);

  return $lines[-1];
}
