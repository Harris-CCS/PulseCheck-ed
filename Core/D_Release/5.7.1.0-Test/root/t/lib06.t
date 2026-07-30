# Test the functions in lib06 (ADT Merge Routines)
#

use strict;
use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::DB');
use_ok('IBEX::Escape');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Patient');
use_ok('IBEX::Time');
use_ok('Data::Dumper');
require_ok('lib06.ibx');
require_ok('lib20.ibx');
require_ok('lib34.ibx');

END{ cleanup(1); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $DB   = IBEX::DB->create();
my $root = get_root();
my $ts = substr(IBEX::Time::timestamp(), 0, 8);

my $SITE = 255;
my $USER = 1;
my $ORG  = $DB->select_row("SELECT * FROM org WHERE site=$SITE");
my $IBEX = IBEX::Time::timestamp();
my $PAT  = get_test_patient({'ibex' => $IBEX, 'site' => $SITE})->get_all_fields();

my (@inserts, @idx_inserts);
my @ANY = ('AD', 'AE', 'AF', 'AG', 'AR', 'AS', 'AT', 'AU');
foreach (my $i = 1; $i <= @ANY; $i++) {
  my $type = $ANY[$i-1];
  my $insert = {'type' => $type, 'site' => $SITE, 'id' => 'L6' . $type, 'name' => 'Custom ' . $type, 'status' => 'A'};
  push(@idx_inserts, $insert);
  table_insert('idx', $insert);
  set_field('org', "site=$SITE", "anycs$i", $SITE);
  $PAT->{ 'anycode' . $i } = $insert->{'id'};
}
$PAT->{'site'}       = $SITE;
$PAT->{'risknotify'} = "Y";
$PAT->{'dob'}        = '20091001';
$PAT->{'broselow'}   = 2;
$PAT->{'weight'}     = '10';
$PAT->{'height'}     = '20';

# use a medrec that starts with a blank since user entry strips them
my $medrec      = ' lib16.t medrec';
my $newacctnum  = '43198764';
my $newpersonid = '82393';

pat_update({'medrec' => $medrec, 'acctnum' => $newacctnum, 'person' => $newpersonid, 'ibex' => $IBEX, 'site' => $SITE});

$DB->execute('DELETE FROM pat WHERE medrec=? AND ibex<>?', $medrec, $IBEX);
$DB->execute('DELETE FROM hst WHERE medrec=?', $medrec);
$DB->execute("DELETE FROM trx WHERE ibex = '$IBEX' AND site = $SITE AND type = 'S' AND service=0 AND status='A'");

# Make sure the patient has all necessary fields.  Assign values and change
# org.xxxcs settings as necessary
my @sets = (
  {'field' => 'language', 'cs' => 'langcs',      'type' => 'L'},
  {'field' => 'race',     'cs' => 'racecs',      'type' => 'R'},
  {'field' => 'paycode',  'cs' => 'paycs',       'type' => 'F'},
  {'field' => 'ethnicity','cs' => 'ethnicitycs', 'type' => 'EC'},
);
foreach my $set (@sets) {
  my $insert = {'id' => 'L6' . $set->{'type'}, 'site' => $SITE, 'type' => $set->{'type'}, 'name' => 'L6 ' . $set->{'field'}, 'status' => 'A'};
  push(@idx_inserts, $insert);
  table_insert('idx', $insert);
  $PAT->{$set->{'field'}} = $insert->{'id'};
  if ($PAT->{$set->{'field'}} =~ /\S/) {
    set_field('org', "site=$SITE", $set->{'cs'}, $SITE);
  }
}

# Test make_chart_string
my $chart_string = IBEX::LIB06::make_chart_string($root, $IBEX, 1);
my $expected_chart_string = join($IBEX::DIR, $root . 'inc', 1, 'nct', substr($IBEX, 0, 4), substr($IBEX, 4, 2),, $IBEX . '.txt');
is($chart_string, $expected_chart_string, 'Expected result from make_chart_string()');

$chart_string = IBEX::LIB06::make_chart_string($root, $IBEX, 1, '.ext');
$expected_chart_string =~ s/txt$/ext/;
is($chart_string, $expected_chart_string, 'Expected result from make_chart_string() when custom extension provided');

$chart_string = IBEX::LIB06::make_chart_string($root, $IBEX, 255, '.ext');
$expected_chart_string = join($IBEX::DIR, $root . 'inc', 255, 'nct', substr($IBEX, 0, 4), substr($IBEX, 4, 2),, $IBEX . '.ext');
is($chart_string, $expected_chart_string, 'Expected result from make_chart_string() when other site provided');

# Test comments
my $comment = 'This is a test';
my $ret = IBEX::LIB06::comments($IBEX, $SITE, $USER, $comment);
my $sql_ = "SELECT ibex FROM trx WHERE ibex='$IBEX' AND site=$SITE AND type='S' AND service=0 AND status='A' AND name='$comment'";
my $res = $DB->select_row($sql_);
is($res->{'ibex'}, $IBEX, 'Transaction was properly added');

# Another comment, but we'll pretend this one fails.
{
  my $test_sql = 'SELECT foo FROM bar WHERE site=?';
  my $error_num = 100;
  local *IBEX::Transaction::add_transaction = sub {
    my ($db, $SITE, $IBEX, $USER, $PAT, $trxhash, $trxaddhash) = @_;
    $trxaddhash->{'ERN'} = $error_num;
    $trxaddhash->{'SQL'} = $test_sql;

    return 0;
  };

  my $ret = IBEX::LIB06::comments($IBEX, $SITE, $USER, $comment, 1);
  isnt($ret, 1, 'Failure from comments');
  like($ret, qr/^$error_num/, 'Found error number in debug return from time_to_reg');
  like($ret, qr/\Q$test_sql/, 'Found SQL appended to debug return from time_to_reg');
}

# Test _format_chart_value
is(IBEX::LIB06::_format_chart_value(undef), '(none)', 'Expected value from _format_chart_value()');
is(IBEX::LIB06::_format_chart_value(''),    '(none)', 'Expected value from _format_chart_value()');
is(IBEX::LIB06::_format_chart_value('  '),  '(none)', 'Expected value from _format_chart_value()');
is(IBEX::LIB06::_format_chart_value('A'),   'A',      'Expected value from _format_chart_value()');
is(IBEX::LIB06::_format_chart_value(' A'),  ' A',     'Expected value from _format_chart_value()');
is(IBEX::LIB06::_format_chart_value(' A '), ' A ',    'Expected value from _format_chart_value()');
is(IBEX::LIB06::_format_chart_value('  A'), ' A',     'Expected value from _format_chart_value()');

# Test _format_chart_change_string
my @tests = (
  [['Foo', 'Bar'], ['^s=Foo: Bar']],
);
foreach my $t (@tests) {
  my @result = IBEX::LIB06::_format_chart_change_string(@{ $t->[0] });
  is($result[0]->get_text(), $t->[1]->[0], 'Expected chart text');
}

# Test _check_valid_site_ibex
@tests = (
  [undef, undef, undef, 0],
  [1, undef, undef, 0],
  [1, 1, undef, 0],
  [1, 1, 1, 0],
  [1, 1, $IBEX, 1],
  [0, 1, $IBEX, 1],
  [0, 0, $IBEX, 0],
  [0, 0, 0, 0],
  [0, 1, 'A', 0],
  [1, 'A', $IBEX, 0],
);
foreach my $t (@tests) {
  is(IBEX::LIB06::_check_valid_site_ibex($t->[0], $t->[1], $t->[2]), $t->[3], "Expected value from _check_valid_site_ibex(" . join(',', @{$t}[0..2]) . ')');
}

# Test _check_valid_ids
@tests = (
  [undef, undef, 0],
  [0, 0, 0],
  ['A', 'A', 0],
  [undef, 0, 0],
  [undef, 'A', 1],
  ['A', undef, 0],
  ['A', 0, 1],
  ['A', 'B', 1],
);
foreach my $t (@tests) {
  is(IBEX::LIB06::_check_valid_ids($t->[0], $t->[1]), $t->[2], 'Expected value from _check_valid_ids');
}

# Test _org_lookup
my $looked_up_org = IBEX::LIB06::_org_lookup($SITE);
is($looked_up_org->{'root'}, $ORG->{'root'}, '_org_lookup returned correct root');
is($looked_up_org->{'opts'}, $ORG->{'opts'}, '_org_lookup returned correct opts');

set_field('org', "site=$SITE", 'root', '');

$looked_up_org = IBEX::LIB06::_org_lookup($SITE);
is($looked_up_org->{'root'}, $ORG->{'root'}, '_org_lookup appears to be caching root values');
is($looked_up_org->{'opts'}, $ORG->{'opts'}, '_org_lookup appears to be caching opts values');

org_update({'root' => $ORG->{'root'}, 'opts' => $ORG->{'opts'}, 'site' => $SITE});

## test IBEX::LIB06::hist_med
my $hist_dir = $root . 'hist' . '\\' . $SITE;
IBEX::Utils::create_directory($hist_dir);
my $ifile = "$hist_dir\\$IBEX";
my $mfile = "$hist_dir\\$medrec";

my ($IFILE, $MFILE);

my $ifile_content = <<END;
FAMILYINPUT|fh
MEDICALINPUT|mh
PSYCHINPUT|ph
SOCIALINPUT|hs
END

my $mfile_content = <<END;
FAMILYINPUT|History of diabetes, History of hypertension
MEDINPUT|None
SURGICALINPUT|No previous surgeries
MEDICALINPUT|No past medical history
ALGINPUT|NKDA
SOCIALINPUT|Denies drug/alcohol/tobacco abuse
END

## call IBEX::LIB06::hist_med with missing parameters
ok(!IBEX::LIB06::hist_med('',    $IBEX, $medrec, $root), "Can't call IBEX::LIB06::hist_med missing site");
ok(!IBEX::LIB06::hist_med($SITE, '',    $medrec, $root), "Can't call IBEX::LIB06::hist_med missing ibex");
ok(!IBEX::LIB06::hist_med($SITE, $IBEX, '',      $root), "Can't call IBEX::LIB06::hist_med missing medrec");
ok(!IBEX::LIB06::hist_med($SITE, $IBEX, $medrec, ''),    "Can't call IBEX::LIB06::hist_med missing root");

unlink $ifile, $mfile;    ## clear any files that may exist
## call IBEX::LIB06::hist_med with no medrec file
if (open($IFILE, '>', $ifile)) {
  ## prepare files for testing
  print $IFILE $ifile_content;
  close $IFILE;

  ok(IBEX::LIB06::hist_med($SITE, $IBEX, $medrec, $root), "Can call IBEX::LIB06::hist_med");
  ok(!-e $ifile, "The ibex file no longer exists");
  ok(-e $mfile,  "The medrec file now exists");

  if (open($MFILE, '<', $mfile)) {
    my @content = <$MFILE>;
    close $MFILE;

    foreach my $line (@content) {
      chomp $line;
      if ($line =~ /^FAMILYINPUT/) {
        is($line, 'FAMILYINPUT|fh', 'Line merged correctly');
      } elsif ($line =~ /^MEDICALINPUT/) {
        is($line, 'MEDICALINPUT|mh', 'Line merged correctly');
      } elsif ($line =~ /^PSYCHINPUT/) {
        is($line, 'PSYCHINPUT|ph', 'Line merged correctly');
      } elsif ($line =~ /^SOCIALINPUT/) {
        is($line, 'SOCIALINPUT|hs', 'Line merged correctly');
      }
    }
  }
}
unlink $ifile, $mfile;    ## clear any files that may exist

##call IBEX::LIB06::hist_med with no ibex file
if (open($MFILE, '>', $mfile)) {
  ## prepare files for testing
  print $MFILE $mfile_content;
  close $MFILE;

  ok(!IBEX::LIB06::hist_med($SITE, $IBEX, $medrec, $root), "Can call IBEX::LIB06::hist_med");
  ok(!-e $ifile, "The ibex file no longer exists");
  ok(-e $mfile,  "The medrec file now exists");

  if (open($MFILE, '<', $mfile)) {
    my @content = <$MFILE>;
    close $MFILE;

    foreach my $line (@content) {
      chomp $line;
      if ($line =~ /^FAMILYINPUT/) {
        is($line, 'FAMILYINPUT|History of diabetes, History of hypertension', 'Line merged correctly');
      } elsif ($line =~ /^MEDICALINPUT/) {
        is($line, 'MEDICALINPUT|No past medical history', 'Line merged correctly');
      } elsif ($line =~ /^SOCIALINPUT/) {
        is($line, 'SOCIALINPUT|Denies drug/alcohol/tobacco abuse', 'Line merged correctly');
      } elsif ($line =~ /^MEDINPUT/) {
        is($line, 'MEDINPUT|None', 'Line merged correctly');
      } elsif ($line =~ /^SURGICALINPUT/) {
        is($line, 'SURGICALINPUT|No previous surgeries', 'Line merged correctly');
      } elsif ($line =~ /^ALGINPUT/) {
        is($line, 'ALGINPUT|NKDA', 'Line merged correctly');
      }
    }
  }

}
unlink $ifile, $mfile;    ## clear any files that may exist

if (open($IFILE, '>', $ifile) && open($MFILE, '>', $mfile)) {
  ## prepare files for testing
  print $IFILE $ifile_content;
  print $MFILE $mfile_content;
  close $MFILE;
  close $IFILE;

  ok(IBEX::LIB06::hist_med($SITE, $IBEX, $medrec, $root), "Can call IBEX::LIB06::hist_med");
  ok(!-e $ifile, "The ibex file no longer exists");
  ok(-e $mfile,  "The medrec file now exists");

  if (open($MFILE, '<', $mfile)) {
    my @content = <$MFILE>;
    close $MFILE;

    foreach my $line (@content) {
      chomp $line;
      if ($line =~ /^FAMILYINPUT/) {
        is($line, 'FAMILYINPUT|fh; History of diabetes, History of hypertension', 'Line merged correctly');
      } elsif ($line =~ /^MEDICALINPUT/) {
        is($line, 'MEDICALINPUT|mh; No past medical history', 'Line merged correctly');
      } elsif ($line =~ /^PSYCHINPUT/) {
        is($line, 'PSYCHINPUT|ph', 'Line merged correctly');
      } elsif ($line =~ /^SOCIALINPUT/) {
        is($line, 'SOCIALINPUT|hs; Denies drug/alcohol/tobacco abuse', 'Line merged correctly');
      } elsif ($line =~ /^MEDINPUT/) {
        is($line, 'MEDINPUT|None', 'Line merged correctly');
      } elsif ($line =~ /^SURGICALINPUT/) {
        is($line, 'SURGICALINPUT|No previous surgeries', 'Line merged correctly');
      } elsif ($line =~ /^ALGINPUT/) {
        is($line, 'ALGINPUT|NKDA', 'Line merged correctly');
      }
    }
  }
}
unlink $ifile, $mfile;    ## clear any files that may exist

## test IBEX::LIB06::lab_acct_merge
my ($OLDFILE, $NEWFILE);

my $old_acct_file_content = "old file stuff\n";
my $new_acct_file_content = "new file stuff\n";
my $oldacctnum            = '6789134';

## call IBEX::LIB06::lab_acct_merge with missing parameters
ok(!IBEX::LIB06::lab_acct_merge('',          $newacctnum, $root, $SITE), "Can't call IBEX::LIB06::lab_acct_merge missing oldacctnum");
ok(!IBEX::LIB06::lab_acct_merge($oldacctnum, '',          $root, $SITE), "Can't call IBEX::LIB06::lab_acct_merge missing newacctnum");
ok(!IBEX::LIB06::lab_acct_merge($oldacctnum, $newacctnum, '',    $SITE), "Can't call IBEX::LIB06::lab_acct_merge missing root");
ok(!IBEX::LIB06::lab_acct_merge($oldacctnum, $newacctnum, $root, ''),    "Can't call IBEX::LIB06::lab_acct_merge missing site");
is(IBEX::LIB06::lab_acct_merge($oldacctnum, $oldacctnum, $root, $SITE), 1, "Expected return when merge receives matching account numbers");

foreach my $subdir ('ord', 'ins') {
  my $dir = $root . 'link' . '\\' . $subdir;
  IBEX::Utils::create_directory($dir);

  my $dash;
  $dash = $subdir eq 'ord' ? '-' : '_';
  my $old_acct_file = "$dir\\$SITE$dash${oldacctnum}.txt";
  my $new_acct_file = "$dir\\$SITE$dash${newacctnum}.txt";

  unlink $old_acct_file, $new_acct_file;    ## clear any files that may exist
  ## call IBEX::LIB06::lab_acct_merge with no medrec file
  if (open($OLDFILE, '>', $old_acct_file)) {
    ## prepare files for testing
    print $OLDFILE $old_acct_file_content;
    close $OLDFILE;

    ok(IBEX::LIB06::lab_acct_merge($oldacctnum, $newacctnum, $root, $SITE), "Can call IBEX::LIB06::lab_acct_merge");
    ok(!-e $old_acct_file, "The $old_acct_file file no longer exists");
    ok(-e $new_acct_file,  "The $new_acct_file file now exists");

    if (open($NEWFILE, '<', $new_acct_file)) {
      my @content = <$NEWFILE>;
      close $NEWFILE;

      foreach my $line (@content) {
        chomp $line;
        is($line, 'old file stuff', 'Files merged correctly');
      }
    }
  }
  unlink $old_acct_file, $new_acct_file;    ## clear any files that may exist

  ##call IBEX::LIB06::lab_acct_merge with no ibex file
  if (open($NEWFILE, '>', $new_acct_file)) {
    ## prepare files for testing
    print $NEWFILE $new_acct_file_content;
    close $NEWFILE;

    ok(IBEX::LIB06::lab_acct_merge($oldacctnum, $newacctnum, $root, $SITE), "Can call IBEX::LIB06::lab_acct_merge");
    ok(!-e $old_acct_file, "The $old_acct_file file no longer exists");
    ok(-e $new_acct_file,  "The $new_acct_file file now exists");

    if (open($NEWFILE, '<', $new_acct_file)) {
      my @content = <$NEWFILE>;
      close $NEWFILE;

      foreach my $line (@content) {
        chomp $line;
        is($line, 'new file stuff', 'Files merged correctly');
      }
    }

  }
  unlink $old_acct_file, $new_acct_file;    ## clear any files that may exist

  if (open($OLDFILE, '>', $old_acct_file) && open($NEWFILE, '>', $new_acct_file)) {
    ## prepare files for testing
    print $OLDFILE $old_acct_file_content;
    print $NEWFILE $new_acct_file_content;
    close $OLDFILE;
    close $NEWFILE;

    ok(IBEX::LIB06::lab_acct_merge($oldacctnum, $newacctnum, $root, $SITE), "Can call IBEX::LIB06::lab_acct_merge");
    ok(!-e $old_acct_file, "The $old_acct_file file no longer exists");
    ok(-e $new_acct_file,  "The $new_acct_file file now exists");

    if (open($NEWFILE, '<', $new_acct_file)) {
      my @content = <$NEWFILE>;
      close $NEWFILE;
      chomp @content;

      is($content[0], 'new file stuff', 'Files merged correctly');
      is($content[1], 'old file stuff', 'Files merged correctly');
    }
  }
  unlink $old_acct_file, $new_acct_file;    ## clear any files that may exist

  if (open($OLDFILE, '>', $old_acct_file) && open($NEWFILE, '>', $new_acct_file)) {
    ## prepare files for testing
    print $NEWFILE $new_acct_file_content;
    print $OLDFILE $old_acct_file_content;
    close $NEWFILE;
    close $OLDFILE;

    ok(IBEX::LIB06::lab_acct_merge($oldacctnum, $newacctnum, $root, $SITE), "Can call IBEX::LIB06::lab_acct_merge");
    ok(!-e $old_acct_file, "The $old_acct_file file no longer exists");
    ok(-e $new_acct_file,  "The $new_acct_file file now exists");

    if (open($NEWFILE, '<', $new_acct_file)) {
      my @content = <$NEWFILE>;
      close $NEWFILE;
      chomp @content;

      is($content[0], 'new file stuff', 'Files merged correctly');
      is($content[1], 'old file stuff', 'Files merged correctly');
    }
  }
  unlink $old_acct_file, $new_acct_file;    ## clear any files that may exist
}

# Test followup_doctors
set_field('org', "site=$SITE", 'faxsite', 0);
is(IBEX::LIB06::followup_doctors([], $SITE, $IBEX, $USER, 0), 0, 'followup_doctors did nothing when $FAX list not provided');
IBEX::LIB06::clear_cache();

is(IBEX::LIB06::followup_doctors(['a'], $SITE, $IBEX, $USER, 0), 0, 'followup_doctors did nothing when faxsite is 0/not set');
IBEX::LIB06::clear_cache();

set_field('org', "site=$SITE", 'faxsite', 1);
is(IBEX::LIB06::followup_doctors([], $SITE, $IBEX, $USER, 0), 0, 'followup_doctors did nothing when $FAX list not provided');
IBEX::LIB06::clear_cache();

is(IBEX::LIB06::followup_doctors(['ASJKF73HA8SLKDJ21FH'], $SITE, $IBEX, $USER, 0), 0, 'followup_doctors did nothing when $FAX list didn\'t have valid hospids');
my $out = redirect_stderr();
IBEX::LIB06::followup_doctors(['ASJKF73HA8SLKDJ21FH'], $SITE, $IBEX, $USER, 1);
like(${$out}, qr/SELECT.+FROM fax.+WHERE/i, 'followup_doctors prints to STDERR when $DEBUG flag is sent');

cleanup();
my @fax_inserts = (
  {
    'status'    => 'A',
    'first'     => 'Lib06_T 1',
    'last'      => 'Test #1',
    'site'      => 1,
    'dateadd'   => IBEX::Time::timestamp_no_seconds(),
    'usradd'    => 1,
    'hospid'    => 'L6TF1',
    'faxtype'   => 'SPEC',
    'quicklist' => 'N',
    'cmtinst'   => 'N',
    'pref_fax'  => 'X',
    'addr1'     => '',
    'addr2'     => '',
    'addr3'     => '',
    'city'      => '',
    'state'     => '',
    'zip'       => '',
    'phone'     => '',
    'fax'       => '',
    'email'     => '',
    'datechange'=> IBEX::Time::timestamp_no_seconds(),
    'usrchange' => 0,
  },
  {
    'status'    => 'A',
    'first'     => 'Lib06_T 2',
    'last'      => 'Test #2',
    'site'      => 1,
    'dateadd'   => IBEX::Time::timestamp_no_seconds(),
    'usradd'    => 1,
    'hospid'    => 'L6TF2',
    'faxtype'   => 'SPEC',
    'quicklist' => 'N',
    'cmtinst'   => 'N',
    'pref_fax'  => 'X',
    'addr1'     => '',
    'addr2'     => '',
    'addr3'     => '',
    'city'      => '',
    'state'     => '',
    'zip'       => '',
    'phone'     => '',
    'fax'       => '',
    'email'     => '',
    'datechange'=> IBEX::Time::timestamp_no_seconds(),
    'usrchange' => 0,
  },
  {
    'status'    => 'A',
    'first'     => 'Lib06_T 3',
    'last'      => 'Test #3',
    'site'      => 1,
    'dateadd'   => IBEX::Time::timestamp_no_seconds(),
    'usradd'    => 1,
    'hospid'    => 'L6TF3',
    'faxtype'   => 'SPEC',
    'quicklist' => 'N',
    'cmtinst'   => 'N',
    'pref_fax'  => 'X',
    'addr1'     => '',
    'addr2'     => '',
    'addr3'     => '',
    'city'      => '',
    'state'     => '',
    'zip'       => '',
    'phone'     => '',
    'fax'       => '',
    'email'     => '',
    'datechange'=> IBEX::Time::timestamp_no_seconds(),
    'usrchange' => 0,
  },
  {
    'status'    => 'A',
    'first'     => 'Lib06_T 4',
    'last'      => 'Test #4',
    'site'      => 1,
    'dateadd'   => IBEX::Time::timestamp_no_seconds(),
    'usradd'    => 1,
    'hospid'    => 'L6TF4',
    'faxtype'   => 'SPEC',
    'quicklist' => 'N',
    'cmtinst'   => 'N',
    'pref_fax'  => 'X',
    'addr1'     => '',
    'addr2'     => '',
    'addr3'     => '',
    'city'      => '',
    'state'     => '',
    'zip'       => '',
    'phone'     => '',
    'fax'       => '',
    'email'     => '',
    'datechange'=> IBEX::Time::timestamp_no_seconds(),
    'usrchange' => 0,
  },
  {
    'status'    => 'A',
    'first'     => 'Lib06_T 5',
    'last'      => 'Test #5',
    'site'      => 1,
    'dateadd'   => IBEX::Time::timestamp_no_seconds(),
    'usradd'    => 1,
    'hospid'    => 'L6TF5',
    'faxtype'   => 'SPEC',
    'quicklist' => 'N',
    'cmtinst'   => 'N',
    'pref_fax'  => 'X',
    'addr1'     => '',
    'addr2'     => '',
    'addr3'     => '',
    'city'      => '',
    'state'     => '',
    'zip'       => '',
    'phone'     => '',
    'fax'       => '',
    'email'     => '',
    'datechange'=> IBEX::Time::timestamp_no_seconds(),
    'usrchange' => 0,
  },
);
foreach(@fax_inserts) {
  table_insert('fax', $_);
}
my @fax;
my $sql = "SELECT TOP 5 num,last,first,addr1,hospid FROM fax WHERE site=1 AND hospid>' ' AND status='A'";
while (my $res = $DB->select_rows($sql)) {
  push(@fax, $res);
}
my $expected_results = $DB->select_row('SELECT count(*) AS cnt FROM fax WHERE site=1 AND status=\'A\' AND hospid IN(' . join(',', (('?') x @fax)) . ')', map { $_->{'hospid'} } @fax)->{'cnt'};

is(IBEX::LIB06::followup_doctors([$fax[0]->{'hospid'},
                                  $fax[1]->{'hospid'},
                                  $fax[2]->{'hospid'},
                                  $fax[3]->{'hospid'},
                                  $fax[4]->{'hospid'}],
                                  $SITE, $IBEX,
                                  $USER, 0), 1, 'followup_doctors returned 1 on success');
my @results;
my $sql = "SELECT * FROM trx WHERE ibex='$IBEX' AND site=$SITE AND type='F' AND service=0 AND status='A' AND trxdate LIKE '$ts%'";
while (my $res = $DB->select_rows($sql)) {
  push(@results, $res);
}

is(@results, $expected_results, 'Expected number of trx entries written by followup_doctors');
foreach my $r (@results) {
  ok((grep { $r->{'alienkey'} } (map { $_->{'hospid'} } @fax)), "Found trx entry that applies to hospid $r->{'alienkey'}");
}
cleanup();

my $out = redirect_stderr();
IBEX::LIB06::followup_doctors([$fax[0]->{'hospid'},
                               $fax[1]->{'hospid'},
                               $fax[2]->{'hospid'},
                               $fax[3]->{'hospid'},
                               $fax[4]->{'hospid'}],
                               $SITE, $IBEX,
                               $USER, 1);
like(${$out}, qr/\S/, 'followup_doctors prints to STDERR when $DEBUG flag is sent');
@results = ();
while (my $res = $DB->select_rows($sql)) {
  push(@results, $res);
}
is(@results, $expected_results, 'Expected number of trx entries written by followup_doctors');
cleanup();

IBEX::LIB06::followup_doctors([$fax[0]->{'hospid'},
                               $fax[1]->{'hospid'},
                               $fax[2]->{'hospid'},
                               $fax[3]->{'hospid'},
                               $fax[4]->{'hospid'}],
                               $SITE, $IBEX,
                               $USER, 0);
@results = ();
while (my $res = $DB->select_rows($sql)) {
  push(@results, $res);
}
is(@results, $expected_results, 'Same number of trx entries when repeating with previous hospids');

$DB->execute("INSERT INTO FAX (status, first, last, site, addr1, addr2, addr3, city, state, zip, phone, fax, email, dateadd, datechange, usradd, usrchange, faxtype, oncall, page, apager, quicklist, hospid, cmt, password, phone2, cmtinst, country, pref_fax) VALUES ('A', '',      'LAST', 1, '',      '', '', '', '', '', '', '', '', '', '', $USER, $USER, '', '', '', '', '', 'tuamaaf',  '', '', '', '', '', '')");
$DB->execute("INSERT INTO FAX (status, first, last, site, addr1, addr2, addr3, city, state, zip, phone, fax, email, dateadd, datechange, usradd, usrchange, faxtype, oncall, page, apager, quicklist, hospid, cmt, password, phone2, cmtinst, country, pref_fax) VALUES ('A', 'FIRST', '',     1, '',      '', '', '', '', '', '', '', '', '', '', $USER, $USER, '', '', '', '', '', 'tuamaaf1', '', '', '', '', '', '')");
$DB->execute("INSERT INTO FAX (status, first, last, site, addr1, addr2, addr3, city, state, zip, phone, fax, email, dateadd, datechange, usradd, usrchange, faxtype, oncall, page, apager, quicklist, hospid, cmt, password, phone2, cmtinst, country, pref_fax) VALUES ('A', 'FIRST', 'LAST', 1, '',      '', '', '', '', '', '', '', '', '', '', $USER, $USER, '', '', '', '', '', 'tuamaaf2', '', '', '', '', '', '')");
$DB->execute("INSERT INTO FAX (status, first, last, site, addr1, addr2, addr3, city, state, zip, phone, fax, email, dateadd, datechange, usradd, usrchange, faxtype, oncall, page, apager, quicklist, hospid, cmt, password, phone2, cmtinst, country, pref_fax) VALUES ('A', '',      'LAST', 1, 'ADDR1', '', '', '', '', '', '', '', '', '', '', $USER, $USER, '', '', '', '', '', 'tuamaaf3', '', '', '', '', '', '')");
$DB->execute("INSERT INTO FAX (status, first, last, site, addr1, addr2, addr3, city, state, zip, phone, fax, email, dateadd, datechange, usradd, usrchange, faxtype, oncall, page, apager, quicklist, hospid, cmt, password, phone2, cmtinst, country, pref_fax) VALUES ('A', 'FIRST', '',     1, 'ADDR1', '', '', '', '', '', '', '', '', '', '', $USER, $USER, '', '', '', '', '', 'tuamaaf4', '', '', '', '', '', '')");
$DB->execute("INSERT INTO FAX (status, first, last, site, addr1, addr2, addr3, city, state, zip, phone, fax, email, dateadd, datechange, usradd, usrchange, faxtype, oncall, page, apager, quicklist, hospid, cmt, password, phone2, cmtinst, country, pref_fax) VALUES ('A', '',      '',     1, 'ADDR1', '', '', '', '', '', '', '', '', '', '', $USER, $USER, '', '', '', '', '', 'tuamaaf5', '', '', '', '', '', '')");
$DB->execute("INSERT INTO FAX (status, first, last, site, addr1, addr2, addr3, city, state, zip, phone, fax, email, dateadd, datechange, usradd, usrchange, faxtype, oncall, page, apager, quicklist, hospid, cmt, password, phone2, cmtinst, country, pref_fax) VALUES ('A', '',      '',     1, '',      '', '', '', '', '', '', '', '', '', '', $USER, $USER, '', '', '', '', '', 'tuamaaf6', '', '', '', '', '', '')");

my %hospids;
@fax = ();
my $sql1 = "SELECT num,last,first,addr1,hospid FROM fax WHERE site=1 AND hospid LIKE 'tuamaaf%'";

while (my $res = $DB->select_rows($sql1)) {
  push(@fax, $res);
  $hospids{$res->{'num'}} = $res->{'hospid'};
}

{
  my $test_sql = 'SELECT foo FROM bar WHERE site=?';
  my $error_num = 100;
  local *IBEX::Transaction::add_transaction = sub {
    my ($db, $SITE, $IBEX, $USER, $PAT, $trxhash, $trxaddhash) = @_;
    $trxaddhash->{'ERN'} = $error_num;
    $trxaddhash->{'SQL'} = $test_sql;

    return 0;
  };

  my $ret = IBEX::LIB06::followup_doctors([map { $_->{'hospid'} } @fax], $SITE, $IBEX, $USER, 1);
  isnt($ret, 1, 'Failure from followup_doctors');
  like($ret, qr/^$error_num/, 'Found error number in debug return from followup_doctors');
  like($ret, qr/\Q$test_sql/, 'Found SQL appended to debug return from followup_doctors');
}

IBEX::LIB06::followup_doctors([map { $_->{'hospid'} } @fax], $SITE, $IBEX, $USER, 0);

@results = ();
while (my $res = $DB->select_rows($sql)) {
  push(@results, $res);
}

ok(!(grep { $hospids{$_->{'alienkey'}} eq 'tuamaaf6'}  @results), 'Entry lacking first, last, and addr1 was not written to trx');
ok((grep { $hospids{$_->{'alienkey'}} eq 'tuamaaf5' && $_->{'name'} eq 'ADDR1' } @results), 'Entry name failed over to addr1 value when lacking first and last');
ok((grep { $hospids{$_->{'alienkey'}} eq 'tuamaaf2' && $_->{'name'} eq 'LAST, FIRST' } @results), 'Entry name is last, first');

# Test time_to_reg
my $t_ibex = IBEX::Time::add_minutes(10, $IBEX);
# Initial insert should work
$DB->execute('DELETE FROM trx WHERE ibex=? AND site=? AND type=? AND service=?', $t_ibex, $SITE, 'S', 0);
is(IBEX::LIB06::time_to_reg($t_ibex, $SITE, 1), 1, 'Success from time_to_reg');
my $res = $DB->select_row('SELECT * FROM trx WHERE ibex=? AND site=? AND type=? AND name=?', $t_ibex, $SITE, 'S', 'Time to Registration');
is($res->{'ibex'}, $t_ibex, '"Time to Registration" entry created by time_to_reg()');

# Repeat entry should fail
ok(!IBEX::LIB06::time_to_reg($t_ibex, $SITE, 1), 'Failure from time_to_reg');

{
  # Now make a repeat that should succeed fail, but with $DEBUG provided.
  $DB->execute('DELETE FROM trx WHERE ibex=? AND site=? AND type=? AND service=?', $t_ibex, $SITE, 'S', 0);

  my $test_sql = 'SELECT foo FROM bar WHERE site=?';
  my $error_num = 100;
  local *IBEX::Transaction::add_transaction = sub {
    my ($db, $SITE, $IBEX, $USER, $PAT, $trxhash, $trxaddhash) = @_;
    $trxaddhash->{'ERN'} = $error_num;
    $trxaddhash->{'SQL'} = $test_sql;

    return 0;
  };

  my $ret = IBEX::LIB06::time_to_reg($t_ibex, $SITE, 1, 1);
  isnt($ret, 1, 'Failure from time_to_reg');
  like($ret, qr/^$error_num/, 'Found error number in debug return from time_to_reg');
  like($ret, qr/\Q$test_sql/, 'Found SQL appended to debug return from time_to_reg');
}

# Test on_id_change
is(IBEX::LIB06::on_id_change($USER), 0, 'Error from on_id_change w/o site');
is(IBEX::LIB06::on_id_change($USER, ' '), 0, 'Error from on_id_change with invalid site');
is(IBEX::LIB06::on_id_change($USER, $SITE, ' '), 0,       'Error from on_id_change w/o ibex number');
is(IBEX::LIB06::on_id_change($USER, $SITE, 'a'), 0,       'Error from on_id_change with invalid ibex number');
is(IBEX::LIB06::on_id_change($USER, $SITE, '20091014'), 0, 'Error from on_id_change with invalid ibex number');
is(IBEX::LIB06::on_id_change($USER, $SITE, $IBEX), undef, 'No errors from on_id_change with valid user, site, ibex number');

#my ($user, $site, $ibex, $oldmedrec, $newmedrec, $oldacctnum, $newacctnum, $oldpersonid, $newpersonid) = @_;
is(IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, $medrec, $medrec . '1'), undef, 'Ran on_id_change for medrec');
is(IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, undef, undef, $newacctnum, $newacctnum . '1'), undef, 'Ran on_id_change for acctnum');

