# Automated tests for IBEX::Drug::Order

use strict;
use Test::More 'no_plan';

*CORE::GLOBAL::exit = sub { if ((caller())[1] =~ /\Q$0/) { exit } };

cleanup();
END{ cleanup(); }

$SIG{INT}   = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM}  = sub { exit; };

use_ok('IBEX::Drug::Order');
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Org');
use_ok('IBEX::EMR');
use_ok('IBEX::Escape');
use_ok('IBEX::Patient');
use_ok('IBEX::Print');
use_ok('TestMethods');
use_ok('Data::Dumper');
use_ok('File::Copy');
require_ok('lib34.ibx');

# @print_output will always contain the latest printing results
# for this test.
my @print_output;
local *IBEX::Print::make_print = sub {
  my ($printer, $file, $b) = @_;

  @print_output = ();
  open my $f, '<', $file;
  while(<$f>) {
    chomp;
    s/^\s+//;
    s/\s+$//;
    push(@print_output, $_);
  }
  close $f;
};

my $SITE = 255;
my $USER = 1;
my $MEDREC = 'IDOT35t';

$IBEX::AUTH::USER = $USER;
$IBEX::AUTH::USER_SITE = $SITE;

my $IDB = IBEX::DB->create();
my %inserts;

my $stderr = redirect_stderr();

# Find a test patient and chart file
my $pat_info = get_test_patient({'site' => $SITE, 'ibex' => IBEX::Time::timestamp()})->get_all_fields();
my $ibex = $pat_info->{'ibex'};
set_field('pat', "ibex='$ibex'", 'medrec', '');
set_field('pat', "ibex='$ibex'", 'doctor', '');
set_field('pat', "ibex='$ibex'", 'weight', 0);
set_field('pat', "ibex='$ibex'", 'age', 0);
set_field('pat', "ibex='$ibex'", 'ageunits', '');
set_field('pat', "ibex='$ibex'", 'gender', '');
my $pat = IBEX::Patient->new($ibex);

my $OPTS = $IDB->select_row("SELECT opts FROM org WHERE site=?", $SITE)->{'opts'};
substr( $OPTS, 54, 1 ) = 'M';
set_field(
  'org',
  "site=$SITE",
  {
    'rxcustomid' => 'Custom RX ID',
    'opts' => $OPTS,
  }
);


my $chart_file = IBEX::EMR->new($SITE, $ibex, {'keep_raw_lines' => 1,});

# Store current chart content, write out sample content.
my @chart_content;
if ($chart_file) {
  @chart_content = $chart_file->get_raw_lines();
  unlink $chart_file->get_emr_file();
}

$chart_file = IBEX::EMR->new($SITE, $ibex, {'for_writing' => 1,});
$chart_file->write_lines(<DATA>);

# Test constructor
my $obj = IBEX::Drug::Order->new();
isa_ok($obj, 'IBEX::Drug::Order', 'Returned object');

# Test store_parm
my @flag_values = (
  {'input' => 'rw', 'attrib' => 'reprint',  'value' => 0},
  {'input' => 'rw', 'attrib' => 'reprint',  'value' => 1},
  {'input' => '',   'attrib' => 'write_rx', 'value' => 0},
  {'input' => 'w',  'attrib' => 'write_rx', 'value' => 1},
);
foreach(@flag_values) {
  $obj->store_parm($_->{'input'}, $_->{'value'});
  if ($_->{'value'}) {
    ok($obj->{$_->{'attrib'}}, "$_->{'attrib'} flag set");
  } else {
    ok(!$obj->{$_->{'attrib'}}, "$_->{'attrib'} flag not set");
  }
}

my $drug_data = random_drug();
my $good_ndc = $drug_data->{'ndc_code'};
my $bad_ndc  = 'no way this exists';

$obj->store_parm('ndc1', $good_ndc);
is($obj->{'rx'}->{1}->{'ndc'}, $good_ndc, "'ndc' value set");

my @direct_values = (
  {'input' => 'p',        'attrib' => 'ibex',     'value' => $ibex},
  {'input' => 'prn',      'attrib' => 'printer',  'value' => 3},
  {'input' => 'dest',     'attrib' => 'dest',     'value' => 4},
);
foreach(@direct_values) {
  $obj->store_parm($_->{'input'}, $_->{'value'});
  is($obj->{$_->{'attrib'}}, $_->{'value'}, "$_->{'attrib'} value set");
}

$obj->store_parm('ia', 0);
is($obj->{'inactivate'}, undef, 'No inactivations set yet');
$obj->store_parm('ia', '1A');
is($obj->{'inactivate'}, undef, 'No inactivations set yet');
$obj->store_parm('ia', 1);
ok($obj->{'inactivate'}{1}, 'Inactivations set');

ok(!@{$obj->{'extra_opts'}}, 'No extra options yet');
$obj->store_parm('extopts', 1);
isa_ok($obj->{'extra_opts'}, ref [], 'extra_opts');
is($obj->{'extra_opts'}->[0], 1, 'Extra option value stored');

foreach('pw', 'ps', 'pdea', 'prxc', 'pmln', 'pnpi', 'att_dea', 'att_mln', 'att_name', 'att_npi') {
  $obj->store_parm($_, 1);
  is($obj->{'print_opts'}{$_}, 1, "$_ stored for print_opts");
}

my @trailing_num_values = (
  {'input' => 'hidden_override_reason', 'attrib' => 'DRC_override'},
  {'input' => 'drc_status_',             'attrib' => 'DRC_status'},
  {'input' => 'drc_message_',            'attrib' => 'DRC_message'},
  {'input' => 'drc_percent_over_',       'attrib' => 'DRC_percent_over'},
);

foreach(@trailing_num_values) {
  my $input = $_->{'input'} . 'a';
  $input = $_->{'input'} . '1';
  $obj->store_parm($input, 2);
  is($obj->{'rx'}->{'1'}->{$_->{'attrib'}}, 2, "Stored $input value");
}

my @notes_tests = (
  'A^B^C
  ',
  'AB


  C',
);
foreach(@notes_tests) {
  my $expected = _note_edit($_);
  $obj->store_parm('t', $_);
  is($obj->{'notes'}, $expected, 'Stored edited notes value');
}

