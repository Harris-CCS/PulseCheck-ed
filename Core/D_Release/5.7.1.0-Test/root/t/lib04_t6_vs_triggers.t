# Unit tests for lib04's vs trigger routines

use strict;
use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::DB');
use_ok('IBEX::Drs');
use_ok('IBEX::Org');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Patient');
use_ok('IBEX::Time');
use_ok('IBEX::Utils');
use_ok('XML::Simple');
require_ok('lib04.ibx');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $SITE = 255;
my $IBEX = IBEX::Time::timestamp();
my $DB = IBEX::DB->create();
my $ROOT = get_root();

my $hospid = 'VSTEST',
my $lname = 'VS';
my $fname = 'Dr. Test',

my $org = $DB->select_row('SELECT * FROM org WHERE site=?', $SITE);
substr($org->{'opts'}, IBEX::OrgOptions::HL7_INF_QUE_VITALS(), 1, IBEX::OrgOptions::NO());
$org->{'gottriadt'} = 'N';
substr($org->{'opts'}, IBEX::OrgOptions::VITAL_TEMP_UNIT(), 1, IBEX::OrgOptions::FAHRENHEIT());

my $drs = $DB->select_row('SELECT TOP 1 * FROM drs');
$drs->{'hospid'} = $hospid;
$drs->{'last'}  = $lname;
$drs->{'first'}  = $fname;

my $dr_info = join(', ', @{$drs}{'last','first'});

my $pat = {'ibex' => $IBEX, 'site' => $SITE};

my $tri_dir = join($IBEX::DIR, $ROOT, 'link', 'tri');
IBEX::Utils::create_directory($tri_dir);

my $tri_trigger = join($IBEX::DIR, $tri_dir, 'vs_' . $pat->{'ibex'});
cleanup();

ok(!-e $tri_trigger, 'No tri trigger file');

my $vs_info = {
  'PULSE' => {
    'value' => 100,
  }
};

# Initially no trigger has been enabled, so we should not write
# anything.
IBEX::VITALS::vs_triggers($vs_info, $pat, $org, $drs);
ok(!-e $tri_trigger, 'No tri trigger file without option enabled');

# Without the proper inputs, we should not get trigger files.
IBEX::VITALS::vs_triggers({}, $pat, $org, $drs);
ok(!-e $tri_trigger, 'No tri trigger file without proper inputs');

# Now enable tri and we should get that trigger file.
$org->{'gottriadt'} = 'Y';
$vs_info->{'PULSE'}->{'time'} = $IBEX;
IBEX::VITALS::vs_triggers($vs_info, $pat, $org, $drs, 1);
ok(-e $tri_trigger, 'tri trigger file created');
my @lines = trigger_content($tri_trigger);
is(scalar(@lines), 18, 'Expected number of lines written to tri trigger file');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 0);
is($type, 'PULSE', 'Correct type written');
is($desc, 'Pulse', 'Correct type description written');
is($val, 100, 'Correct value written');
is($unit, 'BPM', 'Correct unit written');
is($attr_code, '', 'Correct attribute code written');
is($attr_desc, '', 'Correct attribute description written');
like($ts, qr/^\d{14}$/, 'Timestamp written has expected format');
is($dr, $dr_info, 'Correct doctor info written');
cleanup();

# Repeat above test with objects for drs, pat, and org. Make sure we get the same results.
my $drs_obj = IBEX::Drs->new($drs, $drs->{'num'});
my $pat_obj = IBEX::Patient->new({'ibex' => $pat});
my $org_obj = IBEX::Org->new($org, $SITE);
IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org_obj, $drs_obj);
ok(-e $tri_trigger, 'tri trigger file created');
my @lines = trigger_content($tri_trigger);
is(scalar(@lines), 18, 'Expected number of lines written to tri trigger file');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 1);
is($type, 'PULSE', 'Correct type written');
is($desc, 'Pulse', 'Correct type description written');
is($val, 100, 'Correct value written');
is($unit, 'BPM', 'Correct unit written');
is($attr_code, '', 'Correct attribute code written');
is($attr_desc, '', 'Correct attribute description written');
like($ts, qr/^\d{14}$/, 'Timestamp written has expected format');
is($dr, $dr_info, 'Correct doctor info written');
cleanup();