# TODO: This call should remove results in the database. Verify that.
is(IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, undef, undef, $newacctnum, undef), undef, 'Ran on_id_change for acctnum');

is(IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, undef, undef, undef, undef, $newpersonid, $newpersonid . '1'), undef, 'Ran on_id_change for person id');

# Simple meditech-specific _on_medrec_change tests that require a lot of IBEX::DB hacking.
{
  my $unit_sql = 'SELECT unit FROM pat WHERE ibex=? AND site=?';
  pat_update({'unit' => '', 'ibex' => $IBEX, 'site' => $SITE});
  is($DB->select_row($unit_sql, $IBEX, $SITE)->{'unit'}, '', 'pat.unit cleared');

  my $db_calls = 0;
  local *IBEX::DB::try_to_create = sub {
    my ($self, $name) = @_;
    return (++$db_calls < 2) ? undef : IBEX::DB->create();
  };

  local *IBEX::OrgOptions::get_option = sub {
    my ($self, $opt) = @_;
    return IBEX::OrgOptions::MEDITECH();
  };

  my $newmedrec = $medrec . '1';
  my $ret = IBEX::LIB06::_on_medrec_change(1, 'asdf', $IBEX, $medrec, $newmedrec);
  is($ret, undef, 'Failure return from _on_medrec_change');

  $ret = IBEX::LIB06::_on_medrec_change(0, $SITE, $IBEX, $medrec, $newmedrec);
  is($ret, 0, 'Failure return from _on_medrec_change');

  $ret = IBEX::LIB06::_on_personid_change(1, 'asdf', $IBEX, $medrec, $newmedrec);
  is($ret, 0, 'Failure return from _on_personid_change');

  $ret = IBEX::LIB06::_on_medrec_change(1, $SITE, $IBEX, $medrec, $newmedrec);
  is($DB->select_row($unit_sql, $IBEX, $SITE)->{'unit'}, '', 'pat.unit is still clear');

  my $medical_record = '';
  my $visit_admit = '';
  local *IBEX::DB::select_row = sub {
    my $self = shift;
    my $sql = shift;
    my $db = $self->{'db'};
    my $res;
    if ((caller())[0] eq 'IBEX::LIB06') {
      $res = {'medical_record' => $medical_record, 'visit_admit_urn' => $visit_admit};
    } else {
      if(IBEX::DB::_prepare_and_execute($self, $db, $sql, 1, @_)) {
        $res = $self->{ 'sth' }->fetchrow_hashref;
        IBEX::DB::finish($self);
      }
      return $res;
    }
  };

  local *IBEX::LIB06::time_to_reg = sub { return 0; };
  $ret = IBEX::LIB06::_on_medrec_change(1, $SITE, $IBEX, $medrec, $newmedrec);
  is($DB->select_row($unit_sql, $IBEX, $SITE)->{'unit'}, '', 'pat.unit is still clear');
  is($ret, 0, 'Failure return from _on_medrec_change');

  $medical_record = '1saad';
  $ret = IBEX::LIB06::_on_medrec_change(1, $SITE, $IBEX, $medrec, $newmedrec);
  is($DB->select_row($unit_sql, $IBEX, $SITE)->{'unit'}, '', 'pat.unit is still clear');
  is($ret, 0, 'Failure return from _on_medrec_change');

  local *IBEX::LIB06::time_to_reg = sub { return 1; };
  $visit_admit = 'as98a';
  $ret = IBEX::LIB06::_on_medrec_change(1, $SITE, $IBEX, $medrec, $newmedrec);
  is($DB->select_row($unit_sql, $IBEX, $SITE)->{'unit'}, $medical_record, 'pat.unit is set correctly');
  is($ret, 1, 'Success return from _on_medrec_change');
};