$obj->store_parm('override_ABC+DEF', 1);
is($obj->{'rx'}->{'ABC'}->{'overrides'}{'DEF'}->[0], 1, 'Override value stored');

$obj->store_parm('othertext_G+H', "  ");
ok(!exists $obj->{'rx'}->{'G'}->{'overrides'}{'H'}, "Did not store empty othertext override");

$obj->store_parm('othertext_G+H', "");
ok(!exists $obj->{'overrides'}{'G'}{'H'}, "Did not store empty othertext override");

$obj->store_parm('othertext_G+H', 'A    B');
is($obj->{'rx'}->{'G'}->{'overrides'}{'H'}->[0], 'A    B', "Stored edited othertext override");

clear_object($obj);

my $val = IBEX::Drug::Order::RECALL_ORDER() . 'ABC';
$obj->store_parm('w', $val);
ok($obj->{'recall_drug_ordered'}, 'recall_drug_ordered flag set');
is($obj->{'rx_order'}->[0]->{'rxr_num'}, 'ABC', 'rxr_num set');
is($obj->{'rx_order'}->[0]->{'override_id'}, $val, 'override_id set');
ok(!$obj->{'handheld'}, 'Handheld flag not set');

$val = IBEX::Drug::Order::RXL_DRUG_ORDER() . '123';
$obj->store_parm('w', $val);
is($obj->{'rx_order'}->[1]->{'rxl_num'}, '123', 'rxl_num set');
is($obj->{'rx_order'}->[1]->{'override_id'}, $val, 'override_id set');
is($obj->{'user_rxl_id'}->[0], '123', 'rxl_num added to user_rxl_id');
ok(!$obj->{'handheld'}, 'Handheld flag not set');

$val = IBEX::Drug::Order::RXL_GROUP_ORDER() . 'A+B';
$obj->store_parm('w', $val);
is($obj->{'rx_order'}->[2]->{'rxl_num'}, 'A', 'rxl_num set');
is($obj->{'rx_order'}->[2]->{'override_id'}, 'B', 'override_id set');

$val = IBEX::Drug::Order::OTHER_ORDER() . 'DEF';
$obj->store_parm('w', $val);
is($obj->{'rx_order'}->[3]->{'other_sel'}, $val, 'other_sel set');

$obj->store_parm('w2', IBEX::Drug::Order::RECALL_ORDER());
ok($obj->{'handheld'}, 'Handheld flag set');

# Test place_order
my $rxtemplate = get_root() . 'inc\\' . $SITE . '\\rxtemplate';
unlink "$rxtemplate.pdf";
unlink "$rxtemplate.txt";

my $org = IBEX::Org->new($SITE);
my $drs = $IDB->select_row('SELECT * FROM drs WHERE num=?', $USER);
$drs->{'site'} = $SITE;

my $hold_file = $org->get_field('root') . 'temp\\rxhold';
open my $hold, '>', $hold_file;
close $hold;
ok(-e $hold_file, 'Created rx hold file');
is($obj->place_order($IDB, $org, $drs, $USER, $pat), undef, 'place_order failed during drug database update');
ok(unlink($hold_file), 'Removed rx hold file');

my $expected_notes = 'These are my rx notes. I wrote them here because I have terrible handwriting';
my $unexpected_notes = 'I mistyped this. NOBODY SHOULD SEE IT!';

# Test order inactivation
my $dateadd = IBEX::Time::timestamp_no_seconds();
my $rx_name = 'Coumadin : Powder For Injection : 5 mg : Intravenous';
my $rx_losecs = IBEX::Time::diff_seconds($ibex) + int(rand(1000));
my $rx = {
  'ibex'       => $ibex,
  'site'       => $SITE,
  'usr'        => $USER,
  'losecs'     => $rx_losecs,
  'sysdate'    => $dateadd.'00',
  'chgdate'    => $dateadd,
  'status'     => 'A',
  'ndc'        => '00059032435',
  'name'       => $rx_name,
  'form_id'    => '3625',
  'drug_id'    => 'd00022',
  'drug_cat'   => '262',
  'dose'       => '1',
  'unit'       => 'tab',
  'schedule'   => '1X7',
  'dispense'   => '5',
  'substitute' => 'N',
  'refills'    => '5',
  'notes'      => $expected_notes,
  'short_notes' => '',
  'opt_notes'  => '',
};
my $rx2_name = 'Acetaminophen : Liquid : 12 L : Intravenous';
my $rx2_losecs = IBEX::Time::diff_seconds($ibex) + int(rand(1000));
my $rx2 = {
  'ibex'       => $ibex,
  'site'       => $SITE,
  'usr'        => ($USER + 2),
  'losecs'     => $rx2_losecs,
  'sysdate'    => $dateadd.'10',
  'chgdate'    => $dateadd,
  'status'     => 'A',
  'ndc'        => '00059032435',
  'name'       => $rx2_name,
  'form_id'    => '3625',
  'drug_id'    => 'd00023',
  'drug_cat'   => '263',
  'dose'       => 'NO_BUENO',
  'unit'       => 'tab',
  'schedule'   => 'Forevs',
  'dispense'   => 'ZOMG_WTF',
  'substitute' => 'N',
  'refills'    => '5',
  'notes'      => $unexpected_notes,
  'short_notes' => '',
  'opt_notes'  => '',
};
foreach ($rx, $rx2) {
  push(@{$inserts{'rx'}}, $_);
  table_insert('rx', $_);
}

# No inactivation param - nothing happens
$obj->store_parm('p', $ibex);
my $curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'A', 'Prescription is currently active');
delete $obj->{'inactivate'};
$obj->place_order($IDB, $org, $drs, $USER, $pat);
$curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'A', 'Prescription is still active, presumably because we did not request to inactivate it.');

# Inactivation param without chart entry - nothing happens
$obj->store_parm('ia', $rx_losecs);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
$curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'A', 'Prescription is still active, presumably because a corresponding entry for it was not found in the chart');

# Inactivation param with incorrect chart entry - nothing happens
my $chart_line = {
  'sys_time' => IBEX::Time::timestamp(),
  'user'     => $USER,
  'losecs'   => $rx2_losecs,
  'nct'      => IBEX::EMR::NCT_PRESCRIPTION(),
  'section'  => IBEX::EMR::SECT_RX(),
  'part'     => $rx2_name,
};
$chart_file->write_lines($chart_line);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
$curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'A', 'Prescription is still active, presumably because a corresponding entry for it was not found in the chart');

