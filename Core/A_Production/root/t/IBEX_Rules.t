use strict;
use Test::More qw/no_plan/;
use TestMethods;

END {
  cleanup();
}

use_ok('IBEX::DB');
use_ok('IBEX::Permission');
use_ok('IBEX::Rules');
use_ok('IBEX::Time');

my $db = IBEX::DB->allocate();
my $site = get_test_site();
set_field('org', "site=$site", 'nctcs', 1);
my $org = $db->select_row('SELECT * FROM org WHERE site=?', $site);
my $user = 1;
my $drs = $db->select_row('SELECT * FROM drs WHERE num=?', $user);

my $IBEX = '12150615123000';## Magna Carta signing date (with a random time)

ok(!IBEX::Rules->new(), 'Did not get an IBEX::Rules object when database handle was missing');

my $rules = test_object('IBEX::Rules', $db, $org);

is($rules->get_root_dir(), $db->select_row('SELECT rules_path FROM org WHERE site=?', 1)->{'rules_path'}, 'get_root_dir gets the rules_path from site 1');

{
  my $fake_ruleset_error = 'This is a fake error';
  local $IBEX::RULESET::ERROR = $fake_ruleset_error;
  is($rules->get_error(), $fake_ruleset_error, 'The error from IBEX::RULESET was returned');
  is($rules->save_error(), $fake_ruleset_error, 'The error from IBEX::RULESET was returned');
}

my $now = IBEX::Time::timestamp_no_seconds();
my $patient_type = 'P';
my @rules = (
  {
    'ruleid'    => 'active 1',
    'rulename'  => 'An active rule to be tested',
    'exitflag'  => 'N',
    'medflag'   => 'Y',
    'rxflag'    => 'N',
    'status'    => 'A',
    'trxdate'   => $now - 10,
    'attview'   => 30,
    'risk_rule' => 'Y',
  },
  {
    'ruleid'    => 'active 2',
    'rulename'  => 'Another active rule to be tested',
    'exitflag'  => 'Y',
    'medflag'   => 'Y',
    'rxflag'    => 'N',
    'status'    => 'A',
    'trxdate'   => $now,
    'risk_rule' => 'N',
    'attview'   => 0,
  },
  {
    'ruleid'      => 'inactive 1',
    'rulename'    => 'An inactive rule to be tested',
    'exitflag'    => 'N',
    'medflag'     => 'Y',
    'rxflag'      => 'N',
    'status'      => 'I',
    'trxdate'     => $now - 15,
    'inact_date'  => $now - 10,
    'inact_by_id' => 'active 1',
    'attview'     => 27,
    'risk_rule'   => 'Y',
  },
);

foreach my $rule (@rules) {
  $rule->{'ibex'} = $IBEX;
  $rule->{'site'} = $site;
  $rule->{'type'} = $patient_type;
  table_insert('rul', $rule);
}

is((scalar $rules->get_events($site, $IBEX, $patient_type)), (scalar @rules), 'All of the patient rules were returned with get_events');
is((scalar $rules->get_events($site, $IBEX, $patient_type, 'exitflag')), (scalar grep { $_->{'exitflag'} eq 'Y' } @rules), "All of the patient rules with exitflag 'Y' were returned with get_events");
is((scalar $rules->get_events($site, $IBEX, $patient_type, 'medflag')), (scalar grep { $_->{'medflag'} eq 'Y' } @rules), "All of the patient rules with medflag 'Y' were returned with get_events");
is((scalar $rules->get_events($site, $IBEX, $patient_type, 'rxflag')), (scalar grep { $_->{'rxflag'} eq 'Y' } @rules), "All of the patient rules with rxflag 'Y' were returned with get_events");

{
  my $should_not_return_a_fake_row = 1;
  local *IBEX::DB::select_rows = sub { 
    my $ret = $should_not_return_a_fake_row ? {'tname' => 'fake_part_name', 'num' => 'nct1'} : undef; 
    $should_not_return_a_fake_row = !$should_not_return_a_fake_row;
    return $ret;  
  };
  my $links = $rules->get_link_ids();
  my @hard_coded_page_links = keys %IBEX::Rules::links;
  is(scalar keys %{$links}, 1 + @hard_coded_page_links, 'get_link_ids returned the expected number of hard-coded and stored links');  
  is($links->{'fake_part_name'}, 'nct1', 'The nct part link was correctly in the list of links');
  foreach my $page_link (@hard_coded_page_links) {
    my $link_name = $IBEX::Rules::links{$page_link}->{'name'};
    is($links->{$link_name}, $page_link, "$link_name appears correctly in get_link_ids");
  }
}

