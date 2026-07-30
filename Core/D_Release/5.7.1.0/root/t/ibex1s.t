# Simple automated tests to check for elements on the
# Allergies, Current Meds, and Medication Reconciliation screens

use strict;
use lib "..";
use Test::More 'no_plan';
use TestMethods;
use_ok('IBEX::AlgMed');
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::DisplayOptions');
use_ok('IBEX::Escape');
use_ok('IBEX::Permission');
use_ok('IBEX::Time');
use_ok('Data::Dumper');
use_ok('Test::WWW::Mechanize');
require_ok('lib34.ibx');

END{ cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use constant {
  CHECKBOX_RE => qr/<input[^>]+checkbox/i,
};

my $db = IBEX::DB->allocate();
my $site = 255;
my $username = 'RR';
my $password = '1';

my $medrec = 'AB1sC123';
my @inserts;

foreach(1..8) {
  set_field('org', "site=$site", 'anycs' . $_, $site);
  set_field('org', "site=$site", 'anyname' . $_, 'Custom Code ' . $_);
}

my $ORG = $db->select_row("SELECT * FROM org WHERE site=$site");
my $ROOT = $ORG->{'root'};
my $opts = $ORG->{'opts'} || TestMethods::DEFAULT_ORG_OPTS();
set_field('org', "site=$site", 'ldapport', '');
set_field('org', "site=$site", 'ldapserver', '');
set_field('org', "site=$site", 'admcopy', 1);
set_field('org', "site=$site", 'algpicklistcs', $site);
set_field('org', "site=$site", 'currentmedspicklistcs', $site);
set_opts(IBEX::OrgOptions::LDAP_AUTHENTICATION(), IBEX::OrgOptions::NO());
set_opts(IBEX::OrgOptions::ALG_PICK_LIST(), IBEX::OrgOptions::OPTIONAL());
set_opts(IBEX::OrgOptions::CURRENT_MEDS_PICK_LIST(), IBEX::OrgOptions::OPTIONAL());
set_opts(IBEX::OrgOptions::ERX(), IBEX::OrgOptions::NO());

my $DRS = $db->select_row('SELECT * FROM drs WHERE site=? AND loginid=?', $site, $username);
my $grid = $DRS->{'grid'};
my $shw = $DRS->{'shw'};
$IBEX::AUTH::USER = $DRS->{'num'};
$IBEX::AUTH::USER_SITE = $site;
set_shw(IBEX::DisplayOptions::INACTIVE_CURRENT_MED_DISPLAY(), IBEX::DisplayOptions::SHOW_ALL());

# Create a new test patient
my %PAT = %{get_test_patient({'site' => $site, 'ibex' => IBEX::Time::timestamp()})->get_all_fields()};
my $ibex = $PAT{'ibex'};
my $date = substr($ibex, 0, 12);

my $logdate = substr(IBEX::Time::timestamp(), 0, 8);
my $mech =  Test::WWW::Mechanize->new(autocheck => 1, stack_depth => 5);

# Cannot test if we can't log in to the site...
exit unless(site_login($mech, $site, $username, $password));

# Base URL of screen
my $base_url = 'ibex1s.ibx?p=' . $ibex;

my %screens = (
  IBEX::AlgMed::ALLERGIES() => {
    'title' => 'Allergies',
    'perm'  => IBEX::Permission::ALLERGIES(),
    'tabs'  => [
      'pv',
      'b',
      's',
      'l',
    ],
  },
  IBEX::AlgMed::CURRENT_MEDICATIONS() => {
    'title' => 'Current Meds',
    'perm'  => IBEX::Permission::CHANGE_PATIENT(),
    'tabs'  => [
      'av',
      'pv',
      's',
      'l',    
    ],    
  },
  'R' => {
    'title' => 'Reconciliation',
    'perm'  => IBEX::Permission::MED_RECONCILIATION(),
    'tabs'  => [
      '',
    ],
  },
);

$db->execute('DELETE FROM alg WHERE ibex=?', $ibex);
$db->execute('DELETE FROM rxl WHERE usr=? AND type IN(?,?)', $DRS->{'num'}, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS_RXL());
$db->execute('DELETE FROM alg_picklist WHERE site=?', $site);
$db->execute('DELETE FROM med_picklist WHERE site=?', $site);

my $fatal = 'fatal.log';
my $fatal_backup = $fatal . '.bak';
unlink $fatal_backup if (-e $fatal_backup);
rename($fatal, $fatal_backup) if (-e $fatal);

# Quick permissions checks for each tab on each page
foreach my $screen (sort { lc $a cmp lc $b } keys %screens) {
  my $url = $base_url . '&aorm=' . $screen;
  my $perm_pos = $screens{$screen}->{'perm'};
  set_grid($perm_pos, IBEX::Permission::EXCLUDE_PERM());
  fetch_page($mech, $url);
  unless(like($mech->uri, qr/\Qibex00.ibx?r=ibex1s.ibx&t=G\E/, "Bunny error from $screens{$screen}->{'title'} with exclude permission")) {
    if($mech->uri =~ /ibex00\.ibx.+&t=E/) {
      diag("Polar Bear spotted! Will not continue testing.");
      exit;
    } 
  }
  
  set_grid($perm_pos, IBEX::Permission::WRITE_PERM());
  fetch_page($mech, $url);
  like($mech->uri, qr/\Q$url\E$/, "No error from $screens{$screen}->{'title'} with write permission");  
}

# Start off with testing each tab of the Allergies and Current Meds pages when
# gothie is off and on and the patient does not have a medrec, person ID, or
# account number, adding one at a time and confirming that the missing identifiers
# message is correct.
my @id_fields = ('person', 'acctnum', 'medrec');
foreach my $gothie ('N', 'Y') {
  set_field('org', "site=$site", 'gothie', $gothie);
  foreach my $screen (IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS()) {
    my $url = $base_url . '&aorm=' . $screen;
    foreach my $tab (@{$screens{IBEX::AlgMed::ALLERGIES()}->{'tabs'}}) {
      foreach (@id_fields) {
        set_field('pat', "ibex='$ibex'", $_, ''); 
      }
      fetch_page($mech, $url . '&tab=' . $tab);
      check_missing_ids($mech->content, $screen, $tab, ($gothie eq 'Y'));      
      foreach (@id_fields) {
        set_field('pat', "ibex='$ibex'", $_, $_ . '1s');         
        fetch_page($mech, $url . '&tab=' . $tab);
        check_missing_ids($mech->content, $screen, $tab, ($gothie eq 'Y'));
      }
    }
  }
}

# Now test expected form submit buttons for each screen
set_opts(IBEX::OrgOptions::PROBLEM_LIST(), IBEX::OrgOptions::YES());
set_grid(IBEX::Permission::PROBLEM_LIST(), IBEX::Permission::WRITE_PERM());

# TODO: Add submit checks from reconciliation to DCI/ibex94/ibex4h
foreach my $screen (IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS()) {
  my $url = $base_url . '&aorm=' . $screen;
  foreach my $tab (@{$screens{IBEX::AlgMed::ALLERGIES()}->{'tabs'}}) {
    next if $tab eq 's'; # Search tab does not have these buttons
    
    set_grid($screens{IBEX::AlgMed::ALLERGIES()}->{'perm'}, IBEX::Permission::WRITE_PERM());
    set_grid($screens{IBEX::AlgMed::CURRENT_MEDICATIONS()}->{'perm'}, IBEX::Permission::WRITE_PERM());
    
    # Make sure Enter/(other screen) button is present
    fetch_page($mech, $url . '&tab=' . $tab);
    has_submit($mech, 'Enter', $screen, $tab);
    if ($screen eq IBEX::AlgMed::ALLERGIES()) {
      has_submit($mech, 'Enter/Current Meds', $screen, $tab);
      lacks_submit($mech, 'Enter/Allergies', $screen, $tab);
    } else {
      has_submit($mech, 'Enter/Allergies', $screen, $tab);
      lacks_submit($mech, 'Enter/Current Meds', $screen, $tab);      
    }
    has_submit($mech, 'Enter/Problem List', $screen, $tab);
    
    # Make sure Enter/Problem List goes away when user lacks permission
    set_grid(IBEX::Permission::PROBLEM_LIST(), IBEX::Permission::EXCLUDE_PERM());
    fetch_page($mech, $url . '&tab=' . $tab);
    lacks_submit($mech, 'Enter/Problem List', $screen, $tab);    

    # Make sure Enter/Problem List goes away when user has permission but
    # site is not using Problem List    
    set_grid(IBEX::Permission::PROBLEM_LIST(), IBEX::Permission::WRITE_PERM());
    set_opts(IBEX::OrgOptions::PROBLEM_LIST(), IBEX::OrgOptions::NO());
    fetch_page($mech, $url . '&tab=' . $tab);
    lacks_submit($mech, 'Enter/Problem List', $screen, $tab);    
    
    set_opts(IBEX::OrgOptions::PROBLEM_LIST(), IBEX::OrgOptions::YES());
    
    # Make sure Enter/(other screen) button goes away when user does not have
    # permission to that other screen
    if ($screen eq IBEX::AlgMed::ALLERGIES()) {
      set_grid($screens{IBEX::AlgMed::CURRENT_MEDICATIONS()}->{'perm'}, IBEX::Permission::EXCLUDE_PERM());
      fetch_page($mech, $url . '&tab=' . $tab);
      lacks_submit($mech, 'Enter/Current Meds', $screen, $tab);
      
      # Make sure the Classes & Categories tab on Allergies has an "Add to QL" button
      if ($tab eq 'b') {
        has_submit($mech, 'Add to Quick List', $screen, $tab); 
      }
      
    } else {
      set_grid($screens{IBEX::AlgMed::ALLERGIES()}->{'perm'}, IBEX::Permission::EXCLUDE_PERM());
      fetch_page($mech, $url . '&tab=' . $tab);
      lacks_submit($mech, 'Enter/Allergies', $screen, $tab);      
    }
  }
}

# Check the QL tab in Allergies and Current Meds and make sure it is obviously empty
# (but has at least on FT entry row) and that it contains a link to the QL manager
# of the appropriate type.
set_grid(IBEX::Permission::CHANGE_PATIENT(), IBEX::Permission::WRITE_PERM());
set_grid(IBEX::Permission::ALLERGIES(), IBEX::Permission::WRITE_PERM());
foreach my $screen (IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS()) {
  my $url = $base_url . '&aorm=' . $screen . '&tab=l';
  fetch_page($mech, $url);
  
  # "No items..." check
  $mech->content_like(qr/There are no items in your quick list/, "'No items in your QL' message shown");
  my $ql_type = $screen eq IBEX::AlgMed::ALLERGIES() ? $screen : IBEX::AlgMed::CURRENT_MEDICATIONS_RXL();
  my $ql_link = 'ibex2w.ibx?t=' . $ql_type;
  
  # FT entry area check  
  foreach my $tab ('l', (grep { $_ =~ /v$/ } @{$screens{$screen}->{'tabs'}})) {
    fetch_page($mech, $base_url . '&aorm=' . $screen . '&tab=' . $tab);
    $mech->content_like(qr/Free Text: \(these entries do not trigger interaction warnings!\)/, "Found FT entry warning on tab $tab of $screens{$screen}->{'title'} screen");
    my $sel = 1;
    if ($mech->content =~ /free_txt_alg\|(\d+)/) {
      $sel = $1;
    }
    has_text_input($mech, "free_txt_alg|$sel", $screen, $tab);        
    my @text_inputs = ('reaction', 'severity', 'source');
    if ($screen ne IBEX::AlgMed::ALLERGIES()) {
      @text_inputs = ('dose', 'unit', 'route', 'sched', 'taken');
    }
    foreach(@text_inputs, 'cmt') {
      my $name = "$_|ft$sel";
      $name .= "|disp" unless ($_ eq 'dose' || $_ eq 'taken' || $_ eq 'cmt');
      has_text_input($mech, $name, $screen, $tab); 
    }
  }  
  
  # QL MGR link check
  foreach my $tab ('l', 'pv') {
    fetch_page($mech, $base_url . '&aorm=' . $screen . '&tab=' . $tab);
    my $found_link = ($mech->content =~ /\Q$ql_link/);
    my $err = 0;
    if ($tab eq 'l') {
      unless(ok($found_link, "Found QL manager link on tab $tab of $screens{$screen}->{'title'} screen")) {
        $err = 1;
      }
    } else {
      unless(ok(!$found_link, "Did not find QL manager link on tab $tab of $screens{$screen}->{'title'} screen")) {
        $err = 1;
      }
    }
    if ($err) {
      diag("Page content:");
      page_content($mech);        
    }
  }
}

# Verify that "Allergy Audit" link is present on all tabs on Allergies screen,
# and never present on Current Meds or Reconciliation.
foreach my $screen (sort { lc $a cmp lc $b } keys %screens) {
  foreach my $tab (@{$screens{$screen}->{'tabs'}}) {
    my $url = $base_url . '&aorm=' . $screen . '&tab=' . $tab;
    fetch_page($mech, $url);

    my $audit_re = qr/<a[^>]+href\s*=\s*['"]?javascript:displayReport\(['"]?$ibex['"]?\);?['"]?\s*>\s*Allergy Audit/; #'   
    if ($screen eq IBEX::AlgMed::ALLERGIES()) {
      $mech->content_like($audit_re, "Found allergy audit link on $screens{$screen}->{'title'} screen tab $tab");
    } else {
      $mech->content_unlike($audit_re, "Did not find allergy audit link on $screens{$screen}->{'title'} screen tab $tab");      
    } 
  }
}

# Add a single inactive confirmed allergy and current med, and check each
# screen with hide/show changing.
@inserts = (
  {
    'ibex'         => $ibex,
    'class'        => '0',
    'cat'          => '0',
    'drug'         => 'd74912',
    'usr'          => 1,
    'usrchg'       => 0,
    'dateadd'      => $date,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::INACTIVE(),
    'site'         => $site,
    'name'         => 'A-Mantle',
    'type'         => IBEX::AlgMed::ALLERGIES(),
    'cmt'          => 'Here is my comment',
    'multi'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
    'provider'     => IBEX::AlgMed::PULSECHECK_SOURCE(),
  },
  {
    'ibex'         => $ibex,
    'class'        => '0',
    'cat'          => '0',
    'drug'         => 'd94823',
    'usr'          => 1,
    'usrchg'       => 0,
    'dateadd'      => $date,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::INACTIVE(),
    'site'         => $site,
    'name'         => 'Zithromax',
    'ndc'          => '00069305050',
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'cmt'          => 'A med comment',
    'multi'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
    'provider'     => IBEX::AlgMed::PULSECHECK_SOURCE(),
  },  
);

foreach(@inserts) {
  table_insert('alg', $_);
}

my $screen = IBEX::AlgMed::ALLERGIES();
set_grid($screens{$screen}->{'perm'}, IBEX::Permission::WRITE_PERM());
my $url = $base_url . '&aorm=' . $screen;
fetch_page($mech, $url);
my $match_res = $db->select_row('SELECT * FROM alg WHERE type=? AND ibex=?', $screen, $ibex);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
ok(%{$tbl}, "Found confirmed entries table in $screens{$screen}->{'title'}");
is(@{$tbl->{'rows'}}, 1, 'Found one row in table');
my $row = $tbl->{'rows'}->[0];
like($row->{'class'}, qr/inactive/i, 'Row is marked as inactive');
my $user_init = inits($match_res->{'usr'});
is($row->{'user_col'}->{'text'}, $user_init, 'Found expected user initials associated with entry');
is($row->{'date_col'}->{'text'}, IBEX::Time::short_date_time($match_res->{'dateadd'}), 'Found expected entry/modification date');
is($row->{'allergy_col'}->{'text'}, $match_res->{'name'}, 'Found expected allergy name');
foreach my $col ('reaction', 'severity', 'source', 'comment') {
  unlike($row->{$col . '_col'}->{'content'}, qr/<a /i, "Did not find $col edit link for inactive allergy"); 
}
like($row->{'cells'}->[-1]->{'text'}, qr/make active/i, 'Found link to make inactive allergy active');

# Now only show active entries
set_shw(IBEX::DisplayOptions::INACTIVE_CURRENT_MED_DISPLAY(), IBEX::DisplayOptions::SHOW_ACTIVE());
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable'});
is(@{$tbl->{'rows'}}, 1, 'Found one row in table');
my $row = $tbl->{'rows'}->[0];
like($row->{'cells'}->[-1]->{'text'}, qr/show inactive/i, 'Show inactive found in row');
like($row->{'cells'}->[-1]->{'content'}, qr/<a /i, 'Link to show inactive is present');

# Now activate the entry and make sure the edit links are present
$db->execute('UPDATE alg SET status=? WHERE num=?', IBEX::AlgMed::ACTIVE(), $match_res->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
is(@{$tbl->{'rows'}}, 1, 'Found one row in table');
my $row = $tbl->{'rows'}->[0];
unlike($row->{'class'}, qr/inactive/i, 'Row is not marked as inactive');
foreach my $col ('reaction', 'severity', 'source', 'comment') {
  like($row->{$col . '_col'}->{'content'}, qr/<a /i, "Found $col edit link for active allergy"); 
}
like($row->{'cells'}->[-1]->{'text'}, qr/make inactive/i, 'Found link to make active allergy inactive');

# Now change the user to read permission and make sure the links go away
set_grid($screens{$screen}->{'perm'}, IBEX::Permission::READ_PERM());
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
is(@{$tbl->{'rows'}}, 1, 'Found one row in table');
my $row = $tbl->{'rows'}->[0];
foreach my $col ('reaction', 'severity', 'source', 'comment') {
  unlike($row->{$col . '_col'}->{'content'}, qr/<a /i, "Did not find $col edit link for active allergy w/ read perm"); 
}
unlike($row->{'cells'}->[-1]->{'content'}, qr/<a /i, 'Did not find link to make active allergy inactive w/ read perm');

my $tbl = get_table($mech->content, {'id' => 'confirmedTable'});
my $row = $tbl->{'rows'}->[1];
ok(!has_image($row->{'allergy_col'}, 'up.gif'), 'Did not find expand/collapse icon in header when multicomponent entries are not present');

# TODO: Test the current meds screen here

# Now add a multicomponent allergy and make sure it displays correctly 
# under a few different scenarios.
my $multi_1 = {
  'ibex'         => $ibex,
  'class'        => '0',
  'cat'          => '0',
  'drug'         => '',
  'usr'          => 1,
  'usrchg'       => 0,
  'dateadd'      => $date,
  'datechg'      => '',
  'status'       => IBEX::AlgMed::ACTIVE(),
  'site'         => $site,
  'name'         => 'Acetaminophen',
  'rxcui'        => 161,
  'alg_drug_id'  => 'd00049',
  'parent_name'  => 'Acetaminophen-Caffeine',
  'parent_id'    => 'd03922',
  'type'         => IBEX::AlgMed::ALLERGIES(),
  'cmt'          => '',
  'multi'        => '',
  'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  'provider'     => IBEX::AlgMed::PULSECHECK_SOURCE(),
};

my $multi_2 = {
  'ibex'         => $ibex,
  'class'        => '0',
  'cat'          => '0',
  'drug'         => '',
  'usr'          => 1,
  'usrchg'       => 0,
  'dateadd'      => $date,
  'datechg'      => '',
  'status'       => IBEX::AlgMed::ACTIVE(),
  'site'         => $site,
  'name'         => 'Caffeine',
  'rxcui'        => 1886,
  'alg_drug_id'  => 'd00801',
  'parent_name'  => 'Acetaminophen-Caffeine',
  'parent_id'    => 'd03922',
  'type'         => IBEX::AlgMed::ALLERGIES(),
  'cmt'          => '',
  'multi'        => '',
  'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  'provider'     => IBEX::AlgMed::PULSECHECK_SOURCE(),
};

$db->execute('DELETE FROM alg WHERE type=? AND ibex=? AND site=?', IBEX::AlgMed::ALLERGIES(), $ibex, $site);
set_opts(IBEX::OrgOptions::ALG_COMPONENT_ENTRY(), IBEX::OrgOptions::ENTERED_COMPONENT());

foreach($multi_1, $multi_2) {
  table_insert('alg', $_);
  push(@inserts, $_);
}
my $screen = IBEX::AlgMed::ALLERGIES();
set_grid($screens{$screen}->{'perm'}, IBEX::Permission::WRITE_PERM());
my $url = $base_url . '&aorm=' . $screen;
fetch_page($mech, $url);
my @matches;
while(my $res = $db->select_rows('SELECT * FROM alg WHERE type=? AND ibex=? AND parent_name IN(?,?) ORDER BY name', $screen, $ibex, $multi_1->{'parent_name'}, $multi_2->{'parent_name'})) {
  push(@matches, $res); 
}
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
ok(%{$tbl}, "Found confirmed entries table in $screens{$screen}->{'title'}");
is(@{$tbl->{'rows'}}, scalar(@matches) + 1, "Found expected number of rows for multicomponent entry");

# Now make it appear as if one of the components has been edited by a different
# user. Make sure they still appear grouped.
my $edit_user = $multi_1->{'usr'} + 1;
my $edit_date = IBEX::Time::timestamp_no_seconds();
$db->execute('UPDATE alg SET usrchg=?,datechg=? WHERE num=?', $edit_user, $edit_date, $matches[0]->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
ok(%{$tbl}, "Found confirmed entries table in $screens{$screen}->{'title'}");
unless(is(@{$tbl->{'rows'}}, scalar(@matches) + 1, "Found expected number of rows for multicomponent entry when $matches[0]->{'name'} has been edited")) {
  table_dump($tbl);
}
my ($parent_row, $multi_1_row, $multi_2_row) = @{$tbl->{'rows'}};
unlike($parent_row->{'date_col'}->{'text'}, qr/\S/, 'Parent row contains no date');
unlike($parent_row->{'user_col'}->{'text'}, qr/\S/, 'Parent row contains no user');
is($parent_row->{'allergy_col'}->{'text'}, $multi_1->{'parent_name'}, 'Parent row has expected allergy name');
foreach my $cell (@{$parent_row->{'cells'}}) {
  unlike($cell->{'class'}, qr/ hiddenCell/, "$cell->{'column'} cell in parent row is not hidden");
}
ok(has_image($parent_row->{'allergy_col'}, 'up.gif'), 'Found expand/collapse icon in parent row when multicomponent entries are present');
is($multi_1_row->{'date_col'}->{'text'}, IBEX::Time::short_date_time($edit_date), 'Component row 1 has expected date');
is($multi_1_row->{'user_col'}->{'text'}, inits($edit_user), 'Component row 1 has expected user initials');
is($multi_1_row->{'allergy_col'}->{'text'}, $multi_1->{'name'}, 'Component row 1 has expected allergy name');
foreach my $cell (@{$multi_1_row->{'cells'}}) {
  like($cell->{'class'}, qr/ hiddenCell/, "$cell->{'column'} cell in component row 1 is hidden"); 
}
is($multi_2_row->{'date_col'}->{'text'}, IBEX::Time::short_date_time($multi_2->{'dateadd'}), 'Component row 2 has expected date');
is($multi_2_row->{'user_col'}->{'text'}, inits($multi_2->{'usr'}), 'Component row 2 has expected user initials');
is($multi_2_row->{'allergy_col'}->{'text'}, $multi_2->{'name'}, 'Component row 2 has expected allergy name');
foreach my $cell (@{$multi_2_row->{'cells'}}) {
  like($cell->{'class'}, qr/ hiddenCell/, "$cell->{'column'} cell in component row 2 is hidden"); 
}

my $tbl = get_table($mech->content, {'id' => 'confirmedTable'});
my $row = $tbl->{'rows'}->[1];
ok(has_image($row->{'allergy_col'}, 'up.gif'), 'Found expand/collapse icon in header when multicomponent entries are present');

# Make one entry inactive, confirm that parent row has partial barber shop style
# activate/inactivate cell
$db->execute('UPDATE alg SET status=? WHERE num=?', IBEX::AlgMed::INACTIVE(), $matches[0]->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
my ($parent_row, $multi_2_row) = @{$tbl->{'rows'}};
unlike($parent_row->{'class'}, qr/inactive/i, 'Parent row is not completely inactive when one component is active');
like($parent_row->{'cells'}->[-1]->{'style'}, qr/InactiveHash\.gif/, 'Parent row activate/inactivate cell has barber shop style');

# Now make both entries inactive, and confirm that the parent row is completely
# inactive when not showing inactives
set_shw(IBEX::DisplayOptions::INACTIVE_CURRENT_MED_DISPLAY(), IBEX::DisplayOptions::SHOW_ACTIVE());
$db->execute('UPDATE alg SET status=? WHERE num=?', IBEX::AlgMed::INACTIVE(), $matches[1]->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
unless(is(@{$tbl->{'rows'}}, 1, 'Only found one row in table when both components are inactive and not showing inactives')) {
  table_dump($tbl);
}

# Now with showing inactives
set_shw(IBEX::DisplayOptions::INACTIVE_CURRENT_MED_DISPLAY(), IBEX::DisplayOptions::SHOW_ALL());
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
unless(is(@{$tbl->{'rows'}}, scalar(@matches) + 1, "Found expected number of rows when both components are inactive")) {
  table_dump($tbl);
}
my ($parent_row, $multi_1_row, $multi_2_row) = @{$tbl->{'rows'}};
like($parent_row->{'class'}, qr/inactive/i, 'Parent row is completely inactive when both components are inactive');
like($multi_1_row->{'class'}, qr/inactive/i, 'Component row 1 is completely inactive');
like($multi_2_row->{'class'}, qr/inactive/i, 'Component row 2 is completely inactive');

# Make both entries active again, test reaction/severity/source rollup into
# parent level
foreach (@matches) {
  $db->execute('UPDATE alg SET status=? WHERE num=?', $_->{'num'});
}

# Single level rollup
my $reaction = 'REACT1S';
my $severity = 'SEV1S';
my $source   = 'SOURCE1S';
$db->execute('UPDATE alg SET reaction=?, severity=?, source=? WHERE num=?', $reaction, $severity, $source, $matches[-1]->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
my ($parent_row, $multi_1_row, $multi_2_row) = @{$tbl->{'rows'}};
foreach my $col ('reaction', 'severity', 'source') {
  is($parent_row->{$col . '_col'}->{'text'}, $multi_2_row->{$col . '_col'}->{'text'}, "Component 2->Parent $col rollup looks correct");
  like($multi_1_row->{$col . '_col'}->{'text'}, qr/^_+$/, "Component 1 has no $col present");
}

# Multi-level rollup with differing entries
my $reaction_2 = 'REACTION!S';
$db->execute('UPDATE alg SET reaction=? WHERE num=?', $reaction_2, $matches[0]->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
my ($parent_row, $multi_1_row, $multi_2_row) = @{$tbl->{'rows'}};
foreach my $col ('severity', 'source') {
  is($parent_row->{$col . '_col'}->{'text'}, $multi_2_row->{$col . '_col'}->{'text'}, "Component 2->Parent $col rollup looks correct");
  like($multi_1_row->{$col . '_col'}->{'text'}, qr/^_+$/, "Component 1 has no $col present");
}
is($parent_row->{'reaction_col'}->{'text'}, $reaction_2 . ' / ' . $reaction, "Components->Parent reaction rollup with differing reactions looks correct");
is($multi_1_row->{'reaction_col'}->{'text'}, $reaction_2, "Component 1 has expected reaction text");
is($multi_2_row->{'reaction_col'}->{'text'}, $reaction, "Component 2 has expected reaction text");

my $alt_name = 'Foobar!';
$db->execute('UPDATE alg SET alt_name=? WHERE num=?', $alt_name, $matches[0]->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
my $row = $tbl->{'rows'}->[1];
is($row->{'allergy_col'}->{'text'}, $multi_1->{'name'}, 'Found expected display of name (alt_name) with alternate name present');
unlike($row->{'title'}, qr/\Q $multi_1->{'name'} ($alt_name)\E/, 'Row title does not contain display of name (alt_name)');
like($row->{'title'}, qr/\QClick $multi_1->{'name'} to display allergy\E/i, 'Row title contains "click ... to" that does not include alternate name');

my $entered_name = 'Multi_1 entered name';
$db->execute('UPDATE alg SET entered_name=? WHERE num=?', $entered_name, $matches[0]->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
my $row = $tbl->{'rows'}->[1];
is($row->{'allergy_col'}->{'text'}, $multi_1->{'name'}, 'Found expected display of name');
my $row_title = $row->{'title'};
like($row_title, qr/\QEntered component: $entered_name\E/, 'Row title contains entered component');
unlike($row_title, qr/\Q $multi_1->{'name'} ($alt_name)\E/, 'Row title does not contain display of name (alt_name)');
like($row_title, qr/\QClick $multi_1->{'name'} to display allergy\E/i, 'Row title contains "click ... to" that does not include alternate name');

my $parent_row = $tbl->{'rows'}->[0];
my $row_title = $parent_row->{'title'} . '';
unlike($row_title, qr/\QEntered component: $entered_name\E/, 'Parent row title does not contain entered component');
unlike($row_title, qr/\Q $multi_1->{'name'} ($alt_name)\E/, 'Parent row title does not contain display of name (alt_name)');
unlike($row_title, qr/\QClick $multi_1->{'name'} to display allergy\E/i, 'Parent row title does not contain "click ... to" that includes alternate name');

my $parent_name = 'Super parent!';
$db->execute('UPDATE alg SET entered_parent_name=? WHERE num=?', $parent_name, $matches[0]->{'num'});
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
my $row = $tbl->{'rows'}->[1];
unless(is($row->{'allergy_col'}->{'text'}, $multi_1->{'name'}, 'Found expected display of name (alt_name) with alternate name present')) {
  table_dump($tbl);
}
my $row_title = $row->{'title'};
like($row_title, qr/\QEntered component: $entered_name\E/, 'Row title contains entered component');
unlike($row_title, qr/\Q $multi_1->{'name'} ($alt_name)\E/, 'Row title does not contain display of name (alt_name)');
like($row_title, qr/\QClick $multi_1->{'name'} to display allergy\E/i, 'Row title contains "click ... to" that does not include alternate name');

my $parent_row = $tbl->{'rows'}->[0];
my $child_row = $tbl->{'rows'}->[1];
like($parent_row->{'allergy_col'}->{'title'}, qr/\QEntered brand: $parent_name\E/, 'Parent row allergy column title contains entered parent name');
unlike($child_row->{'title'}, qr/\Q $multi_1->{'name'} ($alt_name)\E/, 'Row title does not contain display of name (alt_name)');
like($child_row->{'title'}, qr/\QClick $multi_1->{'name'} to display allergy\E/i, 'Row title contains "click ... to" that does not include alternate name');

# Now turn off multicomponent entry and the existing components should become
# individual entries, removing the parent row.
@matches = ();
while(my $res = $db->select_rows('SELECT * FROM alg WHERE type=? AND ibex=? AND parent_name IN(?,?) ORDER BY name', $screen, $ibex, $multi_1->{'parent_name'}, $multi_2->{'parent_name'})) {
  push(@matches, $res); 
}
set_opts(IBEX::OrgOptions::ALG_COMPONENT_ENTRY(), IBEX::OrgOptions::ENTERED_DRUG());
$db->execute('UPDATE alg SET entered_parent_name=?, parent_name=?, alt_name=? WHERE num IN(' . join(',', (('?') x @matches)) . ')', '', '', '', (map { $_->{'num'} } @matches));
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
unless(is(@{$tbl->{'rows'}}, scalar(@matches), "Found expected number of rows when doing single drug entry")) {
  table_dump($tbl);
}
my $i = 0;
foreach my $entry (@matches) {
  my $row = $tbl->{'rows'}->[$i];
  is($row->{'date_col'}->{'text'}, IBEX::Time::short_date_time($entry->{'datechg'} || $entry->{'dateadd'}), 'Date column has expected value');
  is($row->{'user_col'}->{'text'}, inits($entry->{'usrchg'} || $entry->{'usr'}), 'User column has expected value');
  is($row->{'allergy_col'}->{'text'}, $entry->{'name'}, 'Allergy column has expected value');
  ok(!has_image($row->{'allergy_col'}, 'up.gif'), 'Allergy column does not have expand/collapse icon');
  foreach my $col ('reaction', 'severity', 'source') {
    my $match = ($entry->{$col} =~ /\S/ ? $entry->{$col} : '____');
    is($row->{$col . '_col'}->{'text'}, $match, "$col column has expected value");
  }
  $i++;
}

# Differing parent name should still display
$db->execute('UPDATE alg SET parent_name=? WHERE num IN(' . join(',', (('?') x @matches)) . ')', $parent_name, (map { $_->{'num'} } @matches));
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
$i = 0;
foreach my $entry (@matches) {
  my $row = $tbl->{'rows'}->[$i]; 
  unless(is($row->{'allergy_col'}->{'text'}, $entry->{'name'} . ' (From: ' . $parent_name . ')', 'Populated parent name displays properly')) {
    table_dump($tbl); 
  }
  $i++;
}

# Same parent name with different case should not display
$db->execute('UPDATE alg SET parent_name=upper(name) WHERE num IN(' . join(',', (('?') x @matches)) . ')', (map { $_->{'num'} } @matches));
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
$i = 0;
foreach my $entry (@matches) {
  my $row = $tbl->{'rows'}->[$i]; 
  unless(is($row->{'allergy_col'}->{'text'}, $entry->{'name'}, 'Populated parent name does not display when it matches name')) {
    table_dump($tbl);
  }
  $i++;
}

# Turn multicomponent entry back on and continue testing.
# Make one component name match the parent, make sure everything still
# displays as components.
set_opts(IBEX::OrgOptions::ALG_COMPONENT_ENTRY(), IBEX::OrgOptions::ENTERED_COMPONENT());
foreach my $entry ($multi_1, $multi_2) {
  $db->execute('UPDATE alg SET parent_name=? WHERE name=? AND ibex=? AND site=?', $entry->{'parent_name'}, $entry->{'name'}, $ibex, $site);
}
$db->execute('UPDATE alg SET name=? WHERE name=? AND ibex=? AND site=?', $multi_1->{'parent_name'}, $multi_1->{'name'}, $ibex, $site);
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
unless(is(@{$tbl->{'rows'}}, scalar(@matches) + 1, "Found expected number of rows when component name matches parent name w/ multiple components")) {
  table_dump($tbl);
}
my $parent_row = $tbl->{'rows'}->[0];
ok(has_image($parent_row->{'allergy_col'}, 'up.gif'), 'Allergy column has expand/collapse icon');

$db->execute('DELETE FROM alg WHERE name=? AND ibex=? AND site=?', $multi_2->{'name'}, $ibex, $site);
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable'});
unless(is(@{$tbl->{'rows'}}, 3, "Found expected number of rows when component name matches parent name w/ 1 component")) {
  table_dump($tbl);
}
my $header_row = $tbl->{'rows'}->[1];
ok(!has_image($header_row->{'allergy_col'}, 'up.gif'), 'Allergy column header does not have expand/collapse icon multicomponent entries');
my $row = $tbl->{'rows'}->[2];
ok(!has_image($row->{'allergy_col'}, 'up.gif'), 'Allergy column does not have expand/collapse icon w/o components');

# Make sure that component-level information rolls up to display when there is 
# only one component and we've smushed the entry.
$multi_1->{'reaction'} = $reaction;
$multi_1->{'severity'} = $severity;
$multi_1->{'source'}   = $source;
$db->execute('UPDATE alg SET reaction=?, severity=?, source=? WHERE name=?', $reaction, $severity, $source, $multi_1->{'parent_name'});
my $failures;
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
my $row = $tbl->{'rows'}->[0];
foreach my $col ('reaction', 'severity', 'source') {
  unless(is($row->{$col . '_col'}->{'text'}, $multi_1->{$col}, "Found expected value for $col in smushed row")) {
    $failures++;
  }
}
table_dump($tbl) if $failures;

# Make a bunch of entries have PL entries, and make sure that the PL icon
# displays for them in the confirmed table on the screen
set_shw(IBEX::DisplayOptions::INACTIVE_CURRENT_MED_DISPLAY(), IBEX::DisplayOptions::SHOW_ALL());
$db->execute('DELETE FROM alg WHERE ibex=? AND site=?', $ibex, $site);
my %check_pl;
foreach(@inserts) {
  $_->{'status'} = IBEX::AlgMed::ACTIVE();
  $_->{'actionstatus'} = IBEX::AlgMed::CONFIRMED();
  table_insert('alg', $_);
  if ($_->{'type'} eq IBEX::AlgMed::ALLERGIES()) {
    if ($_->{'class'} || $_->{'cat'} || ($_->{'drug'} && $_->{'drug'} !~ /^ft/)) {
      my $pl_entry = {
        'site'        => $site,
        'class'       => $_->{'class'},
        'cat'         => $_->{'cat'},
        'reaction'    => '',
        'severity'    => '',
        'source'      => '',
        'med_name'    => '',
        'med_drug_id' => '',
        'alg_name'    => $_->{'name'},
        'alg_drug_id' => $_->{'drug'},
        'alt_name'    => '',
        'parent_name' => '',
        'parent_id'   => '',
      };
      table_insert('alg_picklist', $pl_entry);       
      $check_pl{$_->{'type'}}->{$_->{'name'}} = 1;
    }
  } else {
    if ($_->{'ndc'}) {
      my $pl_entry = {
        'site'        => $site,
        'med_dose'    => '',
        'med_unit'    => '',
        'med_route'   => '',
        'med_sched'   => '',
        'med_name'    => $_->{'name'},
        'med_drug_id' => $_->{'drug'},
        'brand'       => $_->{'name'},
        'ndc'         => $_->{'ndc'},
        'alt_name'    => '',
      };    
      table_insert('med_picklist', $pl_entry);
      $check_pl{$_->{'type'}}->{$_->{'name'}} = 1;      
    }
  }
}

foreach my $screen (IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS()) {
  foreach my $in_pl (1, 0) {
    if (!$in_pl) {
      my $tbl = $screen eq IBEX::AlgMed::ALLERGIES() ? 'alg_picklist' : 'med_picklist';
      $db->execute("DELETE FROM $tbl WHERE site=?", $site);
    }
    my $url = $base_url . '&aorm=' . $screen;
    fetch_page($mech, $url);
    my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
    foreach my $check (keys %{$check_pl{$screen}}) {
      my ($check_row, $check_cell);
      foreach my $row (@{$tbl->{'rows'}}) {
        my $match_cell = (grep { $_->{'text'} eq $check } @{$row->{'cells'}})[0];
        if ($match_cell) {
          $check_row = $row;
          $check_cell = $match_cell; 
          last; 
        }
      }
      ok($check_row, "Found confirmed table row for $check");
      if ($in_pl) {
        ok(has_image($check_cell, 'pick_list.gif'), "$check PL icon displayed in confirmed table for $screens{$screen}->{'title'} screen");
      } else {
        ok(!has_image($check_cell, 'pick_list.gif'), "$check PL icon NOT displayed in confirmed table for $screens{$screen}->{'title'} screen");
      }        
    }
  }
}

# Test "See Above" functionality for FT entries. Make sure that if one
# FT entry has been added to the patient, the other checkboxes are still
# available (and the one that has been added is not available)
$db->execute('DELETE FROM alg WHERE ibex=? AND site=?', $ibex, $site);
foreach my $screen (IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS()) {
  my $type = $screen . 'O';
  my $id_sql = 'SELECT max(id)+1 AS id FROM idx WHERE type=? AND site=?';
  my $start_id = $db->select_row($id_sql, $type, $site)->{'id'} || 1;
  my @new_entries = (
    {
      'site'   => $site,
      'type'   => $type,
      'status' => 'Y',
      'misc'   => 'N',
      'name'   => 'FT Option #1 - ' . $screen,
      'id'     => $start_id,
      'misc2'  => '',
    },
    {
      'site'   => $site,
      'type'   => $type,
      'status' => 'Y',
      'misc'   => 'N',
      'name'   => 'FT Option #2 - ' . $screen,
      'id'     => ($start_id + 1),
      'misc2'  => '',
    },
  );    
  foreach(@new_entries) {
    table_insert('idx', $_);
    push(@inserts, $_);
        
    # Duplicate current med FT options as medication reconciliation FT options
    if ($screen eq IBEX::AlgMed::CURRENT_MEDICATIONS()) {
      my %copy = %{$_};
      $copy{'type'} = 'RO';
      $copy{'id'} = $db->select_row($id_sql, 'RO', $site)->{'id'} || 1;
      table_insert('idx', \%copy);
      push(@inserts, \%copy);
    }
  }
  
  my $AlgMed = IBEX::AlgMed->new({
    'target' => $screen,
    'db'     => $db,
    'site'   => $site,
    'ibex'   => $ibex,
    'drs'    => $DRS,
    'org'    => $ORG,
  });
  
  my @ft_options = @{$AlgMed->get_free_text_options()};
  my $add_option = $ft_options[0];
  my $alg_entry = {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => IBEX::AlgMed::FREE_TEXT(),
    'usr'          => 1,
    'usrchg'       => 0,
    'dateadd'      => $date,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $site,
    'name'         => $add_option->{'name'},
    'type'         => $screen,
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  };
  table_insert('alg', $alg_entry);
  push(@inserts, $alg_entry);
  
  my $url = $base_url . '&aorm=' . $screen . '&tab=l'; 
  fetch_page($mech, $url);
  my $tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
  my $row = $tbl->{'rows'}->[0];
  unless(ok((grep { $_->{'text'} eq $alg_entry->{'name'} } @{$row->{'cells'}}), "Found FT entry $alg_entry->{'name'} in confirmed table on $screens{$screen}->{'title'} screen")) {
    table_dump($tbl);
  }
  
  my $tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
  my @rows = ($tbl->{'rows'}->[-3], $tbl->{'rows'}->[-2]);
  foreach my $row (@rows) {
    my $cbx_cell = $row->{'cells'}->[0];
    my $name = $row->{'cells'}->[1]->{'text'};
    if ($name ne $alg_entry->{'name'}) {
      like($cbx_cell->{'content'}, qr/checkbox.+"free_cb(?:_alg)?\|\d+"/i, "Found checkbox for FT option '$name' on $screens{$screen}->{'title'} screen");
    } else {
      is($cbx_cell->{'text'}, 'See Above', "Found 'See Above' for FT option '$name' on $screens{$screen}->{'title'} screen");
    }
    unlike($cbx_cell->{'content'}, qr/title\s*=\s*"Confirmed as/i, "FT option '$name' does not have 'Confirmed as' mouseover on $screens{$screen}->{'title'} screen");    
  }
} #"

# Go to medication reconciliation and make sure the reconciliation option that 
# matches the name of an FT med option already on the patient, still has a
# checkbox that displays.
my $url = $base_url . '&aorm=R';
fetch_page($mech, $url);
my $tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
my $AlgMed = IBEX::AlgMed->new({
  'target' => 'R',
  'db'     => $db,
  'site'   => $site,
  'ibex'   => $ibex,
  'drs'    => $DRS,
  'org'    => $ORG,
});  
my @ft_options = @{$AlgMed->get_free_text_options()};
foreach my $opt (@ft_options) {
  has_checkbox($mech, {'value' => $opt->{'name'}}, 'R', '');
}
foreach my $row (@{$tbl->{'rows'}}) {
  foreach my $cell (@{$row->{'cells'}}) {
    unlike($cell->{'text'}, qr/See Above/i, "Did not find 'See Above' text in place of reconciliation option");
  }
}

my $test_pv = 0;
my $archive_ibex = $ibex;
my ($tries, $archive_pat);
while($archive_ibex >= $ibex && ++$tries < 20) {
  $archive_pat = get_test_patient({'site' => $site}, 1)->get_all_fields();
  $archive_ibex = $archive_pat->{'ibex'};
}
set_field('pat', "ibex='$ibex'", 'medrec', $medrec);
if (ok($archive_ibex && $archive_ibex < $ibex, 'Found archive patient ibex number')) {
  set_field('hst', "ibex='$archive_ibex'", 'medrec', $medrec);
  $test_pv = 1;
} else {
  diag("Could not find archive patient for previous visit testing!");
}

# Test previous visit unconfirmed allergy entries vs. confirmed. Make sure that
# if an entry was inactive on the previous visit, after it is confirmed, it no
# longer has the 'N/A' checkbox.
if ($test_pv) {
  cleanup();
  my $screen = IBEX::AlgMed::ALLERGIES();
  my $archive_dateadd = substr(IBEX::Time::subtract_days(30, $date), 0, 12);
  my $archive_confirmed_alg = 'Synthroid';
  my $archive_confirmed_inactive_alg = 'Insulin';
  my @previous_visit_allergies = (
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12347',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::INACTIVE(),
      'site'         => $site,
      'name'         => $archive_confirmed_alg,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      'form_id'      => 1003,
    },  
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12346',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::INACTIVE(),
      'site'         => $site,
      'name'         => $archive_confirmed_inactive_alg,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      'form_id'      => 1001,
    },    
  );

  my @current_visit_allergies;
  foreach(@previous_visit_allergies) {
    push(@inserts, $_);
    table_insert('alg', $_); 
    my %current_visit_entry = %{$_};
    my $pv_num = $db->select_row('SELECT num FROM alg WHERE ibex=? AND type=? AND site=? AND name=?', @{$_}{'ibex','type','site','name'})->{'num'};
    if ($pv_num) {
      $current_visit_entry{'ibex'} = $ibex;
      $current_visit_entry{'previous_visit_num'} = $pv_num;
      $current_visit_entry{'status'} = IBEX::AlgMed::ACTIVE();
      push(@current_visit_allergies, \%current_visit_entry);
    }
    push(@inserts, \%current_visit_entry);
    table_insert('alg', \%current_visit_entry);    
  }
  if (@current_visit_allergies == @previous_visit_allergies) {
    my $url = $base_url . '&tab=pv&aorm=' . $screen;
    fetch_page($mech, $url);

    my $confirmed_tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
    foreach my $ca (@current_visit_allergies) {
      ok((grep { $_->{'allergy_col'}->{'text'} eq $ca->{'name'} } @{$confirmed_tbl->{'rows'}}), "Found expected allergy '$ca->{'name'}' in confirmed table");
    }
    
    my $failures;
    my $unconfirmed_tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
    foreach my $ua (@previous_visit_allergies) {
      my ($row) = (grep { $_->{'drug name_col'}->{'text'} eq $ua->{'name'} } @{$unconfirmed_tbl->{'rows'}});
      ok($row, "Found expected allergy '$ua->{'name'}' in unconfirmed/previous visit table");
      unless(unlike($row->{'not applicable_col'}->{'content'}, CHECKBOX_RE, 'Checkbox to N/A previous visit confirmed allergy (inactive) is not present')) {
        $failures++;
      }
      unless(like($row->{'add to visit_col'}->{'text'}, qr/see above/i, '"See Above" column for previous visit entry says "See Above"')) {
        $failures++;
      }
    }
    if($failures) {
      table_dump($unconfirmed_tbl);
    }
  } else {
    diag("Did not find all inserted allergies for testing across visits!");
  }
}

# Test some unconfirmed entries in current meds.
# Make sure that:
#   1) Meds on this visit that are rejected stay in the bottom table
#   2) Meds from a previous visit that are rejected or inactive do not appear
#      in the bottom table on the current visit
#   3) "Old style" rejected current meds still appear as confirmed in the
#      previous visit but do not appear on the current visit.
#   4) Duplicates of unconfirmed meds where details and name are the same,
#      but mmdc differ, will all display
if ($test_pv) {
  cleanup();
  my $screen = IBEX::AlgMed::CURRENT_MEDICATIONS();
  my $archive_dateadd = substr(IBEX::Time::subtract_days(100, $date), 0, 12);
  my $archive_confirmed_med = 'Tylenol 2';
  my $archive_rejected_med = 'Insulin';
  my $archive_unconfirmed_med = 'Synthroid';
  my $archive_inactive_med = 'Corticosteroids';
  my $old_style_rejected_med = 'Warfarin Sodium';
  my $same_name_med = 'Albuterol';
  my $same_name_different_details_med = 'Coumadin';
  my @previous_visit_current_meds = (
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12345',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::ACTIVE(),
      'site'         => $site,
      'name'         => $archive_confirmed_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      'form_id'      => 1000,
    },
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12346',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::ACTIVE(),
      'site'         => $site,
      'name'         => $archive_rejected_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::REJECTED(),
      'form_id'      => 1001,
    },
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12346',
      'usr'          => 0,
      'usrchg'       => 1,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::ACTIVE(),
      'site'         => $site,
      'name'         => $old_style_rejected_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::REJECTED(),
      'form_id'      => 1002,
    },
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12347',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::ACTIVE(),
      'site'         => $site,
      'name'         => $archive_unconfirmed_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
      'form_id'      => 1003,
    },
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12348',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::INACTIVE(),
      'site'         => $site,
      'name'         => $archive_inactive_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      'form_id'      => 1004,
    },
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12349',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::ACTIVE(),
      'site'         => $site,
      'name'         => $same_name_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      'form_id'      => 1005,
    },
    {
      'ibex'         => $archive_ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12349',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $archive_dateadd,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::ACTIVE(),
      'site'         => $site,
      'name'         => $same_name_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      'form_id'      => 1006,
    },
    {
      'ibex'         => $ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12350',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $date,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::ACTIVE(),
      'site'         => $site,
      'name'         => $same_name_different_details_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
      'form_id'      => 1007,
    },
    {
      'ibex'         => $ibex,
      'class'        => 0,
      'cat'          => 0,
      'drug'         => 'd12350',
      'usr'          => 1,
      'usrchg'       => 0,
      'dateadd'      => $date,
      'datechg'      => '',
      'status'       => IBEX::AlgMed::ACTIVE(),
      'site'         => $site,
      'name'         => $same_name_different_details_med,
      'type'         => $screen,
      'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
      'form_id'      => 1007,
      'dose'         => 100,
    },
  );
  foreach(@previous_visit_current_meds) {
    push(@inserts, $_);
    table_insert('alg', $_); 
  }
  my $url = $base_url . '&tab=pv&aorm=' . $screen;
  fetch_page($mech, $url);
  my $tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
  my %expected = (
    $archive_confirmed_med           => 1,
    $same_name_med                   => 2,
#    $same_name_different_details_med => 2,
  );
  my (%unexpected, %seen);
  foreach my $row (@{$tbl->{'rows'}}) {
    my $name = $row->{'drug name_col'}->{'text'};
    next unless $name =~ /\S/;
    next if ($row->{'cells'}->[0]->{'text'} =~ /^Add to Visit/);
    last if ($row->{'cells'}->[0]->{'text'} =~ /^Free Text/);
    unless(ok(exists $expected{$name}, "Found previous visit CM '$name' was expected in unconfirmed table when viewing current visit")) {
      $unexpected{$name}++;
    } else {
      $seen{$name}++;
      my ($entry) = grep { $_->{'name'} eq $name } @previous_visit_current_meds;
      if ($entry->{'provider'} ne 'ADT') {
        unlike($row->{'not applicable_col'}->{'content'}, CHECKBOX_RE, 'Checkbox to N/A previous visit confirmed CM is not present');
      } else {
        like($row->{'not applicable_col'}->{'content'}, CHECKBOX_RE, 'Checkbox to N/A previous visit external CM is present');
      }
    }
  }
  if (%unexpected) {
    diag(join(', ', map { "'$_'" } sort { lc $a cmp lc $b } keys %unexpected) . ' should not have appeared in the unconfirmed table on the current visit');
    table_dump($tbl);
  }
  unless(is_deeply(\%expected, \%seen, "Expected medications were found the expected number of times")) {
    table_dump($tbl); 
  }
  
  my $confirmed_tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
  ok(!@{$confirmed_tbl->{'rows'}}, 'No confirmed table rows found on current visit');
  
  # Now check the appearance of the confirmed and unconfirmed tables on the previous visit
  $url =~ s/$ibex/$archive_ibex/g;
  fetch_page($mech, $url);
  my $tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
  
  my %expected = (
    $archive_rejected_med    => 1,
    $archive_unconfirmed_med => 1,
  );
  my (%unexpectedm, %seen);
  foreach my $row (@{$tbl->{'rows'}}) {
    my $name = $row->{'drug name_col'}->{'text'};
    next unless $name =~ /\S/;
    next if ($row->{'cells'}->[0]->{'text'} =~ /^Add to Visit/);
    last if ($row->{'cells'}->[0]->{'text'} =~ /^Free Text/);
    unless(ok(exists $expected{$name}, "Found CM '$name' was expected in the unconfirmed table when viewing previous visit")) {
      $unexpected{$name}++;
    } else {
      $seen{$name}++;
    }
  }
  if (%unexpected) {
    diag(join(', ', map { "'$_'" } sort { lc $a cmp lc $b } keys %unexpected) . ' should not have appeared in the unconfirmed table on the previous visit');
    table_dump($tbl);    
  }
  unless(is_deeply(\%expected, \%seen, "Expected medications were found the expected number of times")) {
    table_dump($tbl); 
  }
  
  my %expected = (
    $archive_confirmed_med  => 1,
    $archive_inactive_med   => 1,
    $old_style_rejected_med => 1,
    $same_name_med          => 2,
  );
  my (%unexpected, %seen);
  my $confirmed_tbl = get_table($mech->content, {'id' => 'confirmedTable', 'body_only' => 1});
  foreach my $row (@{$confirmed_tbl->{'rows'}}) {
    my $name = $row->{'cells'}->[2]->{'text'};
    next unless $name =~ /\S/;
    unless(ok(exists $expected{$name}, "Found CM '$name' was expected in confirmed table when viewing previous visit")) {
      $unexpected{$name}++;
    } else {
      $seen{$name}++;
      my $last_cell_text = $row->{'cells'}->[-1]->{'text'};
      if ($name eq $archive_confirmed_med) {
        is($last_cell_text, 'Make inactive', 'Active current med has "Make inactive" link');
      } elsif ($name eq $archive_inactive_med) {
        is($last_cell_text, 'Make active', 'Inactive current med has "Make active" link');
      }
    }
  }
  if (%unexpected) {
    diag(join(', ', map { "'$_'" } sort { lc $a cmp lc $b } keys %unexpected) . ' should not have appeared in the confirmed table on the previous visit');
    table_dump($confirmed_tbl);    
  }
  unless(is_deeply(\%expected, \%seen, "Expected medications were found the expected number of times")) {
    table_dump($confirmed_tbl); 
  }
}

# Add a structured allergy entry, and make sure that an FT option with the
# same name can still be added.
cleanup();
my $screen = IBEX::AlgMed::ALLERGIES();
my $structured = {
  'ibex'         => $ibex,
  'class'        => 0,
  'cat'          => 0,
  'drug'         => 'd12347',
  'usr'          => 1,
  'usrchg'       => 0,
  'dateadd'      => substr(IBEX::Time::subtract_days(30, $date), 0, 12),
  'datechg'      => '',
  'status'       => IBEX::AlgMed::ACTIVE(),
  'site'         => $site,
  'name'         => 'Synthroid',
  'type'         => $screen,
  'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  'form_id'      => 1003,
};

my %ft = %{$structured};
$ft{'form_id'} = 0;
$ft{'drug'} = IBEX::AlgMed::FREE_TEXT();

my $rxl = {
  'site'     => $site,
  'usr'      => $DRS->{'num'},
  'type'     => $structured->{'type'},
  'brand'    => $structured->{'name'},
  'dnum'     => $structured->{'drug'},
  'multum'   => 0,
  'usage'    => 0,
  'class'    => 0,
  'cat'      => 0,
  'ndc'      => '',
  'dispense' => '',
  'qty'      => '',
  'unit'     => '',
  'drugcat'  => '',
  'listcat'  => '',
};

my $type = $structured->{'type'} . 'O';
my $id_sql = 'SELECT max(id)+1 AS id FROM idx WHERE type=? AND site=?';
my $id = $db->select_row($id_sql, $type, $site)->{'id'} || 1;
my $ft_opt = {
  'site'   => $site,
  'type'   => $type,
  'status' => 'Y',
  'misc'   => 'N',
  'name'   => $structured->{'name'},
  'id'     => $id,
  'misc2'  => '',
};

table_insert('alg', $structured);
table_insert('idx', $ft_opt);
push(@inserts, $structured, $ft_opt);

my $url = $base_url . '&tab=l&aorm=' . $screen;
fetch_page($mech, $url);
my $confirmed_tbl   = get_table($mech->content, {'id' => 'confirmedTable',   'body_only' => 1});
my $unconfirmed_tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
my ($confirmed_row) = grep { $_->{'allergy_col'}->{'text'} eq $structured->{'name'} } @{$confirmed_tbl->{'rows'}};
ok($confirmed_row, "Found confirmed structured allergy '$structured->{'name'}'");

my $unconfirmed_row = find_unconfirmed_row($unconfirmed_tbl, $ft_opt->{'name'});
if(ok($unconfirmed_row, "Found FT allergy option '$ft_opt->{'name'}'")) {
  my $cbx_cell = $unconfirmed_row->{'cells'}->[0];
  isnt($cbx_cell->{'text'}, 'See Above', "Did not find 'See Above' for FT option '$ft_opt->{'name'}' on $screens{$screen}->{'title'} screen");
  like($cbx_cell->{'content'}, CHECKBOX_RE, 'FT option checkbox cell appears to have a checkbox in it');
} else {
  diag("FT option row was not found!");
  table_dump($unconfirmed_tbl);
}
# Now add an FT allergy entry, and make sure that a structured entry with the
# same name can still be added.
cleanup();

table_insert('alg', \%ft);
table_insert('rxl', $rxl);
push(@inserts, \%ft, $rxl);

my $url = $base_url . '&tab=l&aorm=' . $screen;
fetch_page($mech, $url);
my $confirmed_tbl   = get_table($mech->content, {'id' => 'confirmedTable',   'body_only' => 1});
my $unconfirmed_tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
my ($confirmed_row) = grep { $_->{'allergy_col'}->{'text'} eq $ft{'name'} } @{$confirmed_tbl->{'rows'}};
ok($confirmed_row, "Found confirmed FT allergy '$ft{'name'}'");

my $unconfirmed_row = find_unconfirmed_row($unconfirmed_tbl, $rxl->{'brand'});
if(ok($unconfirmed_row, "Found structured allergy QL row for '$rxl->{'brand'}'")) {
  my $cbx_cell = $unconfirmed_row->{'cells'}->[0];
  isnt($cbx_cell->{'text'}, 'See Above', "Did not find 'See Above' for QL option '$rxl->{'brand'}' on $screens{$screen}->{'title'} screen");
  like($cbx_cell->{'content'}, CHECKBOX_RE, 'QL option checkbox cell appears to have a checkbox in it');  
} else {
  diag("QL row was not found!");
  table_dump($unconfirmed_tbl);
}

# Add a structured entry that has the same code as another structured entry,
# but different name, and make sure that the second entry CANNOT be added.
cleanup();
my %other_rxl = %{$rxl};
$other_rxl{'brand'} .= ' #2';

table_insert('alg', $structured);
table_insert('rxl', \%other_rxl);
push(@inserts, \%other_rxl);

fetch_page($mech, $url);
my $confirmed_tbl   = get_table($mech->content, {'id' => 'confirmedTable',   'body_only' => 1});
my $unconfirmed_tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
my ($confirmed_row) = grep { $_->{'allergy_col'}->{'text'} eq $structured->{'name'} } @{$confirmed_tbl->{'rows'}};
ok($confirmed_row, "Found confirmed structured allergy '$structured->{'name'}'");

my $unconfirmed_row = find_unconfirmed_row($unconfirmed_tbl, $other_rxl{'brand'});
if(ok($unconfirmed_row, "Found structured allergy QL row for '$other_rxl{'brand'}'")) {
  my $cbx_cell = $unconfirmed_row->{'cells'}->[0];
  is($cbx_cell->{'text'}, 'See Above', "Found 'See Above' for QL option '$other_rxl{'brand'}' (same code as $structured->{'name'}) on $screens{$screen}->{'title'} screen");
  like($cbx_cell->{'content'}, qr/title\s*=\s*"Confirmed as.+\Q$structured->{'name'}\E[^"]*/, "Found expected 'Confirmed as...' tiptext in checkbox cell"); 
  unlike($cbx_cell->{'content'}, CHECKBOX_RE, 'QL option checkbox cell appears to be lacking a checkbox');  
} else {
  diag("QL row was not found!");
  table_dump($unconfirmed_tbl);
}

# Add a structured entry that is the same as a QL entry. Make sure the QL
# entry CANNOT be added.
cleanup();

table_insert('alg', $structured);
table_insert('rxl', $rxl);

fetch_page($mech, $url);
my $confirmed_tbl   = get_table($mech->content, {'id' => 'confirmedTable',   'body_only' => 1});
my $unconfirmed_tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
my ($confirmed_row) = grep { $_->{'allergy_col'}->{'text'} eq $structured->{'name'} } @{$confirmed_tbl->{'rows'}};
ok($confirmed_row, "Found confirmed structured allergy '$structured->{'name'}'");

my $unconfirmed_row = find_unconfirmed_row($unconfirmed_tbl, $rxl->{'brand'});
if(ok($unconfirmed_row, "Found structured allergy QL row for '$rxl->{'brand'}'")) {
  my $cbx_cell = $unconfirmed_row->{'cells'}->[0];
  is($cbx_cell->{'text'}, 'See Above', "Found 'See Above' for QL option '$rxl->{'brand'}' (same name and code as $structured->{'name'}) on $screens{$screen}->{'title'} screen");
  unlike($cbx_cell->{'content'}, qr/title\s*=\s*"Confirmed as.+\Q$structured->{'name'}\E[^"]*/, "Did not find unexpected 'Confirmed as...' tiptext in checkbox cell (name and code match, no need for tiptext)"); 
  unlike($cbx_cell->{'content'}, CHECKBOX_RE, 'QL option checkbox cell appears to be lacking a checkbox');  
} else {
  diag("QL row was not found!");
  table_dump($unconfirmed_tbl);
}