# Inactivation param with incorrect chart entry - nothing happens
$chart_line->{'user'} = ($USER + 2);
$chart_line->{'losecs'} = $rx_losecs;
$chart_file->write_lines($chart_line);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
$curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'A', 'Prescription is still active, presumably because this user did not make the chart entry');

# Inactivation param with incorrect chart entry - nothing happens
$chart_line->{'user'} = $USER;
$chart_line->{'nct'}++;
$chart_file->write_lines($chart_line);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
$curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'A', 'Prescription is still active, presumably because the nct number for the entry is wrong');

# Finally, correct inactivation param and chart entry. Inactivation should work.
$chart_line->{'nct'}--;
$chart_file->write_lines($chart_line);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
$curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'I', 'Prescription is inactive now that a corresponding chart entry was matched properly');
my $EMR = IBEX::EMR->new($SITE, $ibex);
my @matches = (grep { $_->{'losecs'} == $rx_losecs && $_->{'user'} == $USER } @{$EMR->get_active_emr_lines(IBEX::EMR::NCT_PRESCRIPTION())});
is(@matches, 0, 'No active chart entry found for prescription that was inactivated');

# Rewrite the chart with just the one entry and make sure that inactivation
# fails if the entry has been signed.
erase_chart();
$chart_file->write_lines($chart_line);
my $signature = {
  'sys_time' => IBEX::Time::timestamp(),
  'user'     => $USER,
  'losecs'   => $rx2_losecs,
  'nct'      => IBEX::EMR::NCT_DIG_SIG(),
  'section'  => IBEX::EMR::SECT_ADMIN(),
  'part'     => 'DIGITAL SIGNATURE',
};
$chart_file->write_lines($signature);
$chart_file->reload_emr();
$IDB->execute('UPDATE rx SET status=? WHERE ibex=? AND site=? AND losecs=?', 'A', $ibex, $SITE, $rx_losecs);
$curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'A', 'Prescription is currently active');
$obj->place_order($IDB, $org, $drs, $USER, $pat);
$curr_rx = get_rx($rx_losecs);
is($curr_rx->{'status'}, 'A', 'Prescription is still active, presumably because its entry in the chart has been signed');
my @matches = (grep { $_->{'losecs'} == $rx_losecs && $_->{'user'} == $USER }
               @{$chart_file->get_active_emr_lines(IBEX::EMR::NCT_PRESCRIPTION())});
is(@matches, 1, 'One active chart entry found for signed prescription');

# Done testing inactivation. Now try other actions, first with an invalid
# ibex number, by changing to a different site but keeping the same ibex
# number.
my $out = redirect_stdout();
delete $obj->{'inactivate'};
my $other_site = $IDB->select_row('SELECT site FROM org WHERE status=? AND site<>?', 'A', $ibex, $SITE)->{'site'};
if ($other_site) {
  $drs->{'site'} = $other_site;
  $obj->place_order($IDB, $org, $drs, $USER, $pat);
  like(${$out}, qr/ibex00\.ibx.+&t=K/, 'Got parrot error for use of ibex number that cannot be found');
} else {
  diag("Could not find a different test site number to use. A minor test was not run.");
}
$drs->{'site'} = $SITE;

# Now make sure the patient's address is pulled from
# ibex..adr if the patient has a medrec.
delete $obj->{'dest'};
$out = redirect_stdout();
my $adr_entry = {
  'addr1'   => '9550 West Higgins Road',
  'addr2'   => 'Suite 1100',
  'city'    => 'Rosemont',
  'state'   => 'IL',
  'zip'     => '60018',
  'county'  => 'Cook',
  'h_phone' => '847-720-9000',
  'w_phone' => '800-847-1234',
  'site'    => $SITE,
  'medrec'  => $MEDREC,
  'datechg' => $dateadd,
};
table_insert('adr', $adr_entry);
push(@{$inserts{'adr'}}, $adr_entry);
foreach(keys %{$adr_entry}) {
  next if ($_ =~ /^(?:zip|site|medrec)$/);
  ok(!exists $obj->{'patient'}->{$_}, "ibex..adr.$_ not found for patient without medrec");
}
set_field('pat', "ibex='$ibex'", 'medrec', $MEDREC);
$pat = IBEX::Patient->new($ibex);
$obj->store_parm('p', $ibex);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
foreach(keys %{$adr_entry}) {
  next if $_ eq 'datechg';
  is($obj->{'adr_info'}->{$_}, $adr_entry->{$_}, "ibex..adr.$_ stored and correct for patient with medrec");
}

# Initial testing needs to be done with a non-P ptype device. Create one for us to use.
my $prn_desc = 'Test Printer 4 IBEX_Drug_Order';
my $dvc = {
  'ptype'     => 'C',
  'site'      => $SITE,
  'status'    => 'Y',
  'type'      => 'W',
  'address'   => get_root() . 'temp',
  'dname'     => 1,
  'descrip'   => $prn_desc,
  'tray'      => '',
  'rx'        => '',
  'form'      => '',
  'dis'       => '',
  'ord'       => '',
  'pfunction' => 'P',
  'charthem'  => '06020000',
  'formhem'   => '06020000',
  'debug'     => 'N',
  'vdevice'   => '',
  'location'  => '',
};
table_insert('dvc', $dvc);
push(@{$inserts{'dvc'}}, $dvc);
my $prn_num = $IDB->select_row('SELECT * FROM dvc WHERE descrip=? AND site=?', $prn_desc, $SITE)->{'num'};
set_field('dvc', "num=$prn_num", 'ptype', 'C');
delete $obj->{'pdf'};

# Check post-processing redirect
is(${$out}, undef, 'Nothing written to STDOUT after processing inputs');

$out = redirect_stdout();
my $dest = 'index.mpex';
$obj->store_parm('dest', $dest);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
like(${$out}, qr/Location\s*:\s*\Q$dest/, "Redirect header printed with 'dest' set");

# Check reprint line written to chart
clear_object($obj);
erase_chart();