# Now really test on_id_change, attempting to verify the actions of _prev_visit_lookup.
IBEX::LIB06::clear_cache();

# First the patient does not exist, so we get a simple return.
my ($idfield, $id, $site, $ibex, $root, $user) = @_;
is(IBEX::LIB06::_prev_visit_lookup('medrec', $medrec, 'a', $IBEX, get_root(), 1), 1, 'True return from _prev_visit_lookup w/ bad data');

# Now add some test patients
pat_update({'readmit' => 'N', 'last_visit' => undef, 'id_image' => '', 'ibex' => $IBEX, 'site' => $SITE});
pat_update({'ord45' => '', 'ibex' => $IBEX, 'site' => $SITE});

# First using medrec
my $opts = $ORG->{'opts'};
substr($opts, IBEX::OrgOptions::VISIT_HIST_ID(), 1, IBEX::OrgOptions::MEDREC());
org_update({'siteshare' => 'N', 'oldpatient' => 1, 'opts' => $opts, 'status' => 'A', 'site' => $SITE});
my $hst_res = $DB->select_row('SELECT TOP 1 * FROM hst WHERE ibex<?', $IBEX);
my $days_back = 20;
$hst_res->{'site'} = $SITE;
$hst_res->{'medrec'} = $medrec;
$hst_res->{'ibex'} = IBEX::Time::subtract_days($days_back, $IBEX);
$hst_res->{'person'} = '';
$hst_res->{'acctnum'} = '';
my %hst_patient = %{$hst_res};
push(@inserts, {'table' => 'hst', 'data' => \%hst_patient});
table_insert('hst', \%hst_patient);