# Add a multi-component structured entry that is unconfirmed. Make sure it can
# be added when there is nothing confirmed (yes, this broke once.)
cleanup();

foreach($multi_1, $multi_2) {
  $_->{'actionstatus'} = IBEX::AlgMed::UNCONFIRMED();
  table_insert('alg', $_);
  push(@inserts, $_);
}

my $url = $base_url . '&tab=pv&aorm=' . $screen;
fetch_page($mech, $url);
my $unconfirmed_tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
my $unconfirmed_row = find_unconfirmed_row($unconfirmed_tbl, $multi_1->{'parent_name'});
if(ok($unconfirmed_row, "Found structured multi-component allergy unconfirmed row for '$multi_1->{'parent_name'}'")) {
  my $cbx_cell = $unconfirmed_row->{'cells'}->[0];
  isnt($cbx_cell->{'text'}, 'See Above', "Did not find 'See Above' for unconfirmed '$multi_1->{'parent_name'}' on $screens{$screen}->{'title'} screen");
  like($cbx_cell->{'content'}, CHECKBOX_RE, 'Unconfirmed option checkbox cell appears to have a checkbox in it');  
} else {
  diag("Previous visit row was not found!");
  table_dump($unconfirmed_tbl);
}

# Add two instances of the same drug (with different codes) to the QL and make
# sure that both checkboxes are initially available, but once one of the enties
# has been added to the patient, neither checkbox is available.
cleanup();
my %new_rxl = %{$rxl};
$new_rxl{'dnum'} .= 1;
$new_rxl{'reaction'} .= 1;
table_insert('rxl', $rxl);
table_insert('rxl', \%new_rxl);

