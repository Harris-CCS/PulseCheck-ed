# Test the returns from the DDS Web Service through ibex7d
#
# Specific test cases to run can be provided as command line arguments.  If
# not provided, all test cases are run.  Test case format: "number.drug name"
#
# R. Rarey 08/25/2010

use Time::HiRes qw(tv_interval gettimeofday);
use strict;
use TestMethods;
use Test::More 'no_plan';
use SpreadSheet::ParseExcel;

use_ok('Cwd');
use_ok('IBEX::DB');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Time');
use_ok('JSON');
use_ok('Test::WWW::Mechanize');

END{ cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use constant {
  # Directories that contain TCG spreadsheets
  TEST_CASE_DIRS => [
    'ibex\root\t\MultumTestCases',
    'ibex\root\t\FDBTestCases',
  ],

  # DDS Endpoint
  DDS_MULTUM_ENDPOINT => 'http://ross-intdev:81/DDSService/WebService.svc',
  DDS_FDB_ENDPOINT    => 'http://ross-54fdb:81/DDSService/WebService.svc',

  # Header row id/input/output parameter mapping
  HEADER => [
    {'id' => 'Case ID'                   ,'in' => '',           'out' => ''},
    {'id' => 'NDC'                       ,'in' => '',           'out' => ''},
    {'id' => 'Multum'                    ,'in' => 'TermID',     'out' => ''},
    {'id' => 'Drug List'                 ,'in' => '',           'out' => ''},
    {'id' => 'Ordered Dose Amount'       ,'in' => 'DoseAmount', 'out' => ''},
    {'id' => 'Ordered Dose Unit'         ,'in' => 'DoseUnit',   'out' => ''},
    {'id' => 'Ordered Route Description' ,'in' => 'RouteID',    'out' => ''},
    {'id' => 'Age (day)'                 ,'in' => 'AgeInDays',  'out' => ''},
    {'id' => 'Weight (kg)'               ,'in' => 'WeightInKG', 'out' => ''},
    {'id' => 'BSA (sq. m)'               ,'in' => 'BSA',        'out' => ''},
    {'id' => 'Status'                    ,'in' => '',           'out' => 'DoseCheckStatus'},
    {'id' => 'UTC Description'           ,'in' => '',           'out' => 'UnableToCheckMessage'},
    {'id' => '% Variance'                ,'in' => '',           'out' => 'MSDPercentageVariance'},
    {'id' => 'Dose Max'                  ,'in' => '',           'out' => 'SourceMaxDoseStrength'},
    {'id' => 'Dose Unit'                 ,'in' => '',           'out' => 'SourceMaxDoseStrengthUnit'},
    {'id' => 'Renal'                     ,'in' => '',           'out' => 'IsRenalImpairment'},
    {'id' => 'Liver'                     ,'in' => '',           'out' => 'IsHepaticImpairment'},
  ],

  # Multum route name->id mappings
  MULTUM_ROUTE_IDS => {
    '0' => '',
    'blank route'      => '',
    'both ends'        => 16892,
    'ear left'         =>  2433,
    'ear right'        =>  2429,
    'ears - bilateral' =>  2433,
    'epidural'         => 12015,
    'eye lids'         =>  2415,
    'g-tube'           =>  2416,
    'gulp it down'     => 14810,
    'id'               =>  2412,
    'im'               =>  2414,
    'injection'        =>  2420,
    'intra-articular'  =>  2410,
    'intralesional'    =>  8029,
    'intrathecal'      =>  2417,
    'intravenous'      =>  2420,
    'iv fluid'         =>  2420,
    'iv fluid bolus'   =>  2420,
    'iv fluids'        =>  2420,
    'ivp'              =>  2420,
    'ivpb'             =>  2420,
    'mdi'              =>  2049,
    'nare left'        =>  2419,
    'nare right'       =>  2419,
    'nares'            =>  2423,
    'nebulize'         =>  2049,
    'none'             => '',
    'oral'             =>  2426,
    'od'               =>  2415,
    'os'               =>  2415,
    'ou'               =>  2415,
    'po'               =>  2426,
    'rectal'           =>  2430,
    'sq'               =>  2431,
    'subcutaneous'     =>  2431,
    'sublingual'       =>  2432,
    'transdermal'      =>  2434,
    'vaginal'          =>  2436,
    'vg29'             =>  2434,
  },

  # FDB route name->id mappings
  FDB_ROUTE_IDS => {
    "brian'"                => '',
    'buccal'                => '004',
    'caudal block'          => '099',
    'cervical'              => '030',
    'cont intraarter inf'   => '014',
    'cont intraosseous if'  => '101',
    'cont intrathecal in'   => '096',
    'cont nebulization'     => '072',
    'cont subcutan infusi'  => '071',
    'continuous epidural'   => '013',
    'continuous infusion'   => '006',
    'dental'                => '026',
    'ear left'              => '',
    'ear right'             => '',
    'ears - bilateral'      => '',
    'endotracheal'          => '010',
    'epidural'              => '012',
    'extracorporeal'        => '100',
    'feeding tube'          => '015',
    'g-tube'                => '016',
    'id'                    => '',
    'im'                    => '040',
    'infiltration'          => '098',
    'inhalation'            => '021',
    'intervenous'           => '',
    'intra-arterial'        => '024',
    'intra-catheter'        => '109',
    'intra-cavernosal'      => '028',
    'intra-urethral'        => '086',
    'intra_articular'       => '025',
    'intrabursal'           => '001',
    'intracavity'           => '008',
    'intradermal'           => '033',
    'intralesional'         => '036',
    'intralimphatic'        => '009',
    'intramuscular'         => '040',
    'intranasal'            => '060',
    'intraocular'           => '005',
    'intraosseous'          => '007',
    'intraperitoneal'       => '044',
    'intrapleural'          => '045',
    'intraspinal'           => '046',
    'intrasynovial'         => '003',
    'intrathecal'           => '048',
    'intratracheal'         => '050',
    'intrauterine'          => '031',
    'intravenous'           => '052',
    'intraventricular'      => '054',
    'intravesical'          => '090',
    'intravitreal'          => '011',
    'ippb'                  => '023',
    'irrigation'            => '027',
    'iv fluid'              => '',
    'iv fluid bolus'        => '',
    'iv med infusion'       => '',
    'ivp'                   => '052',
    'ivpb'                  => '052',
    'mdi'                   => '',
    'mucous membrane'       => '058',
    'nare left'             => '060',
    'nare right'            => '060',
    'nares'                 => '',
    'nebulization'          => '062',
    'nebulize'              => '021',
    'ngt'                   => '',
    'od'                    => '',
    'ophthalmic'            => '063',
    'oral'                  => '064',
    'os'                    => '005',
    'otic'                  => '066',
    'ou'                    => '005',
    'peribulbar'            => '055',
    'rectal'                => '074',
    'retrobulbar'           => '093',
    'see notes'             => '',
    'sq'                    => '079',
    'sub-tenon'             => '110',
    'subcutaneous'          => '',
    'subdermal'             => '105',
    'sublingual'            => '081',
    'submucosal inj'        => '102',
    'tendon sheath'         => '002',
    'test'                  => '',
    'topical'               => '083',
    'transdermal'           => '084',
    'transfuse'             => '',
    'translingual'          => '085',
    'transtracheal'         => '092',
    'vaginal'               => '087',
  },
};

# Site and login information
my $site = 255;
my $username = 'RR';
my $password = '1';
my $url_prefix = "http://localhost";
my $mech =  Test::WWW::Mechanize->new(autocheck => 1, stack_depth => 1);
my $timestamp = IBEX::Time::timestamp();
my $logdate = substr($timestamp,0,8);

my $vendor = drug_db_info();

my $db = IBEX::DB->allocate();

# Store current org information, turn on DDS on the site, turn off DDS debug mode
my %org = %{$db->select_row("SELECT * FROM org WHERE site=?", $site)};
my $opts = $org{'opts'} || TestMethods::DEFAULT_ORG_OPTS();
substr($opts, IBEX::OrgOptions::DOSING_DECISION_SUPPORT(), 1, 'Y');
substr($opts, IBEX::OrgOptions::DDS_DEBUG(), 1, 'N');

my $root = $org{'root'};
my $temp_dir = $root . '\\temp';
my $drive = substr(getcwd(), 0, 1);

# Store locations of all TCG spreadsheets
my @TCs;
foreach my $d (@{TEST_CASE_DIRS()}) {
  my $dir = $drive . ':\\' . $d;
  next unless -d $dir;
  opendir(my $TC, $dir);
  push(@TCs, map { {'dir' => $dir, 'file' => $_} } (grep { /.+\.xlsx?$/i } readdir($TC)));
  close $TC;
}

# Files with 'All' in the name have tens of thousands of test cases.
# Let's not run those right now.
@TCs = grep { $_->{'file'} !~ /All/ } @TCs;

unless(@TCs) {
  diag("Did not find any TCG spreadsheets to execute!  Cannot continue.");
  exit;
}

my $JSON = new JSON();

# Cannot test if we can't log in to the site...
exit unless(site_login($mech, $site, $username, $password));

set_field('drs', "loginid='$username' AND site=$site", 'ibex', $timestamp);

my ($call_time, $calls, $query_string, $service_down);
TC: foreach my $tc (sort { lc $a->{'file'} cmp lc $b->{'file'} } @TCs) {
  my $TermTypeID = ($tc->{'dir'} =~ /Multum/i) ? 8 : 9;
  my $endpoint = $TermTypeID == 8 ? DDS_MULTUM_ENDPOINT : DDS_FDB_ENDPOINT;
  set_field('org', "site=$site", 'ddsaddr', $endpoint);
  set_field('org', "site=$site", 'opts', $opts);
  
  my $tc_mod = $tc->{'file'};
  $tc_mod =~ s/\.xlsx?$//;

  my $parser = Spreadsheet::ParseExcel->new();
  my $spreadsheet = $tc->{'dir'}.'\\'.$tc->{'file'};
  my $workbook = $parser->parse($spreadsheet);
  unless(defined $workbook) {
    diag("Error creating workbook for $spreadsheet: " . $parser->error());
  }
  my $sheet = ($workbook->worksheets())[0];
  my ($row_min, $row_max) = $sheet->row_range();

  my ($tested_debug_output, $tested_lack_of_debug_output);

  foreach my $row ($row_min .. $row_max) {
    next unless $sheet->get_cell($row, 0)->value() =~ /^[\d\.]+$/;

    my %inputs = ('TermTypeID' => $TermTypeID, 'method' => 'DoSingleDoseMaxCheck');
    my ($col, @tests, @test_case);
    foreach(@{HEADER()}) {
      if ($_->{'in'} =~ /\S/) {
        $inputs{$_->{'in'}} = $sheet->get_cell($row, $col)->value();
      } elsif ($_->{'out'} =~ /\S/) {
        my $match = $sheet->get_cell($row, $col)->value();

        # Formatting stuff for JSON->object returns
        if ($_->{'out'} =~ /^Is/) {
          $match = ($match eq 'Y' ? 'true' : 'false');
        }

        push(@tests, {'match' => $match, 'out' => $_->{'out'}});
      } else {
        my $cell = $sheet->get_cell($row, $col);
        if (defined $cell) {
          push(@test_case, $cell->value()) unless ($_->{'id'} eq 'NDC');
        }
      }
      $col++;
    }

    my $case = join('.', @test_case);
    if (@ARGV) {
      next unless grep { $case =~ /\Q$_/i } @ARGV;
    }

    $inputs{'RouteID'} = ($TermTypeID == 8) ? MULTUM_ROUTE_IDS->{lc $inputs{'RouteID'}} : FDB_ROUTE_IDS->{lc $inputs{'RouteID'}};

    $query_string = '?' . join('&', map { "$_=$inputs{$_}" } keys(%inputs));
    unless($tested_debug_output) {
      substr($opts, IBEX::OrgOptions::DDS_DEBUG(), 1, 'Y');
      set_field('org', "site=$site", 'opts', $opts);
      opendir(my $temp, $temp_dir);
      foreach my $debug (grep { /^${timestamp}_\d{14}_DRC_Request_Response/ } readdir($temp)) {
        unlink($temp_dir . '\\' . $debug);
      }
      close $temp;
    }

    my $t0 = [gettimeofday];
    eval {
      $mech->get("$url_prefix/ibex7d.ibx$query_string");
    };
    if ($@) {
      diag("Failed on get of $url_prefix/ibex7d.ibx$query_string");
      diag("Error: $@");
      next;
    }

    my $delta = tv_interval($t0, [gettimeofday]);
    $call_time += $delta;
    $calls++;

    if ($tested_debug_output && !$tested_lack_of_debug_output) {
      $tested_lack_of_debug_output = 1;
      opendir(my $temp, $temp_dir);
      my $found = 0;
      foreach my $debug (grep { /^${timestamp}_\d{14}_DRC_Request_Response/ } readdir($temp)) {
        $found++;
      }
      close $temp;
      ok(!$found, "No DRC_Request_Response debug files found");
    }

    unless($tested_debug_output) {
      $tested_debug_output = 1;
      opendir(my $temp, $temp_dir);
      my $found = 0;
      foreach my $debug (grep { /^${timestamp}_\d{14}_DRC_Request_Response/ } readdir($temp)) {
        $found++;
        my $file = $temp_dir . '\\' . $debug;
        ok(-s $file, "Content written to debug file");
        open my $f, $file;
        my $content = join('', <$f>);
        close $f;
        like($content, qr/\%request\s*=\s*/, "Found request dump in debug file");
        like($content, qr/\%response\s*=\s*/, "Found response dump in debug file");
        unlink($file);
      }
      close $temp;
      ok($found, "Found DRC_Request_Response debug files");
      substr($opts, IBEX::OrgOptions::DDS_DEBUG(), 1, 'N');
      set_field('org', "site=$site", 'opts', $opts);
    }
    my $response = $JSON->decode($mech->content());
    my $failed;
    if ($response->{'ErrorMessage'} =~ /\S/) {
      $response->{'UnableToCheckMessage'} = $response->{'ErrorMessage'};
      $response->{'DoseCheckStatus'} = 'Failed';
      $failed = 1;
    } elsif ($response->{'DoseCheckStatus'} eq 'UnableToCheck') {
      $failed = 1;
    }

    my $failures = 0;
    foreach(@tests) {
      my $match = $_->{'match'};

      # If failed, we only check UnableToCheckMessage
      next if ($failed && ($_->{'out'} ne 'UnableToCheckMessage'));

      # Message to display for particular test
      my $test_msg = "$tc_mod.$case." . $_->{'out'};

      # Here we are looking in SourceMaxDoseQuantity & SourceMaxDoseStrength
      # The TCG doesn't seem to indicate which field the expected result
      # should appear in
      if ($_->{'out'} =~ /SourceMax/) {
        my $other = $_->{'out'};
        $other =~ s/Strength/Quantity/;
        my $good;
        foreach($_->{'out'}, $other) {
          if(lc("" . $response->{$_}) eq lc($match) || $response->{$_} == $match) {
            $good = 1;
            last;
          }
        }
        unless(ok($good, $test_msg . ' matched')) {
          diag("     got: $response->{$_->{'out'}} and $response->{$other}");
          diag("expected: $match");
          $failures++;
        }
      } else {
        if ($_->{'out'} eq 'MSDPercentageVariance') {
          if ($match =~ /^(\d+)e-(\d+)$/) {## handle scientific notation
            $match = '0.' . ('0' x ($2 - 1)) . $1;
          }
          
          if ($response->{$_->{'out'}} =~ /\./) {
            $match =~ s/\.?0*$//;
            $response->{$_->{'out'}} = substr($response->{$_->{'out'}}, 0, length($match));
          }

          $match = '0' unless $match =~ /\S/;
          $response->{$_->{'out'}} = '0' unless $response->{$_->{'out'}} =~ /\S/;
          
          my $display_match = sprintf('%.3f', $match);
          my $response_display = sprintf('%.3f', $response->{$_->{'out'}});
          unless(is($response_display, $display_match, $test_msg.'Display matched')) {
            $failures++;
          }
        }

        my $response_test = lc $response->{$_->{'out'}};
        my $match_test    = lc $match;

        unless(is($response_test, $match_test, $test_msg . ' matched')) {
          if ($response->{$_->{'out'}} =~ /Problem parsing XML/i && $delta > 20) {
            diag("The DDS web service seems to be down.  Aborting tests.");
            $service_down = 1;
            last TC;
          }
          $failures++;
        }
      }

    }
    diag("Failure URI: " . $mech->uri()) if $failures;
  }
}

# Do some more testing unless the service is down...
if ($query_string && !$service_down) {

  # Test animal errors
  $mech->get("$url_prefix/ibex37.mpex?logout=o");
  $mech->get("$url_prefix/ibex7d.ibx$query_string");
  my $err_type;
  if ($mech->content() =~ /<error type="?(\w)"?/) {
    $err_type = $1;
  }
  is($err_type, 'H', "Found expected XML response with error type");

  site_login($mech, $site, $username, $password);
  $db->execute("DELETE FROM ath WHERE usr=?", $mech->{'user_num'});
  $mech->get("$url_prefix/ibex7d.ibx$query_string");
  my $err_type;
  if ($mech->content() =~ /<error type="?(\w)"?/) {
    $err_type = $1;
  }
  is($err_type, 'P', "Found expected XML response with error type");

  my $termID = 3824;

  # Test monographs
  site_login($mech, $site, $username, $password);
  $query_string =~ s/DoSingleDoseMaxCheck/GetDoseMonograph/;
  $query_string =~ s/TermID=\d+/TermID=$termID/;
  my ($multum_query, $fdb_query);
  if ($query_string =~ /TermTypeID=8/) {
    $multum_query = $query_string;
    $fdb_query = $query_string;
    $fdb_query =~ s/TermTypeID=8/TermTypeID=9/;
  } else {
    $fdb_query = $query_string;
    $multum_query = $query_string;
    $multum_query =~ s/TermTypeID=9/TermTypeID=8/;
  }

  # Monographs for Multum
  my $url = "$url_prefix/ibex7d.ibx$multum_query";
  $mech->get($url);
  like($mech->content(), qr/\QDoseSummary_Multum.xslt/, "Multum dosing summary XSLT used for $url from '$query_string'");
  like($mech->content(), qr/\Qmonograph id="$termID"/, "Expected TermID is present for Multum at $url from '$query_string'");

  $multum_query =~ s/TermID=\d+/TermID=a/;
  $url = "$url_prefix/ibex7d.ibx$multum_query";
  $mech->get($url);
  like($mech->content(), qr/Dosing information unavailable for this medication/, "Got expected response from invalid TermID at $url");

  # Test an injectable route returning something from IM, IV, or SQ routes under Multum, where
  # 'injectable' isn't valid and needs to map to something else.
  if ($vendor eq TestMethods::MULTUM_DRUG_DB_TYPE()) {
    my $injectable = 'injectable';
    my @route_order = (
      {'id' => 2420, 'name' => 'Intravenous'},
      {'id' => 2414, 'name' => 'Intrmuscular'},
      {'id' => 2431, 'name' => 'Subcutaneous'},
    );
    my $query_string = "?BSA=90.6246&AgeInDays=40150&WeightInKG=100&TermTypeID=8&method=DoSingleDoseMaxCheck&DoseAmount=1&DoseUnit=mL&RouteID=$injectable&TermID=125";
  
    $mech->get("$url_prefix/ibex7d.ibx$query_string");
    my $injectable_response = $JSON->decode($mech->content());
    my @responses;
    foreach(@route_order) {
      my $id = $_->{'id'};
      $query_string =~ s/RouteID=\w+/RouteID=$id/;
      $mech->get("$url_prefix/ibex7d.ibx$query_string");
      push(@responses, $JSON->decode($mech->content()));
    }
  
    foreach(@responses) {
      if ($_->{'DoseCheckStatus'} ne 'UnableToCheck') {
        my $returned_route = $_->{'usedRoute'};
        $_->{'RouteID'} = $injectable;
        my $route = (grep {$_->{'id'} == $returned_route} @route_order)[0];
        my $route_name = $route->{'name'};
        is_deeply($_, $injectable_response, "Response for $injectable matches response for $route_name");
        last;
      }
    }
  }

  set_field('org', "site=$site", 'ddsaddr', DDS_FDB_ENDPOINT);
  # Monographs for FDB
  $mech->get("$url_prefix/ibex7d.ibx$fdb_query");
  like($mech->content(), qr/\QDoseSummary_FDB.xslt/, "FDB dosing summary XSLT used");
  like($mech->content(), qr/\Qmonograph id="$termID"/, "Expected TermID is present for FDB");

  $fdb_query =~ s/TermID=\d+/TermID=a/;
  $mech->get("$url_prefix/ibex7d.ibx$fdb_query");
  like($mech->content(), qr/Dosing information unavailable for this medication/, "Got expected response from invalid TermID");
} else {
  diag("It looks like web service tests were not run.");
}

sub cleanup {
  if ($calls) {
    diag("$calls DDS WS calls in " . sprintf('%.2f', ($call_time / 60)) . " minutes (" . sprintf('%.2f', ($call_time/$calls)) . " seconds/call)");
  }
}