# At this point we have a previous visit, but the site is not using
# visit history sharing. That should not matter - we should get a previous visit.
my $chart_file = IBEX::CHART::get_chart_file($SITE, $hst_res->{'ibex'});
my $chart_dir = $chart_file;
$chart_dir =~ s/\d{14}\.txt$//;
IBEX::Utils::create_directory($chart_dir);

my $comment = 'This is a comment!';
open my $f, '>', $chart_file;
print $f "
20100511092410:2542:|1|TRIAGE|ADMISSION|^sTRANSPORT:^TRIAGEHEADER5=Carried&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20100511092410:2542:|1|TRIAGE|PATIENT|^sNAME:=Test, Vitals&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sPREFERRED LANGUAGE:=English&^sProtocols:=Kidney Stone Protocol&^sMedications:=No meds&^sLatex allergy:=Maybe&^sDomestic Violence:=Other&^sLanguage Barrier:=Blind&^sIsolation:=TB&^sAdmissions:=Bed Acknowledged&^sCash:=Not Applicable&^sMEDICAL RECORD NUMBER:=234523452901237198y&^sPATIENT HAS WITHDRAWN CONSENT:=Y
20100511092410:2542:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20100511092410
20100511092410:2542|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20100604192316:2542|5|ADMIN|CHART VIEW|
20100604193152:2542|5|ADMIN|CHART VIEW|
20100604193200:2542|5|ADMIN|CHART VIEW|
20100622103009:2542:|215|AMBULANCE|AMBULANCE|^sAmbulance:=Tue Jun 22, 2010 10:30&^sComment:=Test
20100622103028:2542|13|ADMIN|MERGE|^D=Ambulance Tue Jun 22, 2010 10:30
20100720075352:1|5|ADMIN|CHART VIEW|^C=XML view
20120717074735:2542|213|ADMIN|PATIENT NOTE|^C=$comment
20100622103009:2542:::I|213|ADMIN|PATIENT NOTE|^C=This is an inactive comment!
20120717074741:2542|5|ADMIN|CHART VIEW|
";
close $f;