my $url = $base_url . '&tab=l&aorm=' . $screen;
fetch_page($mech, $url);
my $unconfirmed_tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
my @unconfirmed_rows = find_unconfirmed_row($unconfirmed_tbl, $rxl->{'brand'});
if(is(@unconfirmed_rows, 2, "Found two QL rows for $rxl->{'brand'}")) {
  my $i;
  foreach(@unconfirmed_rows) {
    my $cbx_cell = $_->{'cells'}->[0];
    isnt($cbx_cell->{'text'}, 'See Above', "Did not find 'See Above' for QL entry $rxl->{'brand'}' #" . ++$i . " on $screens{$screen}->{'title'} screen");
    like($cbx_cell->{'content'}, CHECKBOX_RE, 'QL entry checkbox cell appears to have a checkbox in it');   
  }  
} else {
  diag("Did not find expected number of QL rows");
  table_dump($unconfirmed_tbl); 
}

table_insert('alg', $structured);
fetch_page($mech, $url);
my $unconfirmed_tbl = get_table($mech->content, {'id' => 'unconfirmedTable', 'body_only' => 1});
my @unconfirmed_rows = find_unconfirmed_row($unconfirmed_tbl, $rxl->{'brand'});
if(is(@unconfirmed_rows, 2, "Found two QL rows for $rxl->{'brand'}")) {
  my $i;
  foreach(@unconfirmed_rows) {
    my $cbx_cell = $_->{'cells'}->[0];
    is($cbx_cell->{'text'}, 'See Above', "Found 'See Above' for QL entry '$rxl->{'brand'}' #" . ++$i . " on $screens{$screen}->{'title'} screen");
    unlike($cbx_cell->{'content'}, qr/title\s*=\s*"Confirmed as.+\Q$structured->{'name'}\E[^"]*/, "Did not find unexpected 'Confirmed as...' tiptext in checkbox cell"); 
    unlike($cbx_cell->{'content'}, CHECKBOX_RE, 'QL entry checkbox cell appears to be lacking a checkbox');  
  }  
} else {
  diag("Did not find expected number of QL rows"); 
  table_dump($unconfirmed_tbl);
}

