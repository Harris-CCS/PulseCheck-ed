use strict;
use Test::More 'no_plan';
use TestMethods;
use_ok('IBEX::Time');
use_ok('IBEX::DB');
use_ok('Test::WWW::Mechanize');

END{ cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $db = IBEX::DB->allocate();
my $site = 255;
my $username = 'RR';
my $password = '1';

my $medrec = 'ABC123';

chdir('..');

foreach(1..8) {
  set_field('org', "site=$site", 'anycs' . $_, $site);
  set_field('org', "site=$site", 'anyname' . $_, 'Custom Code ' . $_);
}

# Make sure site 255 has proper 2d setting, save it if different from what we
# need, and restore it later.
my $ORG = $db->select_row("SELECT status,opts,root,data_items,admcopy FROM org WHERE site=$site");
my $opts = $ORG->{'opts'} || TestMethods::DEFAULT_ORG_OPTS();
substr($opts, 62, 1, 'N');
set_field('org', "site=$site", 'ldapport', '');
set_field('org', "site=$site", 'ldapserver', '');
set_field('org', "site=$site", 'opts', $opts);
set_field('org', "site=$site", 'admcopy', 1);

my $DRS = $db->select_row("SELECT num,grid FROM drs WHERE site=$site AND loginid='$username'");
my $ROOT = $ORG->{'root'};

# Create a new test patient
my %PAT = %{get_test_patient({'site' => $site})->get_all_fields()};
my $ibex = $PAT{'ibex'};

my $logdate = substr(IBEX::Time::timestamp(), 0, 8);
my $mech =  Test::WWW::Mechanize->new(autocheck => 1, stack_depth => 5);

# Cannot test if we can't log in to the site...
exit unless(site_login($mech, $site, $username, $password));

# URL of screen
my $url = 'ibex6v.ibx?p=' . $ibex;

# Various permissions checks
my $orig_grid = $DRS->{'grid'};
unless($orig_grid =~ /\S/) {
  $orig_grid = 'W' x 120;
}
my ($exclude, $readonly, $write) = ($orig_grid, $orig_grid, $orig_grid);
substr($exclude, 97, 1) = 'X';  # Exclude permission to Admission Request
substr($readonly, 97, 1) = 'R'; # Read-only permission to Admission Request
substr($write, 97, 1) = 'W';    # Write permission to Admission Request
substr($write, 8, 1) = 'W';     # Write permission to Dispo

my $no_dispo = $write;          # Exclude permission to Dispo, write permission to Admission Request
substr($no_dispo, 8, 1) = 'X';

# Make sure user cannot get to page when the site has it turned off
substr($opts, 204, 1) = 'N';
set_field('org', "site=$site", 'opts', $opts);
fetch_page($mech, $url);
my $output = $mech->content();
ok((has_string('Not Authorized',$output) && has_string('edit_check_message',$output)), "Error when site has gotbbd set to 'N'");

# Make sure user cannot get to page when the site has it set to custom
substr($opts, 204, 1) = 'Y';
set_field('org', "site=$site", 'opts', $opts);
fetch_page($mech, $url);
$output = $mech->content();
ok((has_string('Not Authorized',$output) && has_string('edit_check_message',$output)), "Error when site has gotbbd set to 'Y'");

# Start off the rest of the tests with gotbbd Advanced Admin setting set to 'C' (for Core)
$opts = $opts;
substr($opts, 204, 1) = 'C';
set_field('org', "site=$site", 'opts', $opts);

# Make sure user cannot get to page without proper permissions
set_field('drs', "num=$DRS->{'num'}", 'grid', $exclude);
fetch_page($mech, $url);
$output = $mech->content();
ok((has_string('Not Authorized',$output) && has_string('edit_check_message',$output)), "Permissions error when attempting to access without at least read permission");

# Check submit buttons when user has read-only permission
set_field('drs', "num=$DRS->{'num'}", 'grid', $readonly);
fetch_page($mech, $url);
$output = $mech->content();
ok(!has_string('name="enter"',$output), "No Enter button on read only");
ok(!has_string('name="enterd"',$output), "No Enter/Dispo button on read only");
ok(!has_string('name="enterp"',$output), "No Enter/Pending button on read only");

# Check submit buttons when user does not have permission to Dispo
set_field('drs', "num=$DRS->{'num'}", 'grid', $no_dispo);
fetch_page($mech, $url);
$output = $mech->content();
ok(has_string('name="enter"',$output), "Enter button on write permission screen");
ok(has_string('name="enterp"',$output), "Enter/Pending button on write permission screen");
ok(!has_string('name="enterd"',$output), "No Enter/Dispo button on write permission screen when user does not have Dispo perm");

# Check submit buttons when user has full permissions
set_field('drs', "num=$DRS->{'num'}", 'grid', $write);
fetch_page($mech, $url);
$output = $mech->content();
ok(has_string('name="enter"',$output), "Enter button on write permission screen");
ok(has_string('name="enterp"',$output), "Enter/Pending button on write permission screen");
ok(has_string('name="enterd"',$output), "Enter/Dispo button on write permission screen when user has Dispo perm");

# Call without medrec/acctnum
ok(has_string('no_medrec',$output), '"No medical record number" text loaded');
ok(has_string('no_acctnum',$output), '"No account number" text loaded');

# Call with just medrec
set_field('pat', "ibex=$ibex", 'medrec', $medrec);
fetch_page($mech, $url);
$output = $mech->content();
ok(!has_string('no_medrec',$output), '"No medical record number" text not loaded');
ok(has_string('no_acctnum',$output), '"No account number text loaded');

# Call with just acctnum
set_field('pat', "ibex=$ibex", 'medrec', '');
set_field('pat', "ibex=$ibex", 'acctnum', '123456');
fetch_page($mech, $url);
$output = $mech->content();
ok(has_string('no_medrec',$output), '"No medical record number" text loaded');
ok(!has_string('no_acctnum',$output), '"No account number text not loaded');

# Call with both
set_field('pat', "ibex=$ibex", 'medrec', $medrec);
fetch_page($mech, $url);
$output = $mech->content();
ok(!has_string('no_medrec',$output), '"No medical record number" text not loaded');
ok(!has_string('no_acctnum',$output), '"No account number" text not loaded');

# Find ibex number in page for "p" value="ibex"
ok(has_string('"p" value="' . $ibex . '"',$output), "Found ibex number in hidden input 'p'");

# Find known allergies display
ok(has_string('lib51_alg_hist.tmpl',$output), "Included known allergies template on screen");

# Find lack of ID on initial load
ok(has_string('"id" value=""',$output), "No ID found on initial load");

# Find lack of bed ready/not ready on initial load
ok(!has_string("bed_ready", $output), "No bed ready/not ready radio buttons on initial load");

# Modify data items absent/present/required and check each appropriately.
my $orig_data_items = $ORG->{'data_items'};
my %di = (
  37 => 'select name="concode"',
  41 => 'anycode1',
  42 => 'anycode2',
  43 => 'anycode3',
  44 => 'anycode4',
  45 => 'anycode5',
  46 => 'anycode6',
  48 => 'anycode7',
  49 => 'anycode8',
  50 => 'select name="exitcode"',
  57 => 'IBEX_FinalDiagnosis_Primary',
  62 => 'admdoc',
  63 => 'attdoc',
  64 => 'refdoc',
);

my $data_items = $orig_data_items;
foreach my $pos (keys (%di)) {
  substr($data_items, $pos, 1) = 'P';
}

foreach my $pos (keys(%di)) {
  foreach my $apr ('A', 'P', 'R') {
    substr($data_items, $pos, 1) = $apr;
    set_field('org', "site=$site", 'data_items', $data_items);
    fetch_page($mech, $url);
    my $output = $mech->content();
    if ($apr eq 'A') {
      ok(!has_string($di{$pos}, $output), "Did not find $di{$pos} when set to absent");
    } elsif ($apr eq 'P') {
      ok(has_string($di{$pos}, $output), "Found $di{$pos} when set to present");
    } elsif ($apr eq 'R') {
      my $key = $di{$pos};
      if ($key =~ /\=/) {
        $key = (split(/\=/,$key))[1];
        $key =~ tr/"//d;
      }
      my $search_for = ($key eq 'IBEX_FinalDiagnosis_Primary' ? 'diagnosis_required' : "'name':\"$key\"");
      ok(has_string($search_for, $output), "Found $search_for when set to required");
      ok(!has_string("'display':\"\"}", $output), "Didn't find empty display attributes when req fields are present");
    }
  }
}

$data_items = $orig_data_items;
foreach my $pos (keys (%di)) {
  substr($data_items, $pos, 1) = 'P';
}
set_field('org', "site=$site", 'data_items', $data_items);

# Mock up an admission request for this patient
$db->execute("INSERT INTO admission_request (site,ibex,request_date_time,status,admdoc,attdoc,refdoc,exitcode,concode,anycode1,anycode2,anycode3,anycode4,anycode5,anycode6,anycode7,anycode8,cancel_reason,admitroom,admitarea,add_user,add_timestamp)
              VALUES ($site,'$ibex','" . substr(IBEX::Time::timestamp(),0,12) . "','P','ADM-DOC','ATT-DOC','REF-DOC',' ',' ',NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'','RoomTest','AreaTest','$DRS->{num}','" . substr(IBEX::Time::timestamp(),0,12) . "')");
$db->execute("UPDATE pat SET admdoc='ADM-DOC', attdoc='ATT-DOC', refdoc='REF-DOC', admitarea='AreaTest', admitroom='RoomTest' WHERE site=$site AND ibex='$ibex'");
my $update = $db->select_row("SELECT * FROM admission_request WHERE site=$site and ibex='$ibex'");
my $update_id = $update->{'id'};

# Make sure we get an error with an invalid update flag
fetch_page($mech, $url . "&u=asdlk");
$output = $mech->content();
ok((has_string('Parameter fault',$output) && has_string('edit_check_message',$output)), "Parameter fault on invalid update flag");

# Make sure we get an error with a non-existent ibex number
my $fatal = 'fatal.log';
my $fatal_backup = $fatal . '.bak';
unlink $fatal_backup if (-e $fatal_backup);
rename($fatal, $fatal_backup) if (-e $fatal);
fetch_page($mech, "ibex6v.ibx?p=12345678901234&u=admitarea");
$output = $mech->content();
ok((has_string('Fatal error',$output) && has_string('error condition',$output)), "Error for non-existent ibex number");
unlink $fatal if (-e $fatal);
rename($fatal_backup, $fatal) if (-e $fatal_backup);

# Make sure that if an ibex number is not passed in, it fails over to DRS.ibex
set_field('drs', "num=$DRS->{'num'}", 'ibex', $ibex);
fetch_page($mech, "ibex6v.ibx?u=admitarea");
$output = $mech->content();
ok(has_string('name="p" value="' . $ibex . '"', $output), "Failed over to DRS.ibex when not provided with an ibex number");

# Make sure that if an ibex number is not passed in, and there is not a DRS.ibex stored, we get an error
set_field('drs', "num=$DRS->{'num'}", 'ibex', '');
fetch_page($mech, "ibex6v.ibx?u=admitarea");
$output = $mech->content();
ok((has_string('Parameter fault',$output) && has_string('edit_check_message',$output)), "Parameter fault on missing ibex number and no DRS.ibex");

# Pass admission-only flag and verify content
fetch_page($mech, $url . "&u=admitarea");
$output = $mech->content();
ok(has_string('admitarea',$output), "Admit area found in update");
ok(has_string('admitroom',$output), "Admit room found in update");
ok(has_string("sf('admitarea')",$output), "Focus placed in proper field");
ok(has_string('"id" value="' . $update_id . '"',$output), "Admission request ID found in update");
ok(!has_string('disposition_row', $output), "Admission-only update not showing disposition");
ok(!has_string('"IBEX_FinalDiagnosis_Primary"', $output), "Admission-only update not showing Primary Final Diagnosis");
ok(!has_string('"IBEX_FinalDiagnosis_Additional_1"', $output), "Admission-only update not showing Additional Final Diagnosis 1");
ok(!has_string('"IBEX_FinalDiagnosis_Additional_2"', $output), "Admission-only update not showing Additional Final Diagnosis 2");
ok(!has_string('"IBEX_FinalDiagnosis_Additional_3"', $output), "Admission-only update not showing Additional Final Diagnosis 3");
ok(!has_string('"IBEX_FinalDiagnosis_Additional_4"', $output), "Admission-only update not showing Additional Final Diagnosis 4");
ok(!has_string('pcps_row', $output), "Admission-only update not showing PCPs");
ok(!has_string('custom_codes_row', $output), "Admission-only update not showing custom codes");
ok(has_string('AreaTest',$output), "Repopulated admit area appropriately");
ok(has_string('RoomTest',$output), "Repopulated admit room appropriately");

# Check record/bed status changes
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok((has_string('Record Started', $output) && has_string('record_started_row',$output)), "'Record Started' timestamp displayed");
ok(!(has_string('Record Changed', $output) && has_string('record_changed_row',$output)), "'Record Changed' timestamp not displayed (it doesn't exist)");

$db->execute("UPDATE admission_request SET change_user=$DRS->{'num'}, change_timestamp='" . IBEX::Time::timestamp_no_seconds() . "' WHERE ibex='$ibex'");
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok((has_string('Record Started', $output) && has_string('record_started_row',$output)), "'Record Started' timestamp displayed");
ok((has_string('Record Changed', $output) && has_string('record_changed_row',$output)), "'Record Changed' timestamp not displayed");

foreach my $apr ('A', 'P', 'R') {
  substr($data_items, 58, 1) = $apr;
  set_field('org', "site=$site", 'data_items', $data_items);
  fetch_page($mech, $url . '&u=all');
  my $output = $mech->content();
  if ($apr eq 'A') {
    ok(!has_string('name="cancel_reason"', $output), "Did not find cancel_reason in update screen when absent");
  } elsif ($apr eq 'P') {
    ok(has_string('onclick="showCancelReason()"', $output), "Found cancel_reason display code in update screen when present");
    ok(has_string('cancel_reason', $output), "Found cancel_reason in update screen when present");
  } elsif ($apr eq 'R') {
    ok(has_string('onclick="showCancelReason()"', $output), "Found cancel_reason display code in update screen when req");
    ok(has_string('cancel_reason', $output), "Found cancel_reason in update screen when required");
    ok(has_string("'name':\"cancel_reason\"", $output), "Found cancel_reason req validation code in update screen when req");
  }
}

fetch_page($mech, $url);
$output = $mech->content();
# Check some field repopulation
foreach my $doc (qw(admdoc attdoc refdoc)) {
  ok(has_string(qq[value="$update->{$doc}" name="$doc"], $output), "Repopulated screen has $doc value of '$update->{$doc}'");
}

# Check status flags
$db->execute("UPDATE admission_request SET assign_date_time='" . IBEX::Time::timestamp_no_seconds() . "' WHERE ibex='$ibex'");
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok(has_string("Bed Assigned", $output), "'Bed Assigned' timestamp displayed");
ok(has_string("name=\"bed_ready\" value=\"N\" checked", $output), "'Bed Not Ready' checked");
ok(!has_string("Bed Ready: ", $output), "'Bed Ready' timestamp not displayed");

$db->execute("UPDATE admission_request SET ready_date_time='" . IBEX::Time::timestamp_no_seconds() . "' WHERE ibex='$ibex'");
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok(has_string("name=\"bed_ready\" value=\"Y\" checked", $output), "'Bed Ready' checked");
ok(has_string("Bed Ready: ", $output), "'Bed Ready' timestamp displayed");

# Check printers
# First set up printers on the test site if they are not already there
my $p_sql = 'SELECT TOP 1 num FROM dvc WHERE site=? AND status=? AND pfunction=?';
my $good = $db->select_row($p_sql, $site, 'Y', 'A')->{'num'};
unless ($good) {
  my $printer = {
    'site'      => $site,
    'status'    => 'Y',
    'type'      => 'P',
    'address'   => '127.0.0.1',
    'dname'     => 'prn',
    'descrip'   => 'Adm Req Printer',
    'tray'      => 'D',
    'ptype'     => 'P',
    'pfunction' => 'A',
    'charthem'  => '06020000',
    'formhem'   => '06020000',
    'debug'     => 'N',
    'vdevice'   => '',
    'location'  => '',
  };

  table_insert('dvc', $printer);
}
$good = $db->select_row($p_sql, $site, 'Y', 'A')->{'num'};

# Make sure all available printers show up on the page
my @prns;
my $first_printer_num;
while (my $prn = $db->select_rows("SELECT descrip,num FROM dvc WHERE type IN ('P','I','W','D') AND status='Y' AND pfunction='A' AND site=$site")) {
  $first_printer_num = $prn->{'num'} unless $first_printer_num;
  push(@prns, $prn);
}
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok(has_string('id="printers"', $output), "Found printers row");
foreach(@prns) {
  ok(has_string('type="radio" name="prn" value="' . $_->{'num'} . '" ', $output), "Found printer number '$_->{num}'");
  ok(has_string('>'. $_->{'descrip'} . '&nbsp;&nbsp;', $output), "Found printer description '$_->{descrip}'");
}
ok(has_string('input type="radio" name="pt" value="yes"', $output), "Found 'Yes' print option");
ok(has_string('input type="radio" name="pt" value="no"', $output), "Found 'No' print option");

# Make sure the proper printer is preselected based on DRS.admprn
set_field('drs', "num=$DRS->{'num'}", 'admprn', $good);
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok(has_string('type="radio" name="prn" value="' . $good . '" CHECKED', $output), "Found properly preselected printer");
ok(has_string('input type="radio" name="pt" value="yes"', $output), "Found 'Yes' print option");
ok(has_string('input type="radio" name="pt" value="no"', $output), "Found 'No' print option");

# Make sure selection fails over to the first printer found if DRS.admprn
# does not work.
set_field('drs', "num=$DRS->{'num'}", 'admprn', undef);
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok(has_string('type="radio" name="prn" value="' . $first_printer_num . '" CHECKED', $output), "Found properly preselected printer");
ok(has_string('input type="radio" name="pt" value="yes"', $output), "Found 'Yes' print option");
ok(has_string('input type="radio" name="pt" value="no"', $output), "Found 'No' print option");

# Make sure we don't get printers on the mini update screens.
fetch_page($mech, $url . '&u=admitroom');
$output = $mech->content();
ok(!has_string('id="printers"', $output), "Did not find printers row on admit room mini update");
ok(!has_string('name="prn"', $output), "Did not find printer inputs on admit room mini update");
ok(!has_string('name="pt"', $output), "Did not find Yes/No print options on admit room mini update");

fetch_page($mech, $url . '&u=admitarea');
$output = $mech->content();
ok(!has_string('id="printers"', $output), "Did not find printers row on admit area mini update");
ok(!has_string('name="prn"', $output), "Did not find printer inputs on admit area mini update");
ok(!has_string('name="pt"', $output), "Did not find Yes/No print options on admit area mini update");

# Make sure printers don't come up if admcopy is not at least 1
set_field('org', "site=$site", 'admcopy', undef);
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok(!has_string('id="printers"', $output), "Did not find printers row when admcopy is <1");
ok(!has_string('name="prn"', $output), "Did not find printer inputs when admcopy is <1");
ok(!has_string('name="pt"', $output), "Did not find Yes/No print options when admcopy is <1");

# Delete printers and set DRS.admprn to a number that does not exist, then make
# sure we get the warning message
set_field('drs', "num=$DRS->{'num'}", 'admprn', undef);
set_field('org', "site=$site", 'admcopy', 1);
$db->execute('DELETE FROM dvc WHERE site=? AND pfunction=?', $site, 'A');
fetch_page($mech, $url . '&u=all');
$output = $mech->content();
ok(has_string("Warning: No printers assigned", $output), "Got warning message for no assigned printers");

# Check interface-specific options
substr($opts, 204, 1) = 'I';
set_field('org', "site=$site", 'opts', $opts);
set_field('pat', "ibex=$ibex", 'medrec', '');

fetch_page($mech, $url);
$output = $mech->content();
ok(!has_string("<form ", $output), "Update without medrec does not display form");
set_field('pat', "ibex='$ibex'", 'acctnum', '');
fetch_page($mech, $url);
$output = $mech->content();
ok(!has_string("<form ", $output), "Update without acctnum and medrec does not display form");
set_field('pat', "ibex='$ibex'", 'medrec', $medrec);
ok(!has_string("<form ", $output), "Update without acctnum does not display form");

# Change all modified settings back to their originals
sub cleanup {
  if ($db) {
    $db->execute("DELETE FROM logg WHERE usr=$DRS->{num} AND site=$site AND logdate like '$logdate%' AND ip='127.0.0.1'");
    $db->execute("DELETE FROM pat WHERE site=$site AND ibex='$ibex'");
    $db->execute("DELETE FROM admission_request WHERE site=$site AND ibex='$ibex'");
    if ($orig_grid =~ /\S/) {
      $db->execute("UPDATE drs SET grid='$orig_grid' WHERE num=$DRS->{'num'}");
    }
  }
}

sub has_string {
  my ($string, $output) = @_;
  my ($string2, $string3) = ($string, $string);
  $string2 =~ tr/"//d;
  $string3 = quotemeta($string3);
  $string3 =~ s/\s+/\s*/g;

  return ($output =~ /\Q$string/i  ||
          $output =~ /\Q$string2/i ||
          $output =~ /$string3/i);
}