delete $obj->{'reprint'};
$obj->store_parm('rw', $rx_losecs);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
diag ( $chart_file->get_emr_file() );
$chart_file->reload_emr();
my @lines = grep {exists $_->{'user'}} @{$chart_file->get_emr_lines()};
diag ( "ibex = $ibex, -  INFO", join('', map {$chart_file->change_to_emr_line($_) . "\n";} @lines) );
is(@lines, 1, 'One line in chart for entry and one line for notes');

my $line = $lines[0];
my @rx_parts = split(/ : /, $rx_name);
my $exp_part = (shift @rx_parts) . ' (REPRINT)';
my $exp_user = $USER;
my $match_data = join(' : ', @rx_parts);
$match_data =~ tr/ / /s;
is($line->{'part'}, $exp_part, 'Chart line part for reprint looks correct');
is($line->{'user'}, $exp_user, 'Chart line user for reprint looks correct');
is($line->{'losecs'}, $rx_losecs, 'Chart line losecs for reprint looks correct');
$line->{'data'} = IBEX::Escape::chart_unescape($line->{'data'});
like($line->{'data'}, qr/\Q$match_data\E/, "Found the rest of the prescription name in the chart line data");
like($line->{'data'}, qr/\Q*** 1 ***\E/, "Found expected quantity in chart line data");

# TODO here: Check content in @print_output
# Now test with an rx that had notes
my $i_chart_line = {
  'sys_time' => IBEX::Time::timestamp(),
  'user'     => $USER,
  'losecs'   => $rx_losecs,
  'nct'      => IBEX::EMR::NCT_PRESCRIPTION(),
  'section'  => IBEX::EMR::SECT_RX(),
  'part'     => 'NOTES',
  'status'   => 'I',
  'data'     => "^s=$unexpected_notes",
};
my $chart_line = {
  'sys_time' => IBEX::Time::timestamp(),
  'user'     => $USER,
  'losecs'   => $rx_losecs,
  'nct'      => IBEX::EMR::NCT_PRESCRIPTION(),
  'section'  => IBEX::EMR::SECT_RX(),
  'part'     => 'NOTES',
  'data'     => "^s=$expected_notes",
};
my $o_chart_line = {
  'sys_time' => IBEX::Time::timestamp(),
  'user'     => $USER,
  'losecs'   => $rx2_losecs,
  'nct'      => IBEX::EMR::NCT_PRESCRIPTION(),
  'section'  => IBEX::EMR::SECT_RX(),
  'part'     => 'NOTES',
  'data'     => "^s=$unexpected_notes",
};
$chart_file->write_lines($i_chart_line);
$chart_file->write_lines($chart_line);
$chart_file->write_lines($o_chart_line);
clear_object($obj);
delete $obj->{'reprint'};
$obj->store_parm('rw', $rx_losecs);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
find_in_print($expected_notes);
find_in_print($unexpected_notes, 1);

# TODO: More print content matching
$line->{'data'} = IBEX::Escape::chart_unescape($line->{'data'});
like($line->{'data'}, qr/\Q$match_data\E/, "Found the rest of the prescription name in the chart line data");
like($line->{'data'}, qr/\Q*** $rx->{'dose'} ***\E/, "Found expected quantity in chart line data");

# Do more reprints and make sure the printer gets set, if provided.
delete $obj->{'printer'};
$obj->place_order($IDB, $org, $drs, $USER, $pat);
my $set_prn = $IDB->select_row('SELECT rxprn FROM drs WHERE num=?', $USER)->{'rxprn'};
is($set_prn, $drs->{'rxprn'}, 'drx.rxprn not changed when object printer not provided');

my $prn = 100;
$drs->{'rxprn'} = 0;
set_field('drs', "num=$USER", 'rxprn', 0);
$obj->store_parm('prn', $prn);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
my $set_prn = $IDB->select_row('SELECT rxprn FROM drs WHERE num=?', $USER)->{'rxprn'};
is($set_prn, $prn, 'drs.rxprn set to expected value when reprinting');

# Now do a regular print
delete @{$obj}{'reprint','add_quick_list','user_rxl_id','recall_drug_ordered'};

my $out = redirect_stdout();
$obj->store_parm('w', IBEX::Drug::Order::SEARCH_ORDER());
$obj->store_parm('ndc', $bad_ndc);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
like(${$out}, qr/ibex00\.ibx.+&t=K/, 'Got parrot error for attempt to print Rx using bad NDC');