# TODO: Some way of knowing when a lack of FT options breaks the screen display
# (As of 10/16/12, it did, but fixed on 10/22/12)
# TODO: More complicated pick list icon tests, test search results, more advanced 
# unconfirmed entry testing.
# TODO: Test alternate names in class/cat tab on Allergies

sub check_missing_ids {
  my ($content, $screen, $tab, $gothie) = @_;
  
  my %all = (
    'Medical Record Number' => 1,
    'Account Number'        => 1,
    'Person ID'             => 1,
  );
  
  my $res = $db->select_row('SELECT person,acctnum,medrec FROM pat WHERE ibex=?', $ibex);
  $all{'Medical Record Number'} = 0 if ($res->{'medrec'}  =~ /\S/);
  $all{'Account Number'}        = 0 if ($res->{'acctnum'} =~ /\S/  || !$gothie);
  $all{'Person ID'}             = 0 if ($res->{'person'}  =~ /\S/  || !$gothie);

  my $missing_re = qr/You may not be viewing all entered allergies and medications for this patient because/;
  my $patneed_re = qr/\Q not assigned. The patient needs \E.+ before you can view all allergy and medication entries/;
  
  my @missing = grep { $all{$_} } keys %all;
  my @present = grep { !$all{$_} } keys %all;
  
  if (@missing) {
    like($content, $missing_re, 'Missing identifier prefix found on ' . $screens{$screen}->{'title'} . ' tab ' . $tab);
    foreach(@missing) {
      like($content, qr/<span class="strong_info">[^<]*$_[^>]*<\/span>/, 'Missing ' . $_ . ' found on ' . $screens{$screen}->{'title'} . ' tab ' . $tab);
    }
    like($content, $patneed_re, 'Missing identifier suffix found on ' . $screens{$screen}->{'title'} . ' tab ' . $tab);
  } else {
    unlike($content, $missing_re, 'Missing identifier prefix not found on ' . $screens{$screen}->{'title'} . ' tab ' . $tab);
    unlike($content, $patneed_re, 'Missing identifier suffix not found on ' . $screens{$screen}->{'title'} . ' tab ' . $tab);
  }
  foreach(@present) {
    unlike($content, qr/<span class="strong_info">[^<]*$_[^>]*<\/span>/, 'Present ' . $_ . ' not found on ' . $screens{$screen}->{'title'} . ' tab ' . $tab);
  }

  return;
}