visit_check($SITE, $IBEX, 'N', undef, '');
IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, 1, $medrec);
visit_check($SITE, $IBEX, 'Y', $days_back, 'Y');
my $last_line = last_chart_line(IBEX::CHART::get_chart_file($SITE, $IBEX));
like($last_line, qr/\Q$comment/, 'Comment from previous visit written to current chart file');
like(last_chart_line($chart_file), qr/\QCHART VIEW/, 'Previous visit chart file unchanged');
unlink $chart_file;

# Now move the previous visit to a different site that is not sharing with us.
IBEX::LIB06::clear_cache();
my $other_site = 2;
$DB->execute('UPDATE hst SET site=?, id_image=? WHERE ibex=? AND site=?', $other_site, 'Y', $hst_res->{'ibex'}, $SITE);
my $other_org = $DB->select_row('SELECT * FROM org WHERE site=?', $other_site);
org_update({'siteshare' => 'N', 'oldpatient' => 1, 'opts' => $other_org->{'opts'}, 'status' => 'A', 'site' => $other_site});
pat_update({'readmit' => 'N', 'last_visit' => undef, 'id_image' => '', 'ibex' => $IBEX, 'site' => $SITE});
visit_check($SITE, $IBEX, 'N', undef);
IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, 1, $medrec);
visit_check($SITE, $IBEX, undef, undef);