# Test trx.type='V' entry writing
my %services = (
  'ALLERGY'  => 260,
  'MINOR'    => 270,
  'MODERATE' => 280,
  'SEVERE'   => 290,
);
my @drugs;
while(my $res = $IDB->select_rows('SELECT TOP 100 brand_description FROM vantagerx..ndc_denorm WHERE brand_description>? ORDER BY NEWID()', '')) {
  push(@drugs, $res->{'brand_description'});
}
# This should end up storing trx.type='V' entries for each 'drugs' list item
foreach my $react ('ALLERGY REACTION', 'MINOR INTERACTION', 'MODERATE INTERACTION', 'SEVERE INTERACTION', 'FOO') {
  my $test_id = IBEX::Drug::Order::SEARCH_ORDER() . 'testing';
  my $react_type = (split(/\s+/, $react))[0];
  clear_object($obj);
  erase_chart();
  $obj->store_parm('w', $test_id);
  $obj->store_parm('ndc' . $test_id, $good_ndc);
  $IDB->execute('DELETE FROM trx WHERE type=? AND ibex=? AND site=?', 'V', $ibex, $SITE);
  my $dnum = $IDB->select_row('SELECT TOP 1 drug_id FROM vantagerx..ndc_denorm WHERE drug_id>? ORDER BY NEWID()', '')->{'drug_id'};
  my $count = int(rand(3)) + 1;
  my $start = int(rand(50));
  my @list = @drugs[$start .. ($start + $count)];
  my %interact = (
    'dnum'  => $dnum,
    'drugs' => \@list,
  );

  my $interact_string = join('^', $interact{'dnum'}, $react, join(', ', map { "'$_'" } @{$interact{'drugs'}}));
  $obj->store_parm('inters' . $test_id, $interact_string);
  $obj->place_order($IDB, $org, $drs, $USER, $pat);

  my @interactions;
  while(my $res = $IDB->select_rows('SELECT * FROM trx WHERE type=? AND ibex=? AND site=?', 'V', $ibex, $SITE)) {
    push(@interactions, $res);
  }

  $chart_file->reload_emr();
  my @lines = grep {exists $_->{'user'}} @{$chart_file->get_emr_lines()};

  if (exists $services{$react_type}) {
    my $full_name = join(' : ', @{$drug_data}{'brand_description','dose_form_description','product_strength_description','route_description'});
    $full_name =~ tr/ / /s;
    my $name = ($full_name =~ /^([^\:]+)\:.+/ ) ? $1 : $full_name;
    if(is(@interactions, @{$interact{'drugs'}}, 'Got expected number of trx.type=V entries')) {

      foreach(@{$interact{'drugs'}}) {
        my $msg = substr("$_ interacts with $name", 0, 80);
        $msg =~ s/\s+$//;
        my ($res) = (grep { $_->{'name'} eq $msg } @interactions);
        if(ok($res, "Got expected '$msg' for '$react'")) {
          is($res->{'service'}, $services{$react_type}, 'Found expected trx.service value');
          is($res->{'alienkey'}, $interact{'dnum'}, 'Found expected trx.alienkey value');
        } else {
          diag("Only found these entries:");
          diag(join("\n", map { "'$_->{'name'}'"} @interactions));
        }
      }
    } else {
      diag("Did not find any trx.type=V entries for interaction/reaction type '$react'!");
    }
  } else {
    is(@interactions, 0, "No trx.type=V entries for unknown interaction/reaction type '$react'");
  }

  my $line_end;
  if (is(@lines, 1, 'Got 1 new chart lines for entry')) {
    my $info_line = $lines[0];
    is($info_line->{'section'}, IBEX::EMR::SECT_RX(), 'Info line has expected section');
    is($info_line->{'part'}, $drug_data->{'brand_description'}, 'Info line part is drug brand');
    if ($info_line->{'data'} =~ /<LF>(POTENTIAL.+)$/) {
      $line_end = $1;
      my $interacts = IBEX::Escape::chart_unescape($1);
      $interacts =~ s/^POTENTIAL\s+//;
      my ($rtype, $data) = ($interacts =~ /(\w+\s*\w*):\s+'(.+)'$/);
      is($rtype, $react, "Info line has expected interaction/reaction type '$rtype'");
      my @ints = split(/', '/, $data); ##It's annoying to split on comma, but we need to
      foreach my $expected_int (@{$interact{'drugs'}}) {
        ok((grep { $_ eq $expected_int } @ints), "Found interaction/reaction listed for '$expected_int' in info line");
      }
     } else {
      diag("Could not find reaction type '$react' in chart line: $info_line->{'data'}");
    }
  } else {
    diag("Received chart lines:");
    diag(join('', map {$chart_file->change_to_emr_line($_) . "\n";} @lines));
  }

  # Now add in override rationales and check those.
  erase_chart();
  $obj->{'overrides'} = {};
  my @rationales = ('Because I said so', '^This&that=bad for the chart!');
  foreach(@rationales) {
    $obj->store_parm("override_$test_id+$dnum", $_);
  }
  $obj->place_order($IDB, $org, $drs, $USER, $pat);

  $chart_file->reload_emr();
  my @lines = @{$chart_file->get_emr_lines()};

  if( @lines > 1 ) {
    my $info_line = $lines[1];
    chomp(my $data = $info_line->{'data'});
    $data =~ s/^.+\Q$line_end<LF>\E\s*//;
    my $match = 'Override Rationale: ' . join(', ', map { IBEX::Escape::chart_escape($_) } @rationales);
    is($data, $match, "Found expected override rationale written to chart");
  } else {
    diag("Did not find expected override rationale line in chart. Lines:");
    diag(join('', map {$chart_file->change_to_emr_line($_) . "\n";} @lines));
  }
}

# Now test writing of DRC status
my $dtfl = get_root() . '\\inc\\' . $SITE . '\\dtfl.txt';
unlink $dtfl;
my $drc_message = 'The system... Is down.^The system... Is down.';
my $drc_percent_over = '5';
my $drc_override = 'I&know better!';
#foreach my $drc_status('failed', 'passed', 'timedout', 'unabletocheck') {
#  erase_chart();
#  clear_object($obj);
#  $obj->store_parm('w', IBEX::Drug::Order::RXL_GROUP_ORDER());
#  $obj->store_parm('ndc', $good_ndc);
#  $obj->store_parm('drc_status_0', $drc_status);
#  $obj->place_order($IDB, $org, $drs, $USER, $pat);
#  ok(-e $dtfl, "DTFL entry created for incomplete DRC status '$drc_status' information");
#
#  unlink $dtfl;
#  $obj->store_parm('drc_message_0', $drc_message);
#  $obj->store_parm('drc_percent_over_0', $drc_percent_over);
#  $obj->store_parm('hidden_override_reason_0', $drc_override);
#  $obj->place_order($IDB, $org, $drs, $USER, $pat);
#  ok(!-e $dtfl, "DTFL entry not created for entry that should have inserted properly");
#
#  my $res = $IDB->select_row('SELECT * FROM drc_results WHERE ibex=? AND site=? AND override_description=? AND status=?', $ibex, $SITE, $drc_override, $drc_status);
#  ok(keys(%{$res}), "Found database record for DRC results");
#  is($res->{'type'}, 'P', 'Record type is correct');
#  is($res->{'percent_over'}, $drc_percent_over, 'Percent over is correct');
#  is($res->{'message'}, $drc_message, 'Message is correct');
#
#  my $line = chart_lines_back($chart_file);
#  is($line->{'losecs'}, $res->{'num'}, "Chart line found and seems linked to database record");
#  chomp(my $data = $line->{'data'});
#  my $message = (split(/<LF>/, $data))[1];
#  my $expected = IBEX::Escape::chart_escape($drc_message . ' - Rationale: ' . $drc_override);
#  is($message, $expected, 'Data in chart line has expected information and was properly chart-escaped');
#}
unlink $dtfl;

# Test Text Rx template output
my $txt_rx_template = "$rxtemplate.txt";
open my $f, '>', $txt_rx_template;
print $f <<'EOT';
_fontsize|10
_width|9.5
_left|.3
_date|8.4#7.1#8
_0|.5#8.7
_2|.5#9.5##$val = $val
_3|2.0#9.5##$val = $val
fname|1.4#6.2#8
medrec|4.6#6.2#8
dob|8.4#6.3#8#$val = $val;
EOT