# Change all modified settings back to their originals
sub cleanup {
  if ($db) {
    $db->execute("DELETE FROM logg WHERE usr=$DRS->{'num'} AND site=$site AND logdate like '$logdate%' AND ip='127.0.0.1'");
    $db->execute('DELETE FROM alg WHERE site=? AND ibex=?', $site, $ibex);
    $db->execute('DELETE FROM rxl WHERE usr=? AND type IN(?,?)', $DRS->{'num'}, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS_RXL());
  }
  
  foreach(@inserts) {
    if($_->{'ibex'}) {
      $db->execute('DELETE FROM alg WHERE site=? AND ibex=? AND name=?', @{$_}{'site','ibex','name'}); 
    } elsif ($_->{'brand'}) {
      $db->execute('DELETE FROM rxl WHERE site=? AND usr=? AND brand=?', @{$_}{'site','usr','brand'});
    } else {
      $db->execute('DELETE FROM idx WHERE site=? AND type=? AND name=?', @{$_}{'site','type','name'});
    }
  }
  
  if ($fatal_backup && -e $fatal_backup) {
    rename($fatal_backup, $fatal);
  }
}

sub find_unconfirmed_row {
  my ($tbl, $match) = @_;
  
  my @unconfirmed_rows;
  foreach my $row (@{$tbl->{'rows'}}) {
    if (grep { $_->{'text'} eq $match } @{$row->{'cells'}}) {
      push(@unconfirmed_rows, $row);
    } 
  }
  
  return wantarray ? @unconfirmed_rows : $unconfirmed_rows[0];
}