# Now let that site share, but we still don't share with them.
IBEX::LIB06::clear_cache();
org_update({'siteshare' => 'Y', 'oldpatient' => 1, 'opts' => $other_org->{'opts'}, 'status' => 'A', 'site' => $other_site});
pat_update({'readmit' => 'N', 'last_visit' => undef, 'id_image' => '', 'ibex' => $IBEX, 'site' => $SITE});
visit_check($SITE, $IBEX, 'N', undef);
IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, 1, $medrec);
visit_check($SITE, $IBEX, undef, undef);

# Yay! Now everybody shares!
IBEX::LIB06::clear_cache();
org_update({'siteshare' => 'Y', 'oldpatient' => 1, 'opts' => $opts, 'status' => 'A', 'site' => $SITE});
pat_update({'readmit' => 'N', 'last_visit' => undef, 'id_image' => '', 'ibex' => $IBEX, 'site' => $SITE});
visit_check($SITE, $IBEX, 'N', undef);
IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, 1, $medrec);
visit_check($SITE, $IBEX, 'Y', $days_back);

# Now change the patient's visit to be too far in the past
IBEX::LIB06::clear_cache();
my $further_back = 365;
my $last_visit = ($days_back + $further_back);
my $new_ibex = IBEX::Time::subtract_days($further_back, $hst_res->{'ibex'});
$DB->execute('UPDATE hst SET ibex=? WHERE ibex=? AND site=?', $new_ibex, $hst_res->{'ibex'}, $other_site);
pat_update({'readmit' => 'N', 'last_visit' => undef, 'id_image' => '', 'ibex' => $IBEX, 'site' => $SITE});
visit_check($SITE, $IBEX, 'N', undef);
IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, 1, $medrec);
visit_check($SITE, $IBEX, 'N', $last_visit);

# Now set oldpatient to 0 for the current site, which should look at all history
# and set the flag even though the patient's first visit site only goes back 1
# month for sharing. Also include an id image check/copy.
my $chart_file = IBEX::CHART::get_chart_file($other_site, $new_ibex);
my $chart_dir = $chart_file;
$chart_dir =~ s/\d{14}\.txt$//;
IBEX::Utils::create_directory($chart_dir);

my $jpg_file = $chart_dir . $new_ibex . '.jpg';
open my $jpg, '>', $jpg_file;
print $jpg 'JPG content';
close $jpg;

IBEX::LIB06::clear_cache();
org_update({'siteshare' => 'Y', 'oldpatient' => 0, 'opts' => $opts, 'status' => 'A', 'site' => $SITE});
pat_update({'readmit' => 'N', 'last_visit' => undef, 'id_image' => '', 'ibex' => $IBEX, 'site' => $SITE});
visit_check($SITE, $IBEX, 'N', undef);
IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, 1, $medrec);
visit_check($SITE, $IBEX, 'Y', $last_visit, undef, 'Y');
unlink $jpg_file;

# Now there is no previous visit, which means last_visit in pat should get cleared out.
$DB->execute('DELETE FROM hst WHERE ibex=? AND site=?', $new_ibex, $other_site);
pat_update({'readmit' => 'N', 'last_visit' => $last_visit, 'id_image' => '', 'ibex' => $IBEX, 'site' => $SITE});
visit_check($SITE, $IBEX, 'N', $last_visit);
IBEX::LIB06::on_id_change($USER, $SITE, $IBEX, 1, $medrec);
visit_check($SITE, $IBEX, undef, undef);

# Now using person ID
substr($opts, IBEX::OrgOptions::VISIT_HIST_ID(), 1, IBEX::OrgOptions::PERSON_ID());
org_update({'siteshare' => 'N', 'oldpatient' => 1, 'opts' => $opts, 'status' => 'A', 'site' => $SITE});

# Test on_data_change
# No data - nothing should change
my $results = IBEX::LIB06::on_data_change(undef, undef, 1);
foreach my $item (keys(%{$results})) {
  foreach my $part (keys(%{$results->{$item}})) {
    my @values = grep { /\S/ } @{ $results->{$part} };
    ok(!@values, "Return list '$item->$part' is empty");
  }
}

my $IBEX = substr(IBEX::Time::add_days(10), 0, 8) . '235959';

$PAT->{'ibex'}                   = $IBEX;
$PAT->{'ambulance_time_display'} = 'ambulance_time_display';
$PAT->{'callin_time_display'}    = 'callin_time_display';
$PAT->{'greet_time_display'}     = 'greet_time_display';
$PAT->{'greetuser'}              = 1;
$PAT->{'gender'}                 = 'M';

# Matching data - nothing should change
my (%old_patient_data, %new_patient_data);
foreach (keys(%{$PAT})) {
  my $new_val = (/anycode\d/ || /language/ || /race/ || /paycode/ || /ethnicity/ || $PAT->{$_} =~ /^\d+$/) ? $PAT->{$_} : $_;
  $old_patient_data{$_} = $new_val;
  $new_patient_data{$_} = $new_val;
}

# Make up a new blank chart for this patient
my $chart_file = IBEX::CHART::get_chart_file($SITE, $PAT->{'ibex'});
my $chart_dir = $chart_file;
$chart_dir =~ s/\d{14}\.txt$//;
IBEX::Utils::create_directory($chart_dir);

open my $f, '>', $chart_file;
print $f '', "\n";
close $f;

