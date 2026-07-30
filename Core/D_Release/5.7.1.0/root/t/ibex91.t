# Tests display of data on the Chart Coding screen.
#
# R. Rarey 07/01/2010
use strict;
use Test::More 'no_plan';

use constant {
  DEBUG      => 0,

  URL        => "ibex91.ibx?p=%s",
  URL_PREFIX => "http://localhost/",
};

END{ cleanup(); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use_ok('Data::Dumper');
use_ok('IBEX::DB');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Transaction');
use_ok('IBEX::Utils');
use_ok('HTML::TableExtract');
use_ok('Test::WWW::Mechanize');
use TestMethods;

require_ok('lib57.ibx');

# Site and login information
my $SITE = 255;
my $username = 'RR';
my $password = '1';

# Regular expression that Chart Coding screen table header titles
my $header_re = qr/(Type|Status|Code|Description|Qty|Pts|Intervention Level|Date)/i;

my $DB = IBEX::DB->create();
my $ORG = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
my $IBEX = IBEX::Time::timestamp();
my $HST_IBEX = IBEX::Time::subtract_days(10) . '32';
my $logdate = substr($IBEX, 0, 8);

# Test patient data
my @patients = (
  {
    'table'   => 'pat',
    'values' => {
      'ibex'     => $IBEX,
      'site'     => $SITE,
      'lname'    => 'ibex91',
      'fname'    => 'Test',
      'gender'   => 'M',
      'age'      => '10',
      'ageunits' => 'Y',

    },
  },
  {
    'table'  => 'hst',
    'values' => {
      'ibex'         => $HST_IBEX,
      'site'         => $SITE,
      'lname'        => 'ibex91',
      'fname'        => 'Test',
      'gender'       => 'M',
      'age'          => '10',
      'ageunits'     => 'Y',
      'ibex_dt'      => substr($HST_IBEX,0,4) . '-' . substr($HST_IBEX,4,2) . '-' .
                        substr($HST_IBEX,6,2) . ' ' . substr($HST_IBEX,8,2) . ':' .
                        substr($HST_IBEX,10,2) . ':' . substr($HST_IBEX,12,2),
      'exitdate_sdt' => substr($IBEX,0,4) . '-' . substr($IBEX,4,2) . '-' .
                        substr($IBEX,6,2) . ' ' . substr($IBEX,8,2) . ':' .
                        substr($IBEX,10,2) . ':00',
    },
  },
);

my $svctype = 8182;
set_field('org', "site=$SITE", 'visitsvc', $svctype);
set_field('org', "site=$SITE", 'svccs', $SITE);
set_field('org', "site=$SITE", 'loginto', 240);
set_field('org', "site=$SITE", 'expdays', 365);
set_field('org', "site=$SITE", 'timeout', 240);
set_field('org', "site=$SITE", 'ldapserver', '');
set_field('org', "site=$SITE", 'ldapport', 0);
set_field('org', "site=$SITE", 'gotord', 'S');
set_field('org', "site=$SITE", 'gotrad', 'S');
set_field('org', "site=$SITE", 'orderentry', 'NYYNNZZZZZZZZZZZZZZZZZZZZ');

# Get drs information, set the Chart Coding usage agreement flag
my $DRS = $DB->select_row("SELECT * FROM drs WHERE site=? AND loginid=?", $SITE, $username);
my $shw = $DRS->{'shw'};
substr($shw, 25, 1, 'Y');
$DB->execute("UPDATE drs SET shw=? WHERE num=?", $shw, $DRS->{'num'});

# Insert test patients
foreach my $pat (@patients) {
  my @cols = keys(%{$DB->select_row("SELECT TOP 1 * FROM $pat->{'table'}")});
  my %data;
  foreach(@cols) {
    $data{$_} = ($pat->{'values'}->{$_} || '0');
  }
  insert_check($pat->{'table'}, \%data);
  create_emr_file($pat->{'values'}->{'ibex'});
}

my $mech =  Test::WWW::Mechanize->new(autocheck => 1, stack_depth => 5);

# Cannot test if we can't log in to the site...
exit unless(site_login($mech, $SITE, $username, $password));

# Test trx entries
my @trx = (
  {
    'service'   => 210,
    'type'      => 'Q',
    'name'      => 'Complex Nurse assessment',
    'qty'       => 1,
    'alienkey'  => 'PT_26',
    'amt'       => 1,
    'face'      => 'S',
    'svctype'   => $svctype,
    'apc'       => '',
    'lvlpts'    => 5,
    'rvu'       => 0,
    'lmrp'      => 'N',
    'cpt'       => '',
    'riskred'   => '',
    'riskgreen' => 'P',
  },
  {
    'service'   => 210,
    'type'      => 'Q',
    'name'      => 'Ring Removal',
    'qty'       => 1,
    'alienkey'  => 'PT_82',
    'amt'       => 1,
    'face'      => 'S',
    'svctype'   => $svctype,
    'apc'       => '',
    'lvlpts'    => 10,
    'rvu'       => 0,
    'lmrp'      => 'N',
    'cpt'       => '',
    'riskred'   => 'HL2',
    'riskgreen' => 'H',
  },
  {
    'service'   => 210,
    'type'      => 'Q',
    'name'      => 'Security @ BS',
    'qty'       => 1,
    'alienkey'  => 'PT_86',
    'amt'       => 1,
    'face'      => 'S',
    'svctype'   => $svctype,
    'apc'       => '',
    'lvlpts'    => 20,
    'rvu'       => 0,
    'lmrp'      => 'N',
    'cpt'       => '',
    'riskred'   => '',
    'riskgreen' => 'H',
  },
  {
    'service'   => 210,
    'type'      => 'Q',
    'name'      => 'Arrival via EMS',
    'qty'       => 1,
    'alienkey'  => 'PT_15',
    'amt'       => 1,
    'face'      => 'S',
    'svctype'   => $svctype,
    'apc'       => '',
    'lvlpts'    => 40,
    'rvu'       => 0,
    'lmrp'      => 'N',
    'cpt'       => '',
    'riskred'   => 'HL1',
    'riskgreen' => 'H',
  },
  {
    'service'   => 1000,
    'type'      => 'I',
    'name'      => 'NURSING ASSESSMENT: ABDOMEN',
    'qty'       => 1,
    'alienkey'  => 'A',
    'amt'       => 0,
    'face'      => '',
    'svctype'   => 0,
    'apc'       => '',
    'lvlpts'    => 80,
    'rvu'       => 0,
    'lmrp'      => 'N',
    'cpt'       => '',
    'riskred'   => '166,40,3,146,148,157',
    'riskgreen' => '',
  },
  {
    'service'   => 1001,
    'type'      => 'I',
    'name'      => 'NURSING ASSESSMENT: FACE',
    'qty'       => 1,
    'alienkey'  => 'A',
    'amt'       => 0,
    'face'      => '',
    'svctype'   => 0,
    'apc'       => '',
    'lvlpts'    => 61,
    'rvu'       => 0,
    'lmrp'      => 'N',
    'cpt'       => '',
    'riskred'   => '40',
    'riskgreen' => 'P',
  },
  {
    'service'   => 1002,
    'type'      => 'I',
    'name'      => 'NURSING ASSESSMENT: BABY TOE',
    'qty'       => 1,
    'alienkey'  => 'A',
    'amt'       => 0,
    'face'      => '',
    'svctype'   => 0,
    'apc'       => '',
    'lvlpts'    => 12,
    'rvu'       => 0,
    'lmrp'      => 'N',
    'cpt'       => '',
    'riskred'   => '10',
    'riskgreen' => 'H',
  },
  {
    'service'   => 303,
    'type'      => 'I',
    'name'      => 'Co-sign',
    'qty'       => 1,
    'alienkey'  => 'A',
    'amt'       => 0,
    'face'      => '',
    'svctype'   => 0,
    'apc'       => '',
    'lvlpts'    => 0,
    'rvu'       => 0,
    'lmrp'      => 'N',
    'cpt'       => '',
    'riskred'   => '0',
    'riskgreen' => '0',
  },  
);

# Defines different test combinations of trx entries, based on positions of
# entries above
my @trx_combos = (
  [0],
  [1],
  [1,2],
  [4,5],
  [2,3,4],
  [1,2,3,4],
  [1,2,5],
  [1,2,4],
  [2,5],
  [0 .. $#trx],
);

# Test svc data
my %svc = (
  'status'        => 'A',
  'site'          => $SITE,
  'dateadd'       => IBEX::Time::timestamp_no_seconds(),
  'datechg'       => IBEX::Time::timestamp_no_seconds(),
  'usradd'        => $DRS->{'num'},
  'usrchg'        => $DRS->{'num'},
  'amt'           => 0,
  'svctype'       => $svctype,
  'chgcode'       => '',
  'face'          => 'S',
  'apc'           => '',
  'cpt'           => '',
  'prompt'        => '',
  'promptreq'     => '',
  'lrreq'         => '',
  'billto'        => 'H',
  'maxqty'        => 4,
  'repeat'        => 'Y',
  'repeatby'      => 0,
  'specimens'     => '',
  'multi'         => 'N',
  'hcpcs'         => '',
  'blood'         => '',
  'micro'         => '',
  'timereq'       => '',
  'datereq'       => '',
  'task'          => 'Y',
  'lvlpts'        => 200,
  'lvlmin'        => 0,
  'department'    => 'MIC',
  'timeout'       => 0,
  'checkde'       => '',
  'cptmods'       => '',
  'pervisit'      => 'N',
  'cmt'           => '',
  'Lynx_Category' => 54201,
  'searchable'    => 'Y',
);

# Create necessary svc and svc_level entries based on trx entries.
# Give the svc_level entries level values that are different from the trx
# entries so we can test lookups vs. display of data as it was at the time
# the entry was created.
foreach my $trx(@trx) {
  next unless $trx->{'type'} eq 'Q';

  my $res = $DB->select_row("SELECT * FROM svc_level WHERE code=? AND site=?", $trx->{'alienkey'}, $SITE);
  if (!$res->{'code'}) {
    my $riskred = $trx->{'riskred'};
    if ($riskred =~ /\S/) {
      substr($riskred, -1, 1, (substr($riskred, -1, 1) + 1));
    } else {
      $riskred = 'HCC';
    }
    my %insert = ('site' => $SITE, 'code' => $trx->{'alienkey'}, 'id' => $riskred, 'misc2' => 'H');
    insert_check('svc_level', \%insert);

    my $res = $DB->select_row("SELECT * FROM svc WHERE code=? AND site=?", $trx->{'alienkey'}, $SITE);
    unless($res->{'code'}) {
      @svc{'code', 'name'} = @{$trx}{'alienkey', 'name'};
      insert_check('svc', \%svc);
    }
  }
}

# Store level type/id descriptions
my %levels;
my $sql = 'SELECT * FROM idx WHERE site=1 AND type=?';
while(my $res = $DB->select_rows($sql, 'LV')) {
  $levels{$res->{'misc2'}}->{$res->{'id'}} = $res->{'name'};
}
my $valid_levels = join('|', keys(%levels));
$valid_levels = qr/^$valid_levels$/;

# Test each patient with with all combinations of E/Point, show all and level calculation types
foreach my $pat (@patients) {
  my $ibex = $pat->{'values'}->{'ibex'};
  $DB->execute("DELETE FROM trx WHERE ibex=? AND site=?", $ibex, $SITE);
  my $PAT = $DB->select_row("SELECT * FROM $pat->{'table'} WHERE ibex=? AND site=?", $ibex, $SITE);


  # Use different combinations of trx entries
  foreach my $combo (@trx_combos) {
    my @trx_inserts = @trx[@{$combo}];
    foreach my $trx (@trx_inserts) {
      my %trx = %{$trx};
      IBEX::Transaction::add_transaction($DB, $SITE, $ibex, $DRS->{'num'}, $PAT, \%trx);
      my $res = $DB->select_row("SELECT * FROM trx WHERE ibex=? AND site=? AND name=? AND service=? AND type=?", $ibex, $SITE, @{$trx}{'name','service','type'});
      is($res->{'ibex'}, $ibex, "Added test trx record for $ibex in $pat->{'table'}");
    }

    foreach my $epoint ('Y', 'N') {
      foreach my $show_all ('Y', 'N') {
        foreach my $site_setting ('P','H') {
          # Update org.opts
          my $sql = 'SELECT opts FROM org WHERE site=?';
          my $opts = $DB->select_row($sql, $SITE)->{'opts'} || TestMethods::DEFAULT_ORG_OPTS();
          substr($opts, IBEX::OrgOptions::EM_LEVEL_CALC(), 1, $site_setting);
          substr($opts, IBEX::OrgOptions::EM_LEVEL_CALC_ALL(), 1, $show_all);
          substr($opts, IBEX::OrgOptions::CHARGE_CALCULATOR(), 1, $epoint);
          set_field('org', "site=$SITE", 'opts', $opts);
          
          # Calculate expected points total
          my $total_points;
          foreach my $trx (@trx_inserts) {
            $total_points += $trx->{'lvlpts'} if ($show_all eq 'Y' || ($site_setting eq 'P' && $trx->{'riskgreen'} !~ $valid_levels));
          }

          # Load page
          my $url = sprintf(URL_PREFIX . URL, $ibex);
          if(ok(fetch_page($mech, $url), "Loaded $url")) {
            my $content = $mech->content();

            # Try to parse the table
            my $te = HTML::TableExtract->new(headers => [$header_re]);
            $te->parse($content);
            my $table = ($te->tables())[0];

            # Can't do anything if we couldn't parse the table.
            unless(ok($table, "Parsed table at $url")) {
              diag("Could not parse table at $url.  Cannot verify coding screen content.");
              exit;
            }

            # Turn the table row content into a list of hash refs, with each hash
            # ref having keys named from the column heading
            my (@matched_cols, @col_names);
            my $col = 0;
            my $hrow = $table->{'hrow'};
            foreach(@{$table->{'hrow'}}) {
              if (${$_} =~ $header_re) {
                $col_names[$col] = $1;
                push(@matched_cols, $col);
              }
              $col++;
            }


            my @rows;
            foreach my $row (@{$table->{'grid'}}) {
              next if $row == $hrow || !defined ${$row->[1]};
              my @cells = @{$row}[@matched_cols];
              foreach my $cell (@cells) {
                ${$cell} =~ s/^\s+//;
                ${$cell} =~ s/\s+$//;
                chomp(${$cell});
                ${$cell} = '' unless (${$cell} =~ /\w/);
              }

              my $i = 0;
              my $new_row = {};
              foreach(@col_names) {
                $new_row->{$_} = ${$cells[$i]};
                $i++;
              }
              push(@rows, $new_row);
            }

            # Possible debug output
            if (DEBUG) {
              diag("\nSite setting: $site_setting, Show all: $show_all, E/Point: $epoint");
              diag("TRX entries:");
              foreach my $trx(@trx_inserts) {
                diag("Name: $trx->{'name'}, Service: $trx->{'service'}, Points: $trx->{'lvlpts'}, Setting: $trx->{'riskgreen'}, Level: $trx->{'riskred'}");
              }
              foreach my $new_row (@rows) {
                diag("\t" . join(',', map { "$_: $new_row->{$_}" } @col_names));
              }
            }

            # Check display of points column
            if($show_all eq 'Y' && grep { $_->{'lvlpts'} } @trx_inserts) {
              ok(exists $rows[0]->{'Pts'}, "Points column displayed when showing all");
            } elsif ($site_setting eq 'P' && grep { $_->{'riskgreen'} !~ $valid_levels && $_->{'lvlpts'} } @trx_inserts) {
              ok(exists $rows[0]->{'Pts'}, "Points column displayed when using points and points are present");
              if ($site_setting eq 'P' && grep { $_->{'lvlpts'} && $_->{'type'} eq 'I' } @trx_inserts) {
                ok(exists $rows[0]->{'Pts'}, "Points column displayed when using points and charting entry has points");
              }
            } elsif ($site_setting ne 'P' && grep { $_->{'lvlpts'} && $_->{'type'} eq 'I' } @trx_inserts) {
              if (grep { $_->{'riskgreen'} !~ $valid_levels && $_->{'type'} ne 'I' } @trx_inserts) {
                ok(exists $rows[0]->{'Pts'}, "Points column displayed when using levels and points are present");
              } else {
                ok(!exists $rows[0]->{'Pts'}, "Points column not displayed when using levels and patient only has charting entries with points");
              }
            } elsif ($site_setting ne 'P' && grep { $_->{'riskgreen'} !~ $valid_levels && $_->{'type'} ne 'I' } @trx_inserts) {
              ok(exists $rows[0]->{'Pts'}, "Points column displayed when not using points and points are present");
            } elsif ($show_all ne 'Y' && !grep { $_->{'riskgreen'}  !~ $valid_levels } @trx_inserts) {
              ok(!exists $rows[0]->{'Pts'}, "Points column not displayed when points are not present");
            }

            # Test each displayed row
            my $found_cosign;
            foreach my $row (@rows) {
              if ($row->{'Type'} eq 'Chart' && $row->{'Description'} =~ /^co[\- ]sign$/i) {
                $found_cosign = 1;
              }
              my $trx = match_row_to_trx($row, $ibex);
              if ($trx->{'lvlpts'} =~ /\S/) {
                if (($trx->{'riskgreen'} !~ $valid_levels && $trx->{'type'} ne 'I') || $show_all eq 'Y') {
                  is($row->{'Pts'}, $trx->{'lvlpts'}, "Points are displayed in '$row->{'Description'}'");

                  # Make sure "Show All" looks up a level when a level was not provided at the time of entry
                  if ($show_all eq 'Y' && $trx->{'riskgreen'} !~ $valid_levels) {
                    isnt($row->{'Intervention Level'}, $trx->{'riskred'}, "Level looked up for '$row->{'Description'}' when showing all");
                  }
                }
                # Charting entry - only show points if site is using points or if show all is turned on
                elsif ($trx->{'type'} eq 'I' && $trx->{'riskgreen'} !~ $valid_levels) {
                  if($site_setting eq 'P' || $show_all eq 'Y') {
                    is($row->{'Pts'}, $trx->{'lvlpts'}, "Points are displayed in chart entry '$row->{'Description'}'");
                  } else {
                    unlike("$row->{'Pts'}", qr/\S/, "Points are not displayed in chart entry '$row->{'Description'}'");
                  }
                } 
                else {
                  isnt($row->{'Pts'}, $trx->{'lvlpts'}, "Points are not displayed in '$row->{'Description'}'");
                  my $received_level = $row->{'Intervention Level'} || '';
                  my $expected_level = $levels{$trx->{'riskgreen'}}->{$trx->{'riskred'}} || '';
                  is($received_level, $expected_level, "Level displayed in '$row->{'Description'}'");
                }
              }
            }
            ok(!$found_cosign, 'Did not find row for medication co-sign entry');

            # Test the footer row
            if ($show_all eq 'Y' || ($epoint ne 'Y' && $site_setting eq 'P' && grep { $_->{'riskgreen'} !~ $valid_levels } @trx_inserts)) {
              #unlike($rows[-1]->{'Type'}, qr/\S/, 'Point total row displayed');
              #is($rows[-1]->{'Pts'}, $total_points, 'Level Points (' . $total_points . ') summed correctly');
            } else {
              like($rows[-1]->{'Type'}, qr/\S/, 'Point total row not displayed');
            }
          }
        }
      }
    }

    # Remove test trx entries
    $DB->execute("DELETE FROM trx WHERE ibex=? AND site=?", $ibex, $SITE);
  }
}

# Find a trx entry for a particular displayed row
sub match_row_to_trx {
  my ($row, $ibex) = @_;

  my $res = $DB->select_row("SELECT * FROM trx WHERE ibex=? AND site=? AND name=?", $ibex, $SITE, $row->{'Description'});

  return ($res->{'name'} =~ /\S/) ? $res : {};
}

# Remove test data/files
sub cleanup {
  return unless $DB && ref $DB eq 'IBEX::DB';

  # Remove trx entries
  $DB->execute("DELETE FROM trx WHERE ibex IN(?,?) AND site=?", $IBEX, $HST_IBEX, $SITE);

  my $emr_directory = _get_emr_directory();
  # Remove test patients
  foreach my $pat (@patients) {
    $DB->execute("DELETE FROM $pat->{'table'} WHERE ibex=? AND site=?", @{$pat->{'values'}}{'ibex','site'});
    my $res = $DB->select_row("SELECT * FROM $pat->{'table'} WHERE ibex=?", $pat->{'values'}->{'ibex'});    
    ok(!$res->{'ibex'}, "Test patient $pat->{'values'}->{'ibex'} removed from $pat->{'table'}");
    
    my $emr_file = $emr_directory . '\\' . _get_emr_file($pat->{'values'}->{'ibex'});
    
    ok((unlink $emr_file), "Removed EMR file ($emr_file)");
  }

  # Remove svc/svc_level entries
  foreach my $trx (@trx) {
    next unless $trx->{'type'} eq 'Q';
    $DB->execute("DELETE FROM svc_level WHERE code=? AND site=?", $trx->{'alienkey'}, $SITE);
    my $res= $DB->select_row("SELECT * FROM svc_level WHERE code=? AND site=?", $trx->{'alienkey'}, $SITE);
    ok(!$res->{'code'}, "Test entry $trx->{'alienkey'} removed from svc_level");
    $DB->execute("DELETE FROM svc WHERE code=? AND site=?", $trx->{'alienkey'}, $SITE);
    my $res= $DB->select_row("SELECT * FROM svc WHERE code=? AND site=?", $trx->{'alienkey'}, $SITE);
    ok(!$res->{'code'}, "Test entry $trx->{'alienkey'} removed from svc");
  }
}

# Insert test data and check to make sure the insert worked
sub insert_check {
  my ($table, $data) = @_;

  my $sql = "INSERT INTO $table (" . join(',', keys(%{$data})) . ") VALUES (" . join(',', ('?') x values(%{$data})) . ")";
  $DB->execute($sql, values(%{$data}));
  my $where = join(' AND ', map { "$_=?" } keys(%{$data}));
  my $res = $DB->select_row("SELECT * FROM $table WHERE $where", values(%{$data}));
  my $err = $DB->error();
  unless(ok(keys(%{$res}), "Inserted test data into $table")) {
    diag("Error: $err");
    diag("SQL: $sql");
    diag("Parameters: " . join(',', map { "'$_'" } values(%{$data})));
  }
}

sub create_emr_file {
  my $ibex = shift;
  
  my $emr_directory = _get_emr_directory();  
  my $emr_file = $emr_directory . '\\' . _get_emr_file($ibex);
  my $full_emr_dir = $emr_file;
  $full_emr_dir =~ s/\d{14}\.txt$//;
  ok(IBEX::Utils::create_directory($full_emr_dir), "EMR directory ($full_emr_dir) exists");

  ok((open my $f, '>', $emr_file), "Created $emr_file");
  return;
}

sub _get_emr_directory {
  return IBEX::Utils::get_root()
    . '\\' . 'inc'
    . '\\'
    . $SITE
    . '\\' . 'nct';
}

sub _get_emr_file {
  my $ibex = shift;
  
  return substr( $ibex, 0, 4 )
    . '\\'
    . substr( $ibex, 4, 2 )
    . '\\'
    . $ibex
    . '.txt';
}