# Pull a table out of HTML content
#
# 0: HTML content
# 1: Hash ref of arguments. Supports:
#      id : Id of table to get
#      body_only: If set, returns only the table rows that are found 
#                 after the header row
sub get_table {
  my ($content, $table_info) = @_;
  
  my $table_id = $table_info->{'id'};
  my $uniq = 0;
  my $tbl = {};
  
  $content =~ s/\n/\\n/g;
  $content =~ s/</\n</g;
  $content =~ s/>/>\n/g;
  $content =~ s/\n+/\n/g;

  my @content = split(/\n/, $content);
  my ($seen_content, $in_table, $cur_tid, $prev_tag);
  foreach(@content) {
    $seen_content .= $_ . "\n";
    if (/<table/i) {
      $in_table++;
      /<table([^>]+)>/i;
      my %attribs = _get_node_attributes($1);
      $cur_tid = $attribs{'id'} ? $attribs{'id'} : 'table' . ++$uniq;
      foreach(keys %attribs) {
        $tbl->{$cur_tid}->{$_} = $attribs{$_};
      }
    }
    if (/<\/table/i) {
      $in_table--;
      $in_table = 0 if $in_table < 0;
      $cur_tid = undef;
    }
    next unless $in_table;    

    if (/<tr([^>]*)>/i) {
      next if ($prev_tag eq 'tr');
      $prev_tag = 'tr';
      my %attribs = _get_node_attributes($1);
      push(@{$tbl->{$cur_tid}->{'rows'}}, \%attribs);
    }
    if (/<(t[dh])([^>]*)>/i) {
      $tbl->{$cur_tid}->{'rows'} = [{}] unless exists $tbl->{$cur_tid}->{'rows'};
      my ($cell, $attr) = ($1, $2);
      
      my %attribs = _get_node_attributes($attr);
      $attribs{'type'} = $prev_tag = lc $cell;
            
      my ($remaining_content) = ($content =~ /^\Q$seen_content\E(.*)$/s);
      my $cell_content;
      foreach(split(/\n/, $remaining_content)) {
        last if /<\/$cell>/;
        $cell_content .= $_;
      }
      
      _set_cell_content($cell_content, \%attribs);
      _set_cell_text($attribs{'content'}, \%attribs);
      
      push(@{$tbl->{$cur_tid}->{'rows'}->[-1]->{'cells'}}, \%attribs); 

      if (!exists $tbl->{$cur_tid}->{'_header_row'}) {
        foreach my $row (@{$tbl->{$cur_tid}->{'rows'}}) {
          last if $row eq $tbl->{$cur_tid}->{'rows'}->[-1];
          if (ref $row->{'cells'} eq ref [] && 
              @{$row->{'cells'}} > 1 && !grep { $_->{'type'} ne 'th' } @{$row->{'cells'}}) {
            $tbl->{$cur_tid}->{'_header_row'} = $row;
            last;
          }
        }
      }
      if (exists $tbl->{$cur_tid}->{'_header_row'}) {
        my $cur_col = scalar @{$tbl->{$cur_tid}->{'rows'}->[-1]->{'cells'}} - 1;
        my $col = $tbl->{$cur_tid}->{'_header_row'}->{'cells'}->[$cur_col]->{'text'};
        $attribs{'column'} = $col;
        $tbl->{$cur_tid}->{'rows'}->[-1]->{lc $col . '_col'} = \%attribs;
        $tbl->{$cur_tid}->{'_header_row'}->{lc $col . '_col'} = $tbl->{$cur_tid}->{'_header_row'}->{'cells'}->[$cur_col];
      }
    }
  }
  
  my $t = $table_id =~ /\S/ ? $tbl->{$table_id} : $tbl;
  foreach(keys %{$t}) {
    if ($_ eq '_header_row' && $table_info->{'body_only'}) {
      my $start_row = $t->{'_header_row'};
      my @new_rows;
      foreach(@{$t->{'rows'}}) {
        if ($_ eq $t->{'_header_row'}) {
          $t->{'_header_row'} = undef;
          next;
        }
        next if $t->{'_header_row'};
        push(@new_rows, $_);
      }
      $t->{'rows'} = \@new_rows;       
    }
    delete $t->{$_} if /^_/;
  }
  
  $t->{'id'} = $table_info->{'id'};
  $t->{'rows'} ||= [];
  return $t;
}