my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
ok(!@{ $results->{'data_changes'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } &&
   !@{ $results->{'add_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } &&
   !@{ $results->{'data_changes'}->{IBEX::LIB06::COMPLAINT_IDENTIFIER()} } &&
   !@{ $results->{'add_lines'}->{IBEX::LIB06::COMPLAINT_IDENTIFIER()} }, 'No data changes or new lines with matching data');

my %triage_patient_data = %old_patient_data;
$triage_patient_data{'broselow'} = 2;
delete $triage_patient_data{'ibex'};

my $triage_results = IBEX::LIB06::on_data_change({'ibex' => $old_patient_data{'ibex'}, 'site' => $SITE}, \%triage_patient_data, $USER);

# Name
$new_patient_data{'fname'} = '';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
ok(!@{ $results->{'add_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && !@{ $results->{'replace_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && (!grep { defined $_ } @{ $results->{'inactives'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} }), "No add, replace, or inactivate lines w/o original data");
find_in_data_changes($results, qr/Name:\s+/, 'Data change has name item');

$new_patient_data{'mname'} = '';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
ok(!@{ $results->{'add_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && !@{ $results->{'replace_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && (!grep { defined $_ } @{ $results->{'inactives'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} }), "No add, replace, or inactivate lines w/o original data");
find_in_data_changes($results, qr/Name:\s+/, 'Data change has name item');

$new_patient_data{'lname'} = '';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
ok(!@{ $results->{'add_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && !@{ $results->{'replace_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && (!grep { defined $_ } @{ $results->{'inactives'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} }), "No add, replace, or inactivate lines w/o original data");
find_in_data_changes($results, qr/Name:\s+/, 'Data change has name item');

$new_patient_data{'suffix'} = '';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
ok(!@{ $results->{'add_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && !@{ $results->{'replace_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && (!grep { defined $_ } @{ $results->{'inactives'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} }), "No add, replace, data change, inactivate lines w/o new & original data");
find_in_data_changes($results, qr/Name:\s+/, 'Data change does not have name item', 1);

# Age/DOB
$new_patient_data{'dob'} = '';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=Age:\s*\(none\)/i, 'Found removal of age');
find_in_data_changes($results, qr/\^s=Date of birth:\s*\(none\)/i, "Found removal of DOB");
ok(!@{ $results->{'add_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && !@{ $results->{'replace_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} } && (!grep { defined $_ } @{ $results->{'inactives'}->{IBEX::LIB06::PATIENT_IDENTIFIER()} }), "No add, replace, data change, inactivate lines w/o new & original data");
foreach my $days_back (1, 100, 1000, 10000) {
  my $new_dob = substr(IBEX::Time::subtract_days($days_back), 0, 8);
  $new_patient_data{'dob'} = $new_dob;
  my ($age, $ageunits) = IBEX::Age::dob($new_patient_data{'dob'}, $new_patient_data{'ibex'});
  $ageunits = '' if $ageunits eq 'Y';
  my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
  my $dob     = IBEX::Time::date2str($new_patient_data{'dob'});
  find_in_data_changes($results, qr/\^s=Age:\s*\Q$age$ageunits/i, "Found new age: $age$ageunits");
  find_in_data_changes($results, qr/\^s=Date of birth:\s*\Q$dob/i, "Found new DOB: $dob");
}

# Gender
$new_patient_data{'gender'} = '';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=Gender:\s*\(none\)/i, 'Found removal of gender');
foreach('M', 'F', 'U', 'O') {
  $new_patient_data{'gender'} = $_;
  my $patient = IBEX::Patient->new({'ibex' => \%new_patient_data});
  my $new_gender = $patient->get_gender(1);
  my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
  find_in_data_changes($results, qr/\^s=Gender:\s*\Q$new_gender/i, "Found new gender: $new_gender");
}
$new_patient_data{'gender'} = '';

# Ambulance/Greet/Call In should not change and thus no patient data changes
# TODO: Possible bug here...  Deleting one of these writes a ^s=: (none) data
# change entry.  Not possible to delete them within the system, so maybe we
# don't care.
my @data_changes = @{$results->{'data_changes'}->{IBEX::LIB06::PATIENT_IDENTIFIER()}};

# This is just done so that chart_writer values match between old and new. The output
# is not affected by chart_writer in this case, so it's fine.
foreach(@data_changes) {
  $_->chart_writer('s');
}

# Ambulance
delete $new_patient_data{'ambulance_time_display'};
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
my @new_data_changes = grep { $_->get_text() ne '^s=: (none)' } @{$results->{'data_changes'}->{IBEX::LIB06::PATIENT_IDENTIFIER()}};
$_->chart_writer('s') foreach(@new_data_changes);
is_deeply(\@data_changes, \@new_data_changes, "No data change entries for change to ambulance");

# Greet
delete $new_patient_data{'greet_time_display'};
delete $new_patient_data{'greetuser'};
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
my @new_data_changes = grep { $_->get_text() ne '^s=: (none)' } @{$results->{'data_changes'}->{IBEX::LIB06::PATIENT_IDENTIFIER()}};
$_->chart_writer('s') foreach(@new_data_changes);
is_deeply(\@data_changes, \@new_data_changes, "No data change entries for change to greet");

# Call In
delete $new_patient_data{'callin_time_display'};
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
my @new_data_changes = grep { $_->get_text() ne '^s=: (none)' } @{$results->{'data_changes'}->{IBEX::LIB06::PATIENT_IDENTIFIER()}};
$_->chart_writer('s') foreach(@new_data_changes);
is_deeply(\@data_changes, \@new_data_changes, "No data change entries for change to callin");

# Language
delete $new_patient_data{'language'};
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=Preferred Language:\s*\(none\)/i, 'Did not find removal of language', 1);

# Triage Transport from an interface
my $adt_message_id = '84673mnmf7f';
my $adt_timestamp  = IBEX::Time::timestamp();
my $adt_timestamp_string = IBEX::Time::date2str($adt_timestamp, undef, 1);
delete $new_patient_data{'ttranscode'};
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER, undef, $adt_message_id, $adt_timestamp);
like(last_chart_line($chart_file), qr/^\d{14}:$USER.*\Q|9|ADMIN|PATIENT DATA CHANGE|^s=$adt_message_id by Interface\E.*\Q^s=ADT Timestamp: $adt_timestamp_string/, 'Found ADT information for change made by interface');

$new_patient_data{'ttranscode'} = 'FOO';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER, undef, $adt_message_id);
like(last_chart_line($chart_file), qr/^\d{14}:$USER.*\Q|9|ADMIN|PATIENT DATA CHANGE|^s=$adt_message_id by Interface/, 'Found ADT information for change made by interface');

$adt_timestamp = 1340716500;
$adt_timestamp_string = IBEX::Time::date2str(IBEX::Time::timestamp($adt_timestamp));
$new_patient_data{'ttranscode'} = 'BAR';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER, undef, $adt_message_id, $adt_timestamp);
like(last_chart_line($chart_file), qr/^\d{14}:$USER.*\Q|9|ADMIN|PATIENT DATA CHANGE|^s=$adt_message_id by Interface\E.*\Q^s=ADT Timestamp: $adt_timestamp_string/, 'Found ADT information for change made by interface with epoch time');

$adt_timestamp = 'akjd';
$new_patient_data{'ttranscode'} = 'FOOBAR';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER, undef, $adt_message_id, $adt_timestamp);
like(last_chart_line($chart_file), qr/^\d{14}:$USER.*\Q|9|ADMIN|PATIENT DATA CHANGE|^s=$adt_message_id by Interface/, 'Found ADT information for change made by interface with invalid time');

# Complaint
my $ft_complaint = 'Grumpy';
$new_patient_data{'complaint'} = $ft_complaint;
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
check_complaint($results, qr/\^s=Complaint:\s*\Q$ft_complaint/, 'Found updated FT complaint');

my @structured_complaints;
my $sql = 'SELECT name,status FROM cde WHERE type=? AND status=? AND site=?';
foreach('A', 'Z', 'B', 'G', 'I', 'K', 'O', 'P') {
  my $res = $DB->select_row($sql, 'P', $_, $ORG->{'complaintcs'});
  push(@structured_complaints, $res) if ($res->{'name'} =~ /\S/);
}
foreach my $comp (@structured_complaints) {
  $new_patient_data{'complaint'} = $comp->{'name'};
  my $structured_comp = IBEX::Escape::chart_escape($comp->{'name'});
  my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
  check_complaint($results, qr/\^s=Complaint:\s*\Q$structured_comp/, 'Found updated structured complaint');
  my $ord_sql = 'SELECT ord10,ibex FROM pat WHERE ibex=? AND site=?';
  my $def_res = {'ibex' => $IBEX, 'ord10' => ($comp->{'status'} ne 'A' ? $comp->{'status'} : '')};
  my $res = $DB->select_row($ord_sql, $IBEX, $SITE);
  $res = $def_res unless $res->{'ibex'}; # Patient no longer on the MTB
  if ($comp->{'status'} ne 'A') {
    is($res->{'ord10'}, $comp->{'status'}, 'pat.ord10 updated with complaint color');
    $new_patient_data{'complaint'} = '';
    $old_patient_data{'complaint'} = '';
    my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
    my $res = $DB->select_row($ord_sql, $IBEX, $SITE);
    unlike($res->{'ord10'}, qr/\S/, 'pat.ord10 had complaint color cleared when complaint was removed');
  } else {
    is($res->{'ord10'}, '', 'pat.ord10 had complaint color cleared when no color was assigned');
  }
}

# Height
$new_patient_data{'height'} = $old_patient_data{'height'} + 30;
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=Height\/Length:\s*$new_patient_data{'height'}cm/i, 'Found height change');

$old_patient_data{'height'} = 0;
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=Height\/Length:\s*$new_patient_data{'height'}cm/i, 'Found height change');

$old_patient_data{'height'} = 10;
$new_patient_data{'height'} = '';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=Height\/Length:\s*\Q(none)/i, 'Found height removal');

# Weight
$new_patient_data{'weight'} = $old_patient_data{'weight'} + 30;
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=KG Weight:\s*$new_patient_data{'weight'}/i, 'Found weight change');