close $f;
my $output_f = get_root() . '\\temp\\' . join('', @{$drug_data}{'ndc_code','drug_id'}, $USER);
unlink "$output_f.txt";
ok(!-e "$output_f.txt", "No text template rx output yet - didn't call place_order");

# TODO: Test the content of this print
set_field('dvc', "num=$prn_num", 'ptype', 'C');
$obj->place_order($IDB, $org, $drs, $USER, $pat);
ok(print_is_pcl(), 'Printed content looks like PCL');

# Add in additional opts and make sure they all appear in the chart
# and in the printout
my $dea = $drs->{'dea'} = 'Doc DEA Num!';
$obj->store_parm('pdea', $dea);

my $mln = $drs->{'mln'} = 'Doc Medical License Number?';
$obj->store_parm('pmln', $mln);

my $npi = $drs->{'npi'} = 'Doc EnPeeEye';
$obj->store_parm('pnpi', $mln);

my $att = $IDB->select_row('SELECT TOP 1 * FROM drs WHERE num<>?', $USER);
set_field('pat', "ibex='$ibex'", 'doctor', $att->{'num'});
$pat = IBEX::Patient->new($ibex);
my $att_name = $att->{'last'} . ', ' . $att->{'first'};
$obj->store_parm('att_name', 1);
my $att_dea = 'jkasd7834j';
set_field('drs', "num=$att->{'num'}", 'dea', $att_dea);
$obj->store_parm('att_dea', 1);
my $att_mln = 'kjasdio873q2haoidf';
set_field('drs', "num=$att->{'num'}", 'mln', $att_mln);
$obj->store_parm('att_mln', 1);
my $att_npi = 'JASD88989#AK';
set_field('drs', "num=$att->{'num'}", 'npi', $att_npi);
$obj->store_parm('att_npi', 1);
$obj->place_order($IDB, $org, $drs, $USER, $pat);

my $line = chart_lines_back($chart_file);
#like($line->{'data'}, qr/^\^m=/, 'Line data starts as meta (hidden) data');
like($line->{'data'}, qr/^\^s=/, 'Line data starts as drop-down data');
foreach my $match (
  "Prescriber DEA:$dea",
  "Prescriber Medical License Number: $mln",
  "Prescriber NPI: $npi",
  "Attending Name: $att_name",
  "Attending DEA:$att_dea",
  "Attending Medical License Number: $att_mln",
  "Attending NPI: $att_npi",
) {
  like($line->{'data'}, qr/\Q$match\E(?:<LF>)?/, "Found '$match' in chart line data");
  $line->{'data'} =~ s/\Q$match\E(?:<LF>)?//;
  ok((grep { /\Q$match\E/ } @print_output), "Found '$match' in printout");
}
#like($line->{'data'}, qr/^\^m=<LF>\s*$/, 'No extra output left in chart line data');
like($line->{'data'}, qr/\^m=<LF>\s*$/, 'No extra output left in chart line data');

$drs->{'rxcustom'} = 'Custom RX, Yo';
$obj->place_order($IDB, $org, $drs, $USER, $pat);
my $line = chart_lines_back($chart_file);
unlike($line->{'data'}, qr/\Q$drs->{'rxcustom'}\E/, 'Did not find drs.rxcustom in chart line data');

$obj->{'meta_opts'} = [];
my $match = $org->get_field('rxcustomid') . ': ' . $drs->{'rxcustom'};
$obj->place_order($IDB, $org, $drs, $USER, $pat);
my $line = chart_lines_back($chart_file);
unlike($line->{'data'}, qr/\Q$match\E/, "Did not find '$match' in chart line data");

$obj->{'meta_opts'} = [];
$obj->store_parm('prxc', 1);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
my $line = chart_lines_back($chart_file);
like($line->{'data'}, qr/\Q$match\E/, "Found '$match' in chart line data");

# Add some extra print options to the order and make sure they appear
my @extopts = (
  'This is not a real prescription. It is just a test',
  'Enjoy your pills!',
  'We hope your stay at the demo hospital was pleasant and cheap',
);
foreach(@extopts) {
  $obj->store_parm('extopts', $_);
}
$obj->place_order($IDB, $org, $drs, $USER, $pat);
# TODO: Test this chart content

# TODO: test the content of this print
set_field('dvc', "num=$prn_num", 'ptype', 'P');
$obj->store_parm('prn', $prn_num);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
ok(print_is_pcl(), 'Printed content looks like PCL');

# Now do a PDF printout.

# TODO: This part of the test may be responsible for creating
# weird coverage issues by deleting lib47's %INC entry, so it's
# getting commented out for now
#delete $INC{'lib47.ibx'};
#unlink "$rxtemplate.txt";
#my $pdf_rx_template = "$rxtemplate.pdf";
#my $source = get_root_root() . 't\\rxtemplate.pdf';
#my $dest = "$rxtemplate.pdf";
#if (-e $source) {
#  unlink $dest;
#  copy($source, $dest);
#  ok(-e $dest, "PDF template exists");
#  my $out = "$output_f.pdf";
#  unlink $out;
#  ok(!-e $out, "PDF output file '$out' does not exist");
#  $obj->place_order($IDB, $org, $drs, $USER, $pat);
#  ok(-s $out, "PDF output file '$out' exists and has a size");
#
#  unlink $out;
#} else {
#  diag("Source PDF rx template was not found. PDF rx template testing will not be performed");
#}
#unlink "$rxtemplate.pdf";

# Test adding to the quick list
unlink $dtfl;

clear_object($obj);

my $out = redirect_stdout();
my $test_id = IBEX::Drug::Order::SEARCH_ORDER() . 'junk';
$obj->store_parm('aql' . $test_id, 1);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
like(${$out}, qr/ibex00\.ibx.+&t=K/, "Found expected error redirect for missing 'ndc'");
unlink $dtfl;

clear_object($obj);
my $drug_data = random_drug();
my $dispense = 99;
my $quantity = 56;
my $unit = 'm/Ld';
my $schedule = '4q';
my @params = ($USER, $dispense, $quantity, $unit);
my $del_sql = 'DELETE FROM rxl WHERE usr=? AND dispense=? AND qty=? AND unit=?';
$test_id = IBEX::Drug::Order::SEARCH_ORDER() . '0';
$IDB->execute($del_sql, @params);