# Rules XML file/structure retrieval testing
my $rules = IBEX::Rules->new($db, $org);
my $rule_file = 'ibexrules.xml';
my $rule_file_path = $org->{'root'} . '\\inc\\' . $org->{'site'}. '\\' . $rule_file;
my $rule_file_backup = $rule_file_path . '.bak';
if (-e $rule_file_path) {
  rename($rule_file_path, $rule_file_backup); 
}
my $set = $rules->get_ruleset($rule_file);
is($set, undef, 'No ruleset back when rules XML file cannot be found');
is($rules->save_ruleset(), undef, 'Nothing done by save_ruleset() without XML file');

if(-e $rule_file_backup) {
  rename($rule_file_backup, $rule_file_path);
} else {
  open my $rule_fh, '>', $rule_file_path;
  while(<DATA>) {
    print $rule_fh $_;
  }
  close $rule_fh; 
}

my $set = $rules->get_ruleset($rule_file);
isa_ok($set, 'IBEX::RULESET', 'Return from get_ruleset() with XML file');

my $ruleset = delete $rules->{'ruleset'};
is($rules->save_ruleset(), undef, 'Nothing done by save_ruleset() without ruleset');

$rules->{'ruleset'} = $ruleset;
ok($rules->save_ruleset(), 'save_ruleset() returned success');

# Rule table/events testing
my @flags = ('exitflag', 'medflag', 'rxflag');
foreach my $flag (@flags) {
  my $res = $rules->get_rule_table($site, $IBEX, $flag, 1, $drs);
  my @matches = grep { $_->{$flag} eq 'Y' && $_->{'status'} eq 'A' } @rules;
  is(@{$res}, @matches, 'Got expected number of event matches back from get_rule_table()');
  foreach my $match (@matches) {
    my $res_match = (grep { $_->{'rule_name'} eq $match->{'rulename'} } @{$res})[0];
    if($match->{'risk_rule'} eq 'Y') {
      ok($res_match->{'risk_rule'}, "risk_rule flag set for '$match->{'rulename'}'");
    } else {
      ok(!$res_match->{'risk_rule'}, "risk_rule flag not set for '$match->{'rulename'}'");
    }
  }
}

cleanup();
foreach my $flag (@flags) {
  is($rules->get_rule_table($site, $IBEX, $flag, 1, $drs), undef, "Undef return from get_rule_table() for '$flag' with no events"); 
}

