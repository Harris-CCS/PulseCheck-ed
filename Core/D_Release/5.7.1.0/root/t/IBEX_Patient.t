use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;
use IBEX::OrgOptions;
use IBEX::Patient::Constants qw(:all);

my $db = IBEX::DB->create();
my $site = get_test_site();

use_ok('IBEX::Patient');

my $patient = test_object('IBEX::Patient');

$IBEX::AUTH::USER_SITE = $site;
diag( '*** Testing on site: '.$site.' ***' );

my @pats;
foreach my $table ('pat','hst') {
  if (my $pat_hash = $db->select_row('SELECT * FROM '.$table.' WHERE site=? AND medrec=\'\'',$site)) {
    if ($pat_hash->{'ibex'}) {
      push @pats, $pat_hash;
    }
  }
  my $sql = 'SELECT TOP 10 * FROM '.$table.' WHERE site=? AND medrec > \'\'';
  while (my $pat_hash = $db->select_rows($sql,$site)) {
    push @pats, $pat_hash;
  }
}

# test with different user roles
foreach my $type ('A','D','N','S') {
  my $user = get_test_user($site, $type);
  next if !$user;
  $IBEX::AUTH::USER = $user;
  diag( '*** Testing on user type: '.TestMethods::USER_NAME->{$type}.' ***' );

  foreach my $pat_hash (@pats) {
    my $ibex = $pat_hash->{'ibex'};

    # create patient with ibex number
    ok( $patient = IBEX::Patient->new($ibex) , 'Create Patient object with ibex number' );
    check_unset_fields($patient,$pat_hash);

    # clear loaded data
    ok( !$patient->load(), 'load() returned no data.' );
    ok( !$patient->ibex(), 'ibex number has been cleared.' );
    ok( !keys %{$patient->get_all_fields()}, 'all fields have been cleared.' );

    is( $patient->load($ibex), $ibex, 'load(ibex) returned the correct ibex.');
    check_unset_fields($patient,$pat_hash);

    # create patient with pat hash
    ok( $patient = IBEX::Patient->new({'idb'=>$db,'user'=>$user,'ibex'=>$pat_hash}) , 'Create Patient object with pat hash' );
    is( $patient->get_all_fields(), $pat_hash, 'get_all_fields() returns correctly.' );

    # clear loaded data
    ok( !$patient->load(), 'load() returned no data.' );
    ok( !$patient->ibex(), 'ibex number has been cleared.' );
    ok( !keys %{$patient->get_all_fields()}, 'all fields have been cleared.' );

    is( $patient->load($pat_hash), $ibex, 'load(pat) returned the correct ibex.');
    check_unset_fields($patient,$pat_hash);

    # check some fields
    is( $patient->ibex, $ibex, 'ibex() matched '.$ibex );
    is( $patient->_user, $user, '_user() matched '.$user );
    is( $patient->_site, $site, '_site() matched '.$site );

    # get some tables
    isa_ok( my $org = $patient->org(), 'IBEX::Org', 'org()' );
    isa_ok( my $drs = $patient->_drs(), 'IBEX::Drs', '_drs()' );

    # test functions
    is( $patient->archived(), !$db->select_row('SELECT ibex FROM pat WHERE ibex=?',$ibex)->{'ibex'}, 'archived() returned correctly.' );
    ok( $patient->get_dispo(), 'get_dispo(), returned data.' );
    ok( $patient->get_drs_init($user), 'get_drs_init() returned data.' );
    is( $patient->get_field(IBEX()), $ibex, 'get_field() returned data.');
    is( $patient->get_gender(), $pat_hash->{'gender'}, 'get_gender() returned correct data' );
    #is( IBEX::Patient::get_gender('Q',1), 'Q', 'get_gender(full) on unknown returned correctly.' );
    is( $patient->get_gender_age(), $pat_hash->{'gender'}.($pat_hash->{'age'} ? $pat_hash->{'age'} : '').($pat_hash->{'ageunits'} eq 'Y' ? '': $pat_hash->{'ageunits'}), 'get_gender_age() returned correct data.' );
    ok( $patient->get_name(), 'get_name() returned data.' );
    ok( length($patient->get_name({'truncate'=>1})) <= SHORT_LENGTH(), 'get_name(truncate) returned length less than '.SHORT_LENGTH().'.' );
    ok( length($patient->get_name({'truncate'=>1,'for_mini_label'=>1})) <= MINI_LENGTH(), 'get_name(for_mini_label) returned length less than '.MINI_LENGTH().'.' );
    ok( $patient->get_name({'reverse'=>1}), 'get_name(reverse) returned data.' );
    
    my %data = %{$pat_hash};
    $data{'mname'} = '';
    $data{'fname'} = '';
    $data{'lname'} = '';
    $data{'suffix'} = '';
    my $new_patient = IBEX::Patient->new({'idb'=>$db,'user'=>$user,'ibex'=>\%data,'site'=>$site});
    is($new_patient->get_name(), undef, 'No name returned without name fields set');
    
    $data{'lname'} = 'More than 10 characters';
    my $new_patient = IBEX::Patient->new({'idb'=>$db,'user'=>$user,'ibex'=>\%data,'site'=>$site});
    my $new_name = $new_patient->get_name({'truncate'=>1,'for_mini_label'=>1});
    is($new_name, substr($data{'lname'}, 0, 10) . '., .', 'Last name truncated as expected');

    $data{'mname'} = ('', 'Really Long')[int(rand(2))];
    $data{'fname'} = ('Aasdfasdfasdfkasdjksdaka', 'Bb')[int(rand(2))];
    $data{'lname'} = ('Aa', 'Bb')[int(rand(2))];
    set_field('org', "site=$site", 'opts', IBEX::OrgOptions::NO(), IBEX::OrgOptions::FULL_MIDDLE_NAMES());
    my $new_patient = IBEX::Patient->new({'idb'=>$db,'user'=>$user,'ibex'=>\%data,'site'=>$site});
    my $name = $new_patient->get_name({'truncate' => 1});
    
    $data{'mname'} = substr($data{'mname'}, 0, 1);
    set_field('org', "site=$site", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::FULL_MIDDLE_NAMES());
    my $new_patient = IBEX::Patient->new({'idb'=>$db,'user'=>$user,'ibex'=>\%data,'site'=>$site});
    my $new_name = $new_patient->get_name({'truncate' => 1});
    is($name, $new_name, 'Full middle name setting change had some effect on patient name');
        
    ok( REGISTERED_CLASS->[$patient->registered()], 'registered() returned data in the valid range.' );
    check_html( $patient->get_header_bar(), 'get_header_bar() returned valid html.' );

    # get_all_visits
    ok( my $visits = $patient->get_all_visits(), 'get_all_visits() should return visits' );
    if ($patient->get_field('medrec') =~ /\S/) {
      ok( @{$visits}, 'get_all_visits() should return some visits when medrec exists' );
      delete $patient->{'visits'};
      ok( my $previous_visits = $patient->get_all_visits({'only_previous_visits' => 1}), 'get_all_visits() should return visits when requesting only previous visits' );
      cmp_ok(@{$previous_visits}, '<=', @{$visits}, 'get_all_visits() returned fewer previous visits');
    }
    else {
      is( @{$visits}, 1, 'get_all_visits() should return only 1 visit when no medrec exists' );
    }

    # test age
    my $age = $pat_hash->{'age'} || '';
    if ( $pat_hash->{'ageunits'} ne 'Y' ) {
      $age .= $pat_hash->{'ageunits'};
    }
    is( $patient->get_age(), $age, 'get_age() returned correctly.' );

    # test gender full
    if (exists GENDER_MAP->{$pat_hash->{'gender'}}) {
      is( $patient->get_gender(1), GENDER_MAP->{$pat_hash->{'gender'}} , 'get_gender(full) returned correct data' );
    }

    # test length of stay
    my $los = $patient->get_length_of_stay();
    my $expected_los;
    if ($patient->archived) {
      $expected_los = $patient->get_field('losmins');
    } else {
      $expected_los = IBEX::Time::diff_minutes($patient->get_field('ibex')); 
    }
    is($los, IBEX::Time::minutes_to_los($expected_los), 'get_length_of_stay() returned correctly.');

    # try individual clinicians
    foreach my $dr (@{DRS_FIELDS()}, 'DNE') {
      if ($pat_hash->{$dr}) {
        if ($patient->org->get_field( DRS_LOOKUP()->{$dr}->{ ORG() } ) ne NO() ) {
          if ($patient->get_drs_init($patient->get_field($dr)) ne $patient->get_field($dr)) {
            ok( $patient->get_clinician($dr), 'get_clinician('.$dr.') returned data.');
          } else {
            ok( $patient->get_clinician($dr), 'get_clinician('.$dr.') returned user num (drs entry not found).');
          }
        } else {
          ok( !$patient->get_clinician($dr), 'get_clinician('.$dr.') returned no data (role is disabled).');
        }
      } elsif ($dr eq 'DNE' && $patient->get_clinician($dr)) {
        isa_ok($patient->get_clinician($dr), ref {}, 'get_clinician('.$dr.') return from no lookups');
      } else {
        ok( !$patient->get_clinician($dr), 'get_clinician('.$dr.') returned no data (no entry for pat).');
      }
    }
    # try a group
    foreach my $group (MD_FIELDS(), RN_FIELDS()) {
      my $has;
      foreach my $dr (@{$group}) {
        if ($pat_hash->{$dr}) {
          $has = 1;
          last;
        }
      }
      if ($has) {
        ok( $patient->get_clinician($group), 'get_clinician() on group returned data.');
      }
      else {
        ok( !$patient->get_clinician($group), 'get_clinician() on group returned no data.');
      }
    }

    # get a specific dispo fields
    ok( $patient->get_dispo(DISPO_FIELDS()), 'get_dispo(DISPO_FIELDS) returned data.' );
    foreach my $key (keys %{EXIT_MAP()}) {
      if ($pat_hash->{$key}) {
        is( $patient->get_dispo($key)->{VALUE()}, $pat_hash->{$key}, 'get_dispo('.$key.') returned data.' );
      }
    }

    # pmd fields
    foreach my $pmd (@{PMD_FIELDS()}, 'DNE') {
      if ($pmd eq 'DNE' && $patient->get_pmd($pmd)) {
        isa_ok($patient->get_pmd($pmd), ref {}, 'get_pmd('.$pmd.') return from no lookups');
      } else {
        is( $patient->get_pmd($pmd), $pat_hash->{$pmd}, 'get_pmd('.$pmd.') returned correct data.' );
      }
    }

    # weight
    my $orig_weight = $pat_hash->{'weight'};
    if ( $pat_hash->{'weight'} > 0 ) {
      ok( $patient->get_weight() =~ /kg$/, 'get_weight() returned data.' );
    }
    elsif ( $pat_hash->{'weight'} < 0 ) {
      ok( $patient->get_weight() =~ /kg \(est\.\)$/, 'get_weight() returned data.' );
    }
    else {
      ok( !$patient->get_weight(), 'get_weight() returned no data.' );
    }

    $pat_hash->{'weight'} = -10;
    is($patient->get_weight(1), '10', 'get_weight() returned data.');
    is($patient->get_weight(), '10 kg (est.)', 'get_weight() returned data');

    $pat_hash->{'weight'} = '1000 kg';
    is($patient->get_weight(1), '1000', 'get_weight() returned data.');

    is($patient->get_weight(), '1000 kg', 'get_weight() returned data.');
    $pat_hash->{'weight'} = $orig_weight;

    # height
    my $orig_height = $pat_hash->{'height'};
    $pat_hash->{'height'} = 10;
    is($patient->get_height(), '10 cm', 'get_height() returned data.');

    $pat_hash->{'height'} .= 'cm';
    is($patient->get_height(), '10 cm', 'get_height() returned data.');

    is($patient->get_height(1), '10', 'get_height() returned data.');

    delete $pat_hash->{'height'};
    ok(!$patient->get_height(), 'get_height() returned no data.');
    $pat_hash->{'height'} = $orig_height;

    # weight/height
    my $expected = join('/', $patient->get_weight(), $patient->get_height());
    $expected =~ s/^\///;
    $expected =~ s/\/$//;
    is($patient->get_weight_height(), $expected, 'get_weight_height() returned data');

    # see if drs initials are loaded
    my @drs;
    foreach my $drs (@{DRS_FIELDS()}) {
      if ($pat_hash->{$drs}) {
        push @drs, $pat_hash->{$drs};
      }
    }
    foreach my $drs (@drs) {
      ok( $patient->get_drs_init($drs), 'get_drs_init() loaded user: '.$drs.'.' );
    }

    # check for no medrec and acctnum registered
    if ($pat_hash->{'medrec'} !~ /\S/ || $pat_hash->{'acctnum'} !~ /\S/) {
      ok( !$patient->registered(), 'registered() returned 0.' );
    }

    # check get_problem_list - This could probably be improved a bit
    isnt($patient->get_problem_list(), undef, 'get_problem_list() worked');

    # pat only functions
    if ( !$patient->archived() ) {
      # some quick checks
      ok( $patient->get_callback(), 'get_callback() returned data.' );
      ok( $patient->get_comments(), 'get_comments() returned data.' );
      ok( $patient->get_done(), 'get_done() returned data.' );
  
      set_field('org', "site=$site", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::CAREBRIDGE());
      $data{'cms'} = 1;
      $data{'ord32'} = 'Y';    
      $data{'carebridge'} = 1;
      my $new_patient = IBEX::Patient->new({'idb'=>$db,'user'=>$user,'ibex'=>\%data,'site'=>$site});
      ok( $new_patient->get_done(), 'get_done() returned data.' );
      
      ok( $patient->get_orders(), 'get_orders() returned data.' );
      ok( $patient->get_timer('dispo'), 'get_timer(dispo) returned data.' );
      ok( $patient->get_timer('roomtime'), 'get_timer(roomtime) returned data.' );

      # bed data
      if ( ($pat_hash->{'dept'} && $org->{'maxdepts'} > 1) || $pat_hash->{'ward'} || $pat_hash->{'bed'} || $pat_hash->{'ward2'} ) {
        ok( $patient->get_bed(), 'get_bed() returned data.' );
      }

      # custom fields
      my $has;
      foreach my $c (@{CUSTOM_FIELDS()}) {
        if ($pat_hash->{$c->[KEY()]} =~ /\S\S/) {
          $has++;
        }
      }
      if ($has) {
        is( @{$patient->get_custom()}, $has, 'get_custom() returned data.' );
      }
      else {
        ok( !@{$patient->get_custom()}, 'get_custom() returned no data.' );

      }
      # check rn timer if it is turned on
      if ($org->get_org_option(IBEX::OrgOptions::ADV_ADM_RN_CHART()) eq IBEX::OrgOptions::YES() &&
        $org->get_org_option(IBEX::OrgOptions::ADV_ADM_RISK_CHART()) eq IBEX::OrgOptions::YES() &&
        $org->{RNTIMER()}) {
        ok( $patient->get_rntimer(), 'get_rntimer() returned data.' );
      }

      # check vs fields
      if ($pat_hash->{'vsdia'} =~ /\S/ || $pat_hash->{'vssys'} =~ /\S/) {
        ok( $patient->get_vs_bp(), 'get_vs_field() returned data.' );
      }
      foreach my $vs (@{VS_FIELDS()}) {
        if ($pat_hash->{$vs}) {
          ok( $patient->get_vs_field($vs), 'get_vs_field('.$vs.') returned data.' );
        }
      }
      if ($pat_hash->{'vsuser'} || $pat_hash->{'vsdate'}) {
        ok( $patient->get_vs_stamp(), 'get_vs_stamp() returned data.' );
      }
    }
  }
}