$obj->store_parm('ndc' . $test_id, $drug_data->{'ndc_code'});
$obj->store_parm('aql' . $test_id, 1);
$obj->store_parm('disp' . $test_id, $dispense);
$obj->store_parm('quan' . $test_id, $quantity);
$obj->store_parm('unit' . $test_id, $unit);
$obj->store_parm('schd' . $test_id, $schedule);
$obj->store_parm('cat' . $test_id, $drug_data->{'multum_category_id'});
$obj->place_order($IDB, $org, $drs, $USER, $pat);
ok(!-e $dtfl, 'No DTFL after add to QL that should have worked');
my $res = $IDB->select_row('SELECT * FROM rxl WHERE usr=? AND dispense=? AND qty=? AND unit=?', $USER, $dispense, $quantity, $unit);

is($res->{'brand'}, $drug_data->{'brand_description'}, 'Expected rxl.brand value stored');
is($res->{'usage'}, 0, 'rxl.usage started at 0');
is($res->{'ndc'}, $drug_data->{'ndc_code'}, 'Expected rxl.ndc value stored');

# Make sure expected data is pulled when ordering from QL entries.
delete $obj->{'ndc'};
delete $obj->{'rxtemplate'};
set_field('dvc', "num=$prn_num", 'ptype', 'C');
my $val = IBEX::Drug::Order::RXL_DRUG_ORDER() . $res->{'num'};
$obj->store_parm('w', $val);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
my $full_name = join(' : ', @{$drug_data}{'brand_description','dose_form_description','product_strength_description','route_description'});
$full_name =~ tr/ / /s;
my $name = ($full_name =~ /^([^\:]+)\:.+/ ) ? $1 : $full_name;
find_in_print($full_name);
find_in_print('Non-medication', 1);
clear_object($obj);

$obj->place_order($IDB, $org, $drs, $USER, $pat);
find_in_print($full_name, 1);
find_in_print('Non-medication', 1);

clear_object($obj);
$IDB->execute($del_sql, @params);

# And now with a non-med entry
delete $obj->{'user_rxl_id'};
my $val = IBEX::Drug::Order::OTHER_ORDER();
$obj->store_parm('w', $val);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
find_in_print('Non-medication');
clear_object($obj);

# Recall order (RECALL_ORDER() . ibex_of_recall_patient . counter_for_that_ibex
my $val = IBEX::Drug::Order::RECALL_ORDER() . '12345678901234' . '0';
$obj->store_parm('w', $val);
my $drugname = '<Recall Drug>';
my $multum = 100;
my $ndc = '83493249';
my $drug = 'd01223';
my $route = 'Intranasal';
my $drugcat = '12';
my $notes = 'These are some recall notes. Remember?';
my $line = join '|', $drugname, $multum, $ndc, $drug, $route, $drugcat;
$obj->store_parm('recall' . $val, $line);
$obj->store_parm('notes' . $val, $notes);

$obj->place_order($IDB, $org, $drs, $USER, $pat);
foreach($route, $drugname, $notes) {
  find_in_print($_);
}
clear_object($obj);

# Add some extra print options to the order and make sure they appear
my @extopts = (
  'This is not a real prescription. It is just a test',
  'Enjoy your pills!',
  'We hope your stay at the demo hospital was pleasant and cheap',
);
foreach(@extopts) {
  $obj->store_parm('extopts', $_);
}
my $val = IBEX::Drug::Order::OTHER_ORDER();
$obj->store_parm('w', $val);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
foreach(@extopts) {
  find_in_print($_);
}

# Check some patient header stuff.
find_in_print('Gender: ');
find_in_print('Age: 0  Gender: ');
find_in_print('  Wt:', 1);

# Add estimated weight
$obj->{'formatted_output'} = [];
set_field('pat', "ibex='$ibex'", 'weight', -.1);
$pat = IBEX::Patient->new($ibex);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
find_in_print('Wt: 0.1 Kg (est.)');

# Now it's not estimated.
$obj->{'formatted_output'} = [];
set_field('pat', "ibex='$ibex'", 'weight', .1);
$pat = IBEX::Patient->new($ibex);
$obj->place_order($IDB, $org, $drs, $USER, $pat);
find_in_print('Wt: 0.1 Kg');
find_in_print('Wt: 0.1 Kg (est.)', 1);

# Check each mapped gender and one unmapped
my %genders = (
  'M' => 'Male',
  'F' => 'Female',
  'U' => 'Unknown',
  'O' => 'Other',
  'D' => 'D',
);
foreach my $gender (keys %genders) {
  $obj->{'formatted_output'} = [];
  set_field('pat', "ibex='$ibex'", 'gender', $gender);
  $pat = IBEX::Patient->new($ibex);
  $obj->place_order($IDB, $org, $drs, $USER, $pat);
  find_in_print("Gender: $genders{$gender}");
}

my @ages = (
  [2, 'D'],
  [3, 'W'],
  [4, 'M'],
  [5, 'Y'],
);
foreach my $age (@ages) {
  $obj->{'formatted_output'} = [];
  set_field('pat', "ibex='$ibex'", 'age', $age->[0]);
  set_field('pat', "ibex='$ibex'", 'ageunits', $age->[1]);
  $pat = IBEX::Patient->new($ibex);
  $obj->place_order($IDB, $org, $drs, $USER, $pat);
  my $match = 'Age: ' . $age->[0];
  $match .= $age->[1] unless $age->[1] eq 'Y';
  find_in_print($match);
}
clear_object($obj);

sub cleanup {
  # Restore original chart content
  if ($IDB) {
    foreach my $tbl (keys %inserts) {
      foreach (@{$inserts{$tbl}}) {
        if ($_->{'ibex'}) {
          $IDB->execute("DELETE FROM $tbl WHERE ibex=? AND site=?", @{$_}{'ibex','site'});
        } elsif ($_->{'medrec'}) {
          $IDB->execute("DELETE FROM $tbl WHERE medrec=? AND site=?", @{$_}{'medrec','site'});
        } elsif ($_->{'descrip'}) {
          $IDB->execute("DELETE FROM $tbl WHERE descrip=? AND site=?", @{$_}{'descrip','site'});
        } else {

        }
      }
    }
    my $ymd = substr(IBEX::Time::timestamp(), 0, 8);
    $IDB->execute("DELETE FROM trx WHERE ibex=? AND site=? AND sysdate LIKE '$ymd%'", $ibex, $SITE);
    $IDB->execute("DELETE FROM drc_results WHERE ibex=? AND site=? AND sysdate LIKE '$ymd%'", $ibex, $SITE);
  }
  if ($chart_file) {
    if (@chart_content) {
      open my $c, '>', $chart_file->get_emr_file();
      print $c @chart_content;
      close $c;
    } else {
      unlink $chart_file->get_emr_file();
    }
  }
  unlink $dtfl if $dtfl;
  if ($rxtemplate) {
    unlink "$rxtemplate.txt";
    unlink "$rxtemplate.pdf";
  }
}