# Test get_link_info
my $nct = $db->select_row('SELECT TOP 1 * FROM nct WHERE site=? AND rwx>? ORDER BY num DESC', $org->{'nctcs'}, '');
foreach my $perm (IBEX::Permission::EXCLUDE_PERM(), IBEX::Permission::READ_PERM(), IBEX::Permission::WRITE_PERM()) {
  my $rule = {'meta' => {'chart_num' => $nct->{'num'}}};
  substr($drs->{'grid'}, $nct->{'rwx'}, 1, $perm);
  my @result = $rules->get_link_info($rule, $IBEX, $user, $drs);
  if ($perm eq IBEX::Permission::WRITE_PERM()) {
    is(@result, 3, 'Got 3 values back for chart num with write permission');
    like($result[0], qr/ibex4b.+&p=$IBEX&n=$nct->{'num'}/, 'First value looks like correct link to the right side of charting');
    is($result[1], $nct->{'tname'}, 'Second value is nct.tname for provided nct.num');
    like($result[2], qr/^target\s*=\s*['"]?right['"]?$/i, 'Third value targets the right frame'); #"
  } else {
    is(@result, 2, 'Got 2 values back for chart num without write permission');
    is($result[0], undef, 'First value is undef');
    is($result[1], undef, 'Second value is undef');
  }
}

# Check each defined link
foreach my $l (sort { lc $a cmp lc $b } keys %IBEX::Rules::links) {
  my %data = %{$IBEX::Rules::links{$l}};
  if ( !exists $data{'allowed'} || ref $data{'allowed'} ne 'CODE' ) {
    $data{'allowed'} = \&IBEX::Permission::is_write;
  }
  
  my $rule = {'meta' => {'chart_num' => $l}};
 
  # First the user does not have permission
  substr($drs->{'grid'}, $data{'perm'}, 1, 'F');
  my @result = $rules->get_link_info($rule, $IBEX, $user, $drs);
  is(@result, 2, "Got 2 values back for link '$l' without write permission");
  is($result[0], undef, 'First value is undef');
  is($result[1], undef, 'Second value is undef');
  
  # Now they do!
  substr($drs->{'grid'}, $data{'perm'}, 1, IBEX::Permission::WRITE_PERM());
  my @result = $rules->get_link_info($rule, $IBEX, $user, $drs);     
  is(@result, 3, "Got 3 values back for link '$l' with write permission");
  is($result[0], $data{'link'} . "p=$IBEX", "First value is the expected link");
  is($result[1], $data{'name'}, "Second value is the expected link name");
  like($result[2], qr/^target\s*=\s*['"]?_parent['"]?$/i, 'Third value targets _parent'); #"
  
  if ($data{'link'} =~ /ibex6a/) {
    $rule->{'id'} = 'foobar';
    $rule->{'flags'}->{'auto_check'} = 1;
    my @result = $rules->get_link_info($rule, $IBEX, $user, $drs);     
    is(@result, 3, "Got 3 values back for link '$l' with write permission and auto_check");
    is($result[0], $data{'link'} . "r=$rule->{'id'}&p=$IBEX", "First value is the expected link with rule id");
    is($result[1], $data{'name'}, "Second value is the expected link name");
    like($result[2], qr/^target\s*=\s*['"]?_parent['"]?$/i, 'Third value targets _parent'); #"
  }
}

{
  my $href   = "http://localhost/ibex44.ibx?p=$IBEX&foo=bar";
  my $name   = 'Patient Data';
  my $target = 'target="_top"';
  my $ex     = {'status' => 'A', 'meta' => {'chart_num' => '45'}};
  local *IBEX::Rules::get_link_info = sub {
    return ($href, $name, $target);
  }; 
  
  local *IBEX::Rules::get_events       = sub { return $ex; };
  local *IBEX::RULESET::get_rule_by_id = sub { return $ex; };

  foreach my $rule ($rules[0]) {
    $rule->{'ibex'} = $IBEX;
    $rule->{'site'} = $site;
    $rule->{'type'} = $patient_type;
    table_insert('rul', $rule);
  }
  
  my $result = $rules->get_rule_table($site, $IBEX, 'medflag', $user, $drs)->[0];
  is($result->{'link_name'}, $name, 'Got expected link name');
  my $new_link = $href;
  $new_link =~ s/\?/<qq>/;
  $new_link =~ s/\=/<eq>/g;
  $new_link =~ s/&/<amp>/g;
  like($result->{'href'}, qr/prog=\Q$new_link/, 'Found expected escaped program link in href');
  
  delete $ex->{'meta'}->{'chart_num'};
  my $result = $rules->get_rule_table($site, $IBEX, 'medflag', $user, $drs)->[0];
  is($result->{'link_name'}, $name, 'Got expected link name');
  like($result->{'href'}, qr/\Q$href/, 'Found expected program link in href, not escaped');  
}

{
  local *IBEX::Rules::get_ruleset = sub { return; };
  is($rules->get_rule_table($site, $IBEX, 'medflag', $user, $drs), undef, 'Undef return from get_rule_table without ruleset');
}

sub cleanup {
  ok($db->execute('delete from rul where ibex = ?', $IBEX), "Deleted the patient's rul table entries");
  return;
}

# Sample rules xml file
__DATA__
<ibex_rules version="1">
<risk_rule  name = "Chart Phrase in template"  status = "I"  id = "78" >
  <flags auto_check="0" tsg_flag_on_tracking="0" page_attending="0" notify_other="0" flag_on_rx="0" page_primarynurse="0" notify_primarynurse="0" flag_on_medsvc="0" rn_flag_on_tracking="0" flag_at_remove="0" flag_on_tracking="0" notify_attending="0"/>
  <meta_data email="" service_codes="D|E|F" chart_num="" pulsemail_users="" negate="A|B|C" email_subject=""/>
  <long_description>The chart contains information about a patient note in template 211 thru 213 or 542</long_description>
  <short_description></short_description>
  <rule>CHART CONTAINS THE PHRASE &apos;PATIENT NOTE&apos; IN TEMPLATES ( 211..213, 3 )</rule>
  <email_msg_hdr></email_msg_hdr>
  <change_info userid = "" utime = "1298487203">Last updated on Wed Feb 23 12:53:23 2011 by Lyubomirova, Laura</change_info>
  <create_info userid = "165" utime = "1115652329">Created on Mon May  9 10:25:29 2005 by Spencer, Eric</create_info>
</risk_rule>
<risk_rule  name = "Eric test rule"  status = "I"  id = "7b14baeb0f9e" >
  <flags auto_check="0" page_primarynurse="0" notify_primarynurse="0" page_attending="0" notify_other="0" flag_on_tracking="1" flag_at_remove="0" notify_attending="0"/>
  <meta_data email="" chart_num="" negate="" email_subject=""/>
  <long_description>This will will fire on any patient that has an urgency of &apos;CRIT&apos; and the chart contains the phrase &apos;fire rule&apos;</long_description>
  <short_description></short_description>
  <rule>URGENCY CODE == &apos;CRIT&apos; AND CHART CONTAINS &apos;FIRE RULE&apos;</rule>
  <email_msg_hdr></email_msg_hdr>
  <change_info userid = "242" utime = "1202165035">Last updated on Mon Feb  4 16:43:55 2008 by Brown, Brandon</change_info>
  <create_info userid = "165" utime = "1122651118">Created on Fri Jul 29 10:31:58 2005 by Spencer, Eric</create_info>
</risk_rule>
<risk_rule  name = "P-CI Alert"  status = "I"  id = "44e7c8fea3d4" >
  <flags auto_check="0" page_primarynurse="0" notify_primarynurse="0" page_attending="0" notify_other="0" flag_on_tracking="1" flag_at_remove="0" notify_attending="0"/>
  <meta_data email="" chart_num="" negate="" email_subject=""/>
  <long_description>This patient may meet criteria for pneumonia core measures.

If the diagnosis of pneumonia is being considered, documentation of completion of the following will assure site compliance:

1. O2 saturation measurement

2. Administration of antibiotics within 4-8 hours of arrival

   Current recommendations for CAP (inpatient)
   --Ceftriaxone or Cefotaxime AND a macrolide
   --Gatifloxacin or Maxifloxacin or Levofloxacin

   Current recommendations for CAP (outpatient 7-14 days)
   --Macrolide
   --Doxycycline
   --Gatifloxacin or Maxifloxacin or Levofloxacin

3. Obtaining blood culture prior to atbx administration or within 24 hours of arrival if atbx have not been given

4. Influenza/Pneumococcal immunizations if the patient is greater than 50 years old and has not already been vaccinated

5. Smoking Cessation Counseling/Advice if the patient is a smoker</long_description>
  <short_description></short_description>
  <rule>AGE &gt; 18 YEARS AND CLINICAL = &apos;999ASYCP&apos; AND CLINICAL = &apos;999ASYCOUG&apos; AND (CLINICAL = &apos;999ASY1FEVE&apos; OR (TEMPERATURE ABOVE NORMAL OR TEMPERATURE SEVERELY ABOVE NORMAL))</rule>
  <email_msg_hdr></email_msg_hdr>
  <change_info userid = "242" utime = "1202165009">Last updated on Mon Feb  4 16:43:29 2008 by Brown, Brandon</change_info>
  <create_info userid = "800" utime = "1126625155">Created on Tue Sep 13 10:25:55 2005 by Medina, Shari</create_info>
</risk_rule>
<risk_rule  name = "MI-CI Alert"  status = "I"  id = "039e433a3b52" >
  <flags auto_check="0" page_primarynurse="0" notify_primarynurse="0" page_attending="0" notify_other="0" flag_on_tracking="1" flag_at_remove="0" notify_attending="1"/>
  <meta_data email="" chart_num="" negate="" email_subject=""/>
  <long_description>This patient may meet criteria for AMI Core Measures.

Documentation of completion of the following will assure site compliance if not already completed:
  --aspirin within 24 hours of arrival
  --beta blocker within 24 hours of arrival
  --thrombolytics within 30 minutes of arrival
  --PCI within 120 minutes of hospital arrival
  --Smoking Cessation counseling if patient is a smoker</long_description>
  <short_description></short_description>
  <rule>AGE &gt; 49 YEARS AND (CLINICAL = &apos;999ASYCP&apos; AND CLINICAL &apos;201EK2ACISCH&apos;)</rule>
  <email_msg_hdr></email_msg_hdr>
  <change_info userid = "242" utime = "1202165170">Last updated on Mon Feb  4 16:46:10 2008 by Brown, Brandon</change_info>
  <create_info userid = "800" utime = "1126631509">Created on Tue Sep 13 12:11:49 2005 by Medina, Shari</create_info>
</risk_rule>
</ibex_rules>