# Test add_ccd_indicators
my $patient = IBEX::Patient->new({'ibex' => {}});
is($patient->add_ccd_indicators(''), undef, 'No CCD indicators');
is($patient->add_ccd_indicators('A'), 'A', 'CCD indicator set');
is($patient->add_ccd_indicators('A'), 'A', 'CCD indicator not changed for additional indicator');

# Test remove_ccd_indicators
is($patient->remove_ccd_indicators('B'), 'A', 'CCD indicator unchanged');
is($patient->remove_ccd_indicators('A'), '', 'CCD indicator removed');

# Test get_bmi
my @bmi_tests = (
  {'height' =>    0,  'weight' =>    0,  'bmi' => undef   },
  {'height' =>    1,  'weight' =>    0,  'bmi' => '0.00'  },
  {'height' =>   10,  'weight' =>    0,  'bmi' => '0.00'  },
  {'height' =>  190,  'weight' =>  100,  'bmi' => '27.70' },
  {'height' =>  190,  'weight' => -100,  'bmi' => '27.70' },
);
foreach my $test (@bmi_tests) {
  my $patient = IBEX::Patient->new({'ibex' => $test});
  is($patient->get_bmi(), $test->{'bmi'}, 'expected BMI from $patient->get_bmi(' . join(',', @{$test}{'height','weight'}) . ')');
  is(IBEX::Patient::get_bmi($test->{'height'}, $test->{'weight'}), $test->{'bmi'}, 'expected BMI from IBEX::Patient::get_bmi(' . join(',', @{$test}{'height','weight'}) . ')');
}

sub check_unset_fields {
  my $patient = shift;
  my $hash_ref = shift;

  my @unset;
  foreach my $field (keys %{$hash_ref}) {
    if ( $patient->get_field($field) ne $hash_ref->{$field} ) {
      push @unset, "'$field': ('" . $patient->get_field($field) . "' vs '" . $hash_ref->{$field} . "')";
    }
  }
  my $l = (caller())[2];
  if (!ok(!@unset,"$l: all fields are set")) {
    diag('fields not set: '.join(', ',@unset));
  }
  return @unset;
}