# Note: All of these "has_*" routines that call _has_form_element and deal with
# input elements can take a hashref as the second parameter that will allow you
# to specify a certain attribute to search for. By default they take a scalar 
# to specify the name, but you can do:
# has_checkbox($mech, {'value' => 'Foobar'}, $screen, $tab) to look for a
# checkbox that has the value 'Foobar'.
sub has_checkbox {
  my ($mech, $cbx_name, $screen, $tab) = @_;
  
  my $l = (caller())[2];
  _has_form_element($mech, $cbx_name, $screen, $tab, 'checkbox', $l);
}

sub has_hidden_input {
  my ($mech, $hidden_name, $screen, $tab) = @_;
  
  my $l = (caller())[2];
  _has_form_element($mech, $hidden_name, $screen, $tab, 'hidden', $l);
}

sub has_image {
  my ($cell, $img_src) = @_;
  
  if ($cell->{'content'} =~ /<img[^>]+src\s*=\s*['"]?.*?\Q$img_src\E/i) { #'
    return 1;
  }
  return 0;
}

sub has_string {
  my ($string, $output) = @_;
  my ($string2, $string3) = ($string, $string);
  $string2 =~ tr/"//d; #"
  $string3 = quotemeta($string3);
  $string3 =~ s/\s+/\s*/g;

  return ($output =~ /\Q$string/i  ||
          $output =~ /\Q$string2/i ||
          $output =~ /$string3/i);
}

sub has_submit {
  my ($mech, $submit_value, $screen, $tab) = @_;
 
  my $l = (caller())[2];
  _has_form_element($mech, $submit_value, $screen, $tab, 'submit', $l);
}

sub has_text_input {
  my ($mech, $text_name, $screen, $tab) = @_;
  
  my $l = (caller())[2];
  _has_form_element($mech, $text_name, $screen, $tab, 'text', $l);
}

our %inits = ();
sub inits {
  my $num = shift;
  
  unless(exists $inits{$num}) {
    $inits{$num} = $db->select_row('SELECT init FROM drs WHERE num=?', $num)->{'init'};
  }
  
  return $inits{$num};
}

sub lacks_submit {
  my ($mech, $submit_value, $screen, $tab) = @_;
 
  my $l = (caller())[2];
  my $form;
  eval {
    $form = $mech->form_number(1);
  };
  if ($@) {
    diag("Error getting form at " . $mech->uri . ": $@");
    page_content($mech);
    return;
  }
  like($form->action, qr/ibex1t\.ibx/, "$l: Found expected form action on $screens{$screen}->{'title'} tab $tab");

  my $found_submit = grep { $_->{'type'} eq 'submit' && $_->{'value'} eq $submit_value } @{$form->{'inputs'}};
  my $msg = "$l: Did not find submit '$submit_value' on $screens{$screen}->{'title'}";
  if ($tab =~ /\S/) {
    $msg .= " tab $tab";
  }
  unless(ok(!$found_submit, $msg)) {
    page_content($mech);
  }
  
  return;
}

# Print page content, but strip stuff that we know we don't care about.
sub page_content {
  my $mech = shift;
  
  my $content = $mech->content;
  $content =~ s/<a class="toolbar[^"]+"[^>]+>[^>]+<\/a>\n?//gi; #"
  $content =~ s/\n+\s+\n+/\n/g;
  
  diag($content);
}