# Make sure units lookup works
$vs_info = {
  'TEMP' => {
    'value' => 98.6,
    'attr'  => 'LSDFJKALKDFHADYURWIQYQP98WE7987Q349872398743', # Just to make sure we don't find a matching code
    'time'  => IBEX::Time::timestamp(),
  }
};
IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org_obj, $drs_obj);
my @lines = trigger_content($tri_trigger);
is(scalar(@lines), 18, 'Expected number of lines written to tri trigger file');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 1);
is($unit, IBEX::OrgOptions::FAHRENHEIT(), 'Correct unit written when units have been defined by module');
is($attr_code, '', 'No attribute code written');
is($attr_desc, $vs_info->{'TEMP'}->{'attr'}, 'Correct attribute description written');
cleanup();

# Make sure calling screens can define their own units and override defaults.
$vs_info->{'TEMP'}->{'units'} = IBEX::OrgOptions::CELSIUS();
IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org_obj, $drs_obj);
my @lines = trigger_content($tri_trigger);
is(scalar(@lines), 18, 'Expected number of lines written to tri trigger file');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 1);
is($unit, IBEX::OrgOptions::CELSIUS(), 'Correct unit written when units have provided to routine');

# Did not clean up, so now make sure a repeated call will append to the existing file.
$vs_info->{'TEMP'}->{'value'} = 102;
IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org_obj, $drs_obj);
my @lines = trigger_content($tri_trigger);
is(scalar(@lines), 34, 'Vitals info appended to trigger file when trigger file already exists');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 1, 0);
is($val, '98.6', 'First line has expected value');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 1, 1);
is($val, '102', 'Second line has expected value');

# Try another call and make sure duplicate information is not written. Note that timestamps
# could change here, so we're just going to call the routine a few times quickly and then
# read the trigger file and make sure we don't see any duplicates.
IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org_obj, $drs_obj);
IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org_obj, $drs_obj);
IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org_obj, $drs_obj);
is(scalar(@lines), 34, 'Trigger file unchanged when same data re-used');
cleanup();

# Test id lookup from description
$org->{'vscs'} = $org->{'site'};

my $vitals_bp = $DB->select_row('SELECT TOP 1 * FROM vital_signs WHERE site=? AND name=?', $org->{'site'}, 'Pulse');
my $parent_id = $vitals_bp->{'id'};

my $vital_sign_attributes = {                
  'type'   => '1',
  'site'   => $org->{'site'},
  'code'     => 'BPU',
  'status' => 'D',
  'name'   => 'Wrist',
  'position' => '0',
  'parentId' => $parent_id,
};  

table_insert('vital_sign_attributes', $vital_sign_attributes);

$vs_info = {
  'PULSE' => {
    'value' => 12,
    'attr'  => $vital_sign_attributes->{'name'},
    'time'  => IBEX::Time::timestamp(),
  }
};

IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org, $drs_obj);
my @lines = trigger_content($tri_trigger);
is(scalar(@lines), 18, 'Expected number of lines written to tri trigger file');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 1);
is($attr_code, $vital_sign_attributes->{'code'}, 'Correct vital attribute code written when attribute description was provided');
is($attr_desc, $vital_sign_attributes->{'name'}, 'Correct vital attribute description written when provided');
cleanup();

# O2 sat attributes may have 'on ' prepended to them by the calling code, so the
# vs_trigger routine strips this. Make sure that works and properly retrieves the
# code afterwards.


my $vitals_bp = $DB->select_row('SELECT TOP 1 * FROM vital_signs WHERE site=? AND name=?', $org->{'site'}, 'O2 Sat');
my $parent_id = $vitals_bp->{'id'};

$vital_sign_attributes->{'parentId'} = $parent_id;
$vital_sign_attributes->{'name'} = 'Room air';
$vital_sign_attributes->{'code'} = 'O2U';

table_insert('vital_sign_attributes', $vital_sign_attributes);

$vs_info = {
  'O2' => {
    'value' => 30,
    'attr'  => 'on Room air',
    'time'  => IBEX::Time::timestamp(),
  }
};

IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org, $drs_obj);
my @lines = trigger_content($tri_trigger);
is(scalar(@lines), 18, 'Expected number of lines written to tri trigger file');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 1);
is($attr_code, $vital_sign_attributes->{'code'}, 'Correct vital attribute code written when attribute description was provided with "on " prefix');
is($attr_desc, $vital_sign_attributes->{'name'}, 'Correct vital attribute description written when provided');
unlink $tri_trigger;

delete $org->{'vscs'}; # Make sure failover to org.site works
$vs_info->{'O2'}->{'attr'} = 'Room air';
IBEX::VITALS::vs_triggers($vs_info, $pat_obj, $org, $drs_obj);
my @lines = trigger_content($tri_trigger);
is(scalar(@lines), 18, 'Expected number of lines written to tri trigger file');
my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = entry_vals($tri_trigger, 1);
is($attr_code, $vital_sign_attributes->{'code'}, 'Correct vital attribute code written when attribute description was provided without "on " prefix');
is($attr_desc, $vital_sign_attributes->{'name'}, 'Correct vital attribute description written when provided');
cleanup();

# Test vs_trigger_prep()
my $line_data = {};
is_deeply({}, IBEX::VITALS::vs_trigger_prep($line_data), 'Bad input param for vs_trigger_prep');
$line_data = [];
is_deeply({}, IBEX::VITALS::vs_trigger_prep($line_data), 'Bad input param for vs_trigger_prep');
$line_data = [ {'data' => '123/63^^^^^'} ];
is_deeply({}, IBEX::VITALS::vs_trigger_prep($line_data), 'Bad input param for vs_trigger_prep');
$line_data = [ {'data' => '123/63^^^^^'},
               {'data' => '(Taken Sitting)^^^^^'},
               {'data' => 'Bunch of nonsense'} ];
is_deeply({}, IBEX::VITALS::vs_trigger_prep($line_data), 'Bad input param for vs_trigger_prep');
$line_data = [ {'data' => '123/63^^^^^', 'user_time' => '20130605101346'},
               {'data' => '(Taken Sitting)^^^^^'} ];
my $vitals = {'BP' => {'time' => '20130605101346',
                       'value' => bless( { 'inactivate_line' => '123/63', 'chart_writer' => ''}, 'IBEX::EMR::Line::DataSegment' ),
                       'attr' => bless( { 'inactivate_line' => '(Taken Sitting)', 'chart_writer' => ''}, 'IBEX::EMR::Line::DataSegment' ) } };
is_deeply($vitals, IBEX::VITALS::vs_trigger_prep($line_data), 'Successful result for vs_trigger_prep');
cleanup();

sub cleanup {
  unlink $tri_trigger if $tri_trigger; 
  if ($vital_sign_attributes) {
    $DB->execute(
      'DELETE FROM vital_sign_attributes WHERE parentId=? AND code=? AND type=?',
      @{$vital_sign_attributes}{'parentId','code','type'},
    );
  }
}

sub entry_vals {
  my $file = shift;
  my $entry_type = shift;
  my $position = shift;

  my $xml = XML::Simple::XMLin($file);
  return ('','','','','','','','','') unless $xml;

  my $type = $entry_type ? 'entry' : 'inactive_entry';    
  my $entry = $position =~ /\S/ ? $xml->{$type}->[$position] : $xml->{$type};
  my $field = $entry->{'field_group'}->{'field'};
  my $user  = $entry->{'user'};

  my ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr) = (
     $field->{'name'}, $field->{'desc'}, $field->{'value'},
     $field->{'unit'}, ( ref $field->{'attribute_id'}?'':$field->{'attribute_id'}), (ref $field->{'attribute_name'}?'':$field->{'attribute_name'}),
     $entry->{'timestamp'}, $entry->{'entry_timestamp'}, $user->{'content'} );
  
  return ($type, $desc, $val, $unit, $attr_code, $attr_desc, $ts, $ts_usr, $dr);
}

sub trigger_content {
  my $file = shift;
  
  my @lines;
  open my $f, '<', $file;
  while(<$f>) {
    chomp;
    push(@lines, $_);
  }
  close $f;
  
  return @lines;
}