sub clear_object {
  my $obj = shift;

  $obj->{'rx'}               = {};

  $obj->{'nctnam'} = [];         # TODO: I would not expect this to be necessary.
  $obj->{'nctdtl'} = [];         # But without it, a reprint generates entries for more than just the provided losecs.
  $obj->{'los'}              = []; # An IBEX::Drug::Order object is not good for multiple uses.
  $obj->{'rx_order'}         = [];
  $obj->{'notes'}            = '';
  $obj->{'extra_opts'}       = [];
  $obj->{'print_opts'}       = {};
  $obj->{'meta_opts'}        = [];
  $obj->{'DRC_override'}     = {};
  $obj->{'DRC_status'}       = {};
  $obj->{'DRC_message'}      = {};
  $obj->{'DRC_percent_over'} = {};
  $obj->{'formatted_output'} = [];
  $obj->{'write_rx'} = 0;

  @print_output = ();
  return;
}

sub erase_chart {
  open my $chart_fh, '>', $chart_file->get_emr_file();
  close $chart_fh;
}

sub find_in_print {
  my ($match, $negate) = @_;

  my $l = (caller())[2];
  my $printout = join(' ', @print_output);
  $printout =~ s/:\s+:/: :/g;

  if ($negate) {
    unlike($printout, qr/\Q$match\E/i, "$l: Did not find '$match' in printout");
  } else {
    like($printout, qr/\Q$match\E/i, "$l: Found '$match' in printout");
  }

  return;
}

sub get_rx {
  my $losecs = shift;

  return $IDB->select_row('SELECT * FROM rx WHERE ibex=? AND site=? AND losecs=?', $ibex, $SITE, $losecs);
}

sub chart_lines_back {
  my $chart_file = shift;
  my $chart_line_back = shift || 1;

  $chart_file->reload_emr();
  my @lines = grep {exists $_->{'user'}} @{$chart_file->get_emr_lines()};

  return $lines[-1 * $chart_line_back];
}

sub print_is_pcl {
  my ($found_start, $found_end);
  foreach(@print_output) {
    $found_start = 1 if /\(s0B/;
    $found_end   = 1 if /\(s1B/;
    last if ($found_start && $found_end);
  }

  return ($found_start && $found_end);
}

sub print_is_pdf {
  return grep { /\QPS-Adobe-3.0/ } @print_output;
}

sub random_drug {
  return $IDB->select_row('SELECT TOP 1 * FROM vantagerx..ndc_denorm den JOIN vantagerx..multum_category_drug_xref xrf ON den.drug_id=xrf.drug_id WHERE ndc_code>? AND brand_description>? ORDER BY NEWID()', '', '');
}

sub _note_edit {
  my $value = shift;

  $value =~ tr/^'//d; #'
  $value =~ s/\n/${\IBEX::Drug::Order::NOTE_DELIMITER()}/g;

  return $value;
}

# Sample chart
__DATA__
20121004084913:$USER:|1|TRIAGE|ADMISSION|^sTRANSPORT:^TRIAGEHEADER5=Carried&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20121004084913:$USER:|1|TRIAGE|PATIENT|^sNAME:=Wwwww, Wwww Www W&^sGENDER:^TRIAGEHEADER2=male&^sDOB:=Fri Feb 27, 1903&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=Other&^sRACE:=Eastern Indian&^sZip Code:=5423534523&^sMEDICAL RECORD NUMBER:=344656f&^sPERSON ID:=sgfsdsdfgsdt3453245
20121004084913:2542:|1|TRIAGE|PREVIOUS VISIT ALLERGIES|^D=4-aminoquinolines, A-Mantle, ABC to Z - Entered brand: abcdef, Absorbine Jr. Pain Patch, Acetaminophen, Acetaminophen-Codeine Phosphate, Acetaminophen-Propoxyphene Napsylate, Acne-10, Adrenalin, Topical, Advil Junior Strength, Afluria Preservative-Free 2010-2011, Albatussin SR, Belladonna, Benzoyl peroxide topical, Chlorpheniramine, Ciprofloxacin, Codeine, Dextromethorphan, GuaiFENesin, Nafazair, Opium, Phenylephrine, Propoxyphene, Secura Personal Cleanser, This is simply the greatest drug known to man, Ultiva, Urea topical, ZoDerm Redi-Pads
20121004084913:2542:865|3|PAST MEDICAL HISTORY|MEDICAL HISTORY|^D^^QS12=Triage assessment performed
20121004084913:2542:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20121004084913
20121004084913:2542|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20121004084913:2542::::e442::::::0:20121004084852|11|FLOWSHEET||5/5^5^5^5^5^5^10/4/2012 08:48
20121004084913:2542::::e442::::::0:20121004084852|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^(Wrist)^(Mouth)^(A)^^on Room Air
20121004084913:2542::::e442::::::0:20121004084852|1|TRIAGE|VITAL SIGNS|^sBP^TRIAGEHEADER12=5/5&^s^TRIAGEHEADER19=(Sitting Down)&^sPulse^TRIAGEHEADER13=5&^s^TRIAGEHEADER20=(Wrist)&^sResp^TRIAGEHEADER14=5&^s^TRIAGEHEADER21=(Mouth)&^sTemp^TRIAGEHEADER15=5&^s^TRIAGEHEADER22=(A)&^sPain^TRIAGEHEADER16=5&^sO2 Sat^TRIAGEHEADER17=5&^s^TRIAGEHEADER17=on Room Air&^sTime^TRIAGEHEADER18=10/4/2012 08:48
20121004084914:2542::::::::::0:20121004084912|1|TRIAGE|NO PART|