$new_patient_data{'weight'} = -10;
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=KG Weight:\s*\Q10 (est.)/i, 'Found estimated weight change');

$new_patient_data{'weight'} = '';
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=KG Weight:\s*\Q(none)/i, 'Found weight removal');

$new_patient_data{'weight'} = 10;
$old_patient_data{'weight'} = -10;
my $results = IBEX::LIB06::on_data_change(\%old_patient_data, \%new_patient_data, $USER);
find_in_data_changes($results, qr/\^s=KG Weight:\s*$new_patient_data{'weight'}/i, 'Found estimated weight change');

# After testing all keys without original data, write original data to chart
# and retest.
open my $f, '>', $chart_file;
print $f IBEX::Time::timestamp() . ':' . $USER . '|1|TRIAGE|PATIENT' . $triage_results->{'add_lines'}->{IBEX::LIB06::PATIENT_IDENTIFIER()}->[0] . "\n";
close $f;

my %line_vals;
my $field_total = 32;
my @field_names = qw(
  lname fname mname suffix dob greetuser gender height weight broselow language
  race anycode1 anycode2 anycode3 anycode4 anycode5 anycode6 anycode7 anycode8
  ssn zip phone medrec acctnum person paycode admdoc attdoc refdoc withdraw
  risknotify ambulance_time_display greet_time_display callin_time_display ethnicity
);
if (substr($ORG->{'opts'}, IBEX::OrgOptions::DISPLAY_BMI(), 1) eq 'Y') {
  $field_total++;
  push(@field_names, 'bmi');
}

my $chart_line = $triage_results->{'data_changes'}->{IBEX::LIB06::PATIENT_IDENTIFIER()};
cmp_ok(scalar @{$chart_line}, '>=', $field_total, "All Triage data was written in chart line");
foreach (@{$chart_line}) {
  my $line = $_->get_text();
  $line =~ s/^\^s//;
  my ($name, $value) = split(/=/, $line, 2);
  next if (grep { $value eq $_ } @field_names);
  if ($name =~ /\w/) {
    $line_vals{$name} = $value;
  }
}

foreach my $key (keys(%line_vals)) {
  foreach (1 .. 8) {
    my $name = IBEX::Escape::chart_escape($ORG->{ 'anyname' . $_ });
    delete $line_vals{$key} if ($key eq "$name:");
  }
  foreach ("PAYMENT", "LANGUAGE", "RACE", "BROSELOW COLOR CODE", "TIME OF GREET", "PERSON ID", "AGE", "HEIGHT/LENGTH", "KG WEIGHT", "NAME", "DOB", "ACCOUNT NUMBER", "MEDICAL RECORD NUMBER", "TIME OF CALL IN", "ETHNICITY", "BMI", "PREFERRED LANGUAGE") {
    delete $line_vals{$key} if ($key =~ /^\Q$_/);
  }
}
unless(ok(!%line_vals, "No unexpected data left in triage line")) {
  diag("Where did " . join(', ', keys(%line_vals)) . " come from?");
}

sub check_complaint {
  my $results = shift;
  my $match = shift;
  my $message = shift;
  my $negate = shift;

  my $line = $results->{IBEX::LIB06::DATA_CHANGES()}->{IBEX::LIB06::COMPLAINT_IDENTIFIER()};
  if ($negate) {
    unlike($line->[0]->get_text(), $match, $message);
  } else {
    like($line->[0]->get_text(), $match, $message);
  }

  return;
}

sub cleanup {
  my $revert_org = shift;

  $DB->execute("DELETE FROM trx WHERE site=$SITE AND ibex='$IBEX' AND trxdate LIKE '$ts%'");
  $DB->execute("DELETE FROM fax WHERE site=1 AND usradd=$USER AND usrchange=$USER AND hospid LIKE 'tuamaaf%'");
  unlink $chart_file if (-e $chart_file);
  if ($revert_org) {
    foreach my $org ($ORG, $other_org) {
      next unless %{$org};
      my ($repid, $site) = delete @{$org}{'repid','site'};
      foreach(values %{$org}) {
        $_ = "$_";
        s/'/''/g;
      }
      my $sql = 'UPDATE org SET ' . join(', ', map { "$_='$org->{$_}'" } keys %{$org}) . ' WHERE site=?';
      $DB->execute($sql, $site);
      my $err = $DB->error();
      if ($err) {
        diag("Error restoring org settings: $err");
        diag($sql);
      }
    }
  }
  foreach(@inserts) {
    $DB->execute("DELETE FROM $_->{'table'} WHERE ibex=? AND site=?", $_->{'data'}->{'ibex'}, $_->{'data'}->{'site'});
  }
  foreach(@idx_inserts) {
    $DB->execute('DELETE FROM idx WHERE type=? AND id=? AND site=?', @{$_}{'type','id'}, $SITE);
  }
  foreach(@fax_inserts) {
    $DB->execute('DELETE FROM fax WHERE hospid=? AND last=? AND first=?', @{$_}{'hospid','last','first'});
  }
}

sub find_in_data_changes {
  my $results = shift;
  my $match   = shift;
  my $message = shift;
  my $negate  = shift;

  my $found;
  foreach(@{$results->{IBEX::LIB06::DATA_CHANGES()}->{IBEX::LIB06::PATIENT_IDENTIFIER()}}) {
    if ($_->get_text() =~ $match) {
      $found = 1;
      last;
    }
  }

  $found = !$found if $negate;
  ok($found, $message);

  unless($found) {
    diag("Results from " . join(', ', caller()));
    diag(Dumper($results->{IBEX::LIB06::DATA_CHANGES()}));
  }

  return;
}

sub last_chart_line {
  my $chart_file = shift;

  open my $f, '<', $chart_file;
  my @lines = <$f>;
  close $f;

  return $lines[-1];
}

sub org_update {
  my $info = shift;

  my $where = "site=$info->{'site'}";
  delete $info->{'site'};
  foreach my $col (keys %{$info}) {
    set_field('org', $where, $col, $info->{$col});
  }
}

sub pat_update {
  my $info = shift;

  my $where = "ibex='$info->{'ibex'}' AND site=$info->{'site'}";
  delete @{$info}{'ibex', 'site'};
  foreach my $col (keys %{$info}) {
    set_field('pat', $where, $col, $info->{$col});
  }
}


sub visit_check {
  my ($site, $ibex, $readmit, $last_visit, $ord45, $id_image) = @_;

  my $pat_res_sql = 'SELECT * FROM pat WHERE ibex=? AND site=?';
  my $res = $DB->select_row($pat_res_sql, $ibex, $site);

  my $line = (caller())[2];
  is($res->{'readmit'}, $readmit, 'Readmit flag matched expected from ' . $line);
  is($res->{'last_visit'}, $last_visit, 'Last visit value matched expected from ' . $line);
  if (defined($ord45)) {
    is($res->{'ord45'}, $ord45, 'ord45 value matched expected from ' . $line);
  }
  if (defined($id_image)) {
    is($res->{'id_image'}, $id_image, 'id_image value matched expected from ' . $line);
  }

  return;
}