sub set_grid {
  my ($position, $new_value) = @_;

  substr($grid, $position, 1, $new_value);

  return set_field('drs', "num=$DRS->{'num'}", 'grid', $grid);
}

sub set_opts {
  my ($position, $new_value) = @_;

  substr($opts, $position, 1, $new_value);

  return set_field('org', "site=$site", 'opts', $opts);
}

sub set_shw {
  my ($position, $new_value) = @_;

  substr($shw, $position, 1, $new_value);

  return set_field('drs', "num=$DRS->{'num'}", 'shw', $shw);
}

sub table_dump {
  my $tbl = shift;
  
  my (@hdr, @lengths);
  if(!ref $tbl->{'rows'}->[0]) {
    diag("Problem parsing table '$tbl->{'id'}'? Content below");
    page_content($mech);
    diag("\n\nTable:");
    diag(Dumper($tbl));
    return;
  }
  diag("Found rows:");
  for(my $i = 0; $i < @{$tbl->{'rows'}->[0]->{'cells'}}; $i++) {
    my $col_length = 0;
    foreach my $row (@{$tbl->{'rows'}}) {
      my $cell = $row->{'cells'}->[$i];
      my $cur_col_length = exists $cell->{'text'} ? length($cell->{'text'}) : 0;
      if ($cur_col_length > $col_length) {
        $col_length = $cur_col_length;
      }

      if ($row eq $tbl->{'rows'}->[0]) {
        my $header_text;
        if (exists $cell->{'column'}) {
          $header_text = $cell->{'column'};
          $cur_col_length = length($header_text);
          if ($cur_col_length > $col_length) {
            $col_length = $cur_col_length;
          }
        }
        push(@hdr, $header_text);
      }
    }
    push(@lengths, $col_length);
  }

  if (@hdr) {
    my $i = 0;
    diag(join('|',  
      map { $_ = sprintf('%-' . $lengths[$i] . 's', $_); $i++; $_; } @hdr)
    );
  }
  foreach my $row (@{$tbl->{'rows'}}) {
    my $i = 0;
    diag(join('|',  
      map { 
        my $v;
        if (exists $_->{'content'} && $_->{'content'} =~ CHECKBOX_RE) {
          $v = ($_->{'content'} =~ /checked/i ? '[x]' : '[]');
        }
        $v .= (exists $_->{'text'} && $_->{'text'} =~ /\S/ ? ' ' . $_->{'text'} : '');
        my $t = sprintf('%-' . $lengths[$i] . 's', $v); 
        $i++;
        $t;
      } @{$row->{'cells'}})
    ); 
  } 
}

sub trim {
  my $val = shift;
  
  $val =~ s/^\s+//;
  $val =~ s/\s+$//;
  
  return $val;
}

sub _get_node_attributes {
  my $content = shift;
  
  my %attr;
  $content =~ s/\s*=\s*/=/g;
  my @parts = ($content =~ /(\w+=".*?")|(\w+=[^ ]+)/g);
  foreach(@parts) {
    my ($key, $val) = split(/=/, $_);
    $val =~ s/^"//;
    $val =~ s/"$//;
    $val =~ s/\\n/\n/g;
    next unless $key =~ /\S/;
    $attr{$key} = $val;
  }
  
  return %attr;  
}

sub _has_form_element {
  my ($mech, $elem, $screen, $tab, $elem_type, $l) = @_;

  my $form;
  eval {
    $form = $mech->form_number(1);
  };
  if ($@) {
    diag("Error getting form at " . $mech->uri . ": $@");
    page_content($mech);
    return 0;
  }
  
  my $place = "on $screens{$screen}->{'title'}";
  if ($tab =~ /\S/) {
    $place .= " tab $tab";
  }
  like($form->action, qr/ibex1t\.ibx/, "$l: Found expected form action $place");
  
  my $match;
  if (ref $elem eq ref {}) {
    $match = (keys %{$elem})[0];
    $elem  = (values %{$elem})[0];
  } else {
    $match = $elem_type eq 'submit' ? 'value' : 'name';
  }
  foreach my $inp (@{$form->{'inputs'}}) {
    next unless $inp->{'type'} eq 'checkbox';
    foreach my $opt (@{$inp->{'menu'}}) {
      if(defined $opt->{'value'} && !exists $inp->{'value'}) {
        $inp->{'value'} = $opt->{'value'};
      } 
      if(defined $opt->{'name'} && !exists $inp->{'name'}) {
        $inp->{'name'} = $opt->{'name'}; 
      }
    }
  }
  my $found_elem = grep { $_->{'type'} eq $elem_type && $_->{$match} eq $elem } @{$form->{'inputs'}};
  unless(ok($found_elem, "$l: Found $elem_type input '$elem' $place")) {
    page_content($mech);
    return 0;
  }

  # All forms should have the p= hidden input with the patient's ibex number
  $found_elem = grep { $_->{'type'} eq 'hidden' && $_->{'name'} eq 'p' && $_->{'value'} eq $ibex } @{$form->{'inputs'}};
  unless(ok($found_elem, "$l: Found hidden input 'p' with correct value $place")) {
    page_content($mech);
    return 0;
  }
  
  # If we got the $screen param, make sure the form has the aorm= hidden input.
  # (All forms should have this as well.)
  if ($screen) {
    $found_elem = grep { $_->{'type'} eq 'hidden' && $_->{'name'} eq 'aorm' && $_->{'value'} eq $screen } @{$form->{'inputs'}};
    unless(ok($found_elem, "$l: Found hidden input 'aorm' with correct value $place")) {
      page_content($mech);
      return 0;
    }
  }
   
  return 1;
}

sub _set_cell_content {
  my ($cell_content, $cell) = @_;
  
  $cell_content =~ s/\\n/\n/g;
  $cell_content =~ s/>\s+</></g;
  $cell_content =~ s/\n\s+/\n /g;
  $cell->{'content'} = trim($cell_content);
  
  return;
}

sub _set_cell_text {
  my ($cell_content, $cell) = @_;
  
  $cell_content =~ s/<\/?[^>]*>/ /gm;
  $cell_content =~ tr/ / /s;
  $cell_content =~ /\n\s+/g;
  $cell_content = IBEX::Escape::html_unescape($cell_content);
  $cell_content =~ s/&nbsp;/ /g;
  $cell->{'text'} = trim($cell_content) . '';
  
  return;
}
