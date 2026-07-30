use strict;

# Maintenance constants for operational settinge
#
# A = Finance, B = Dept & Patient, C = Dept & Finance, P = Patient
#
my $VALID_PATIENT_RULESETTING = 'ABCP';


#IBEX::PATIENT object encapulates information about a patient for rule processing
#
# Each entry to the 'notify' method handles a single patient for the Rules evaluation
# Current implementation read the Sql database, an the entire Chart and Lab files for each patient
#
# There currently is no information that needs to be retained for iterated operations.
package IBEX::PATIENT;

  use XML::Simple;

  require 'InsightED/utils.pm';

  # performing all requires at the package level eliminates execution time bloat and major data leakage.
  my ( $ROOT, $LOCAL_ROOT, $orders_package, $timezone_package );
  BEGIN {
    require 'InsightED/utils.pm';
    $ROOT = IBEX::UTILS::get_root();
    $LOCAL_ROOT = &IBEX::UTILS::get_local_root();
    push @INC, $LOCAL_ROOT.'root\\';
  }

  require 'lib04.ibx';
  require 'lib05.ibx';
  require 'lib41.pm';

  use IBEX::DB;
  use IBEX::DrugDB;
  use IBEX::Escape;
  use IBEX::Patient::Meds::MedSvc;
  use IBEX::Timers;
  use IBEX::EMR;
  use IBEX::EMR::Line;

  use IBEX::Time;
  {
    # Order processing only occurs when the new methods in the package exists
    my $tmpobj = bless( [], 'IBEX::Time' );
    $timezone_package = $tmpobj->can( 'site_time' ) ? 1 : 0;
  }

  use IBEX::Orders;
  {
    # Order processing only occurs when the new methods in the package exists
    my $tmpobj = bless( [], 'IBEX::Orders' );
    $orders_package = $tmpobj->can( 'get_orders' ) ? 1 : 0;
  }

  my %IDX = (
    'anycode1'   => 'AD', 'anycode2'   => 'AE', 'anycode3'  => 'AF', 'anycode4' => 'AG',
    'anycode5'   => 'AR', 'anycode6'   => 'AS', 'anycode7'  => 'AT', 'anycode8' => 'AU',
    'dtranscode' => '5',  'ttranscode' => '6',  'admitcode' => 'A',  'eun'      => 'Z',
    'exitcode'   => 'E',  'exittype'   => 'ET'
  );

  my %site_drugdb;

  sub new {
    my ( $class, $args ) = @_;
    my $self = bless {}, $class;
    $self->{'args'} = $args;
    $self->{'db'}   = IBEX::DB->create('ibex');
    $args->{'log'}->print( "LOCAL_ROOT = '$LOCAL_ROOT'" );
    $self;
  }

  sub notify {
    my ( $self, $xml_info ) = @_;
    my $args = $self->{'args'};

    $IBEX::UTILS::log_fp = $args->{'log'};

    $args->{'log'}->debug( $xml_info );
    my $xml_data;
    eval { $xml_data = XMLin ( $xml_info ); };
    if ( ! $xml_data->{'ibex'} ) {
      # There is no 'ibex' input information when the operation is a Syntax Check
      # Syntax Check will work properly as long as the Site has a value.
      # if no site is specified in the XML input or no XML was passed in, default to site 1;
      $self->{'site'} = $xml_data->{'site'} || 1;
      return 1;
    }

    # Clear site information when starting a new queue cycle
    # And load any info that is not site specific
    if ( $xml_data->{'entry'} == 1 ) {
      # site specific information is created once for all patients in this queue cycle
      delete $self->{'site_info'};
      my $code_system = &IBEX::UTILS::sql_hash ( 'SELECT oid FROM ibex..code_systems WHERE name=?', 'SNOMED' );
      $self->{'snomed_oid'} = $code_system->{'oid'};
    }

    # local = patient_rule_evaluator = xml supplied ibex
    my $ibex = $self->{'ibex'} = $xml_data->{'ibex'};

    if ( $xml_data->{'delete'} ) {
      for my $delete_ibex ( split /\|/, $xml_data->{'delete'} ) {
        $args->{'log'}->debug( "Patient Data - delete data for ibex = '$delete_ibex'" );
        delete $self->{$delete_ibex};
      }
    }

    # see if the database is communicating and re-establish a connection if there is a failure
    if ( $self->{'db'} ) {
      unless ( my $sth = $self->{'db'}->execute( 'SELECT ibex FROM pat WHERE ibex=?', $ibex ) ) {
        # report every loss of DB communication once until communication is restored.
        $args->{'log'}->print( 'PulseCheck Database communication failed' );
        $args->{'log'}->print( 'Waiting for restore of database connection' );
        $self->{'db'}->close();
        $self->{'db'} = 0;

        # force new IBEX::DrugDB creations
        %site_drugdb = ();
        IBEX::PATIENT_GRAMMAR::HANDLER->reset_drugdb();
      }
    }
    # do not place in an 'else' to allow for immediate restore if possible
    unless ( $self->{'db'} ) {
      $args->{'log'}->print( 'PulseCheck Database communication lost' );
      while ( ! $self->{'db'} ) {
        $self->{'db'} = IBEX::DB->create('ibex');
        sleep 10;
      }
      $args->{'log'}->print( 'PulseCheck Database communication restored' );
    }

    IBEX::UTILS::check_timezone_change($self->{'log'});

    my @VS_MAP = qw(vssys vsdia vspulse vstemp vsresp vso21 vspain vsmap vsendtidal);

    my $pat = &IBEX::UTILS::sql_hash ( "SELECT * FROM pat WHERE ibex='$ibex' AND site > 0" );
    if ( $pat->{'site'} ) {
      $pat->{'is_tracking'} = 1;

      ## O2 is stored in pat.vso2, but vso21 is used in comparison in lib04.
      $pat->{'vso21'} = $pat->{'vso2'};
      foreach (@VS_MAP) {
        $pat->{$_} =~ tr/-//d;
      }

      ## We also need to get rid of the attribute for O2.
      if ($pat->{'vso21'} =~ /^([\d\.]+)/) {
        $pat->{'vso21'} = $1;
      }
    }
    else {
      $pat = &IBEX::UTILS::sql_hash ( "SELECT * FROM hst WHERE ibex='$ibex' AND site > 0" );
    }

    die "Patient ($ibex) not found" if ! $pat->{'site'};

    # cache the 'pat' data in the hash containing any previously loaded pat/chart/order data.
    foreach ( keys %{$pat} ) {
      $self->{$ibex}->{$_} = $pat->{$_};
    }
    # use this reference to allow the following operations to have access to all the pat/chart/order data
    $pat = $self->{$ibex};

    if ( $xml_data->{'last'} ) {
      $args->{'log'}->debug( "Cached Ibex entries:", grep { /^\d*$/ } sort keys %{$self} );
    }
    
    my $site = $self->{'site'} = $pat->{'site'};
    my $site_info = $self->{'site_info'}->{$site};

    # Create a DrugDB object appropriate for the site
    my $drugdb = $site_drugdb{$site};
    unless ( $drugdb ) {
      $drugdb = $site_drugdb{$site} = IBEX::DrugDB->new ( $site, $self->{'db'} );
    }

    # load the site specific information for the current site if not already loaded
    unless ( $site_info ) {

      # results listing for Lab results
      my $idx = &IBEX::UTILS::sql_list ( "SELECT id,misc FROM idx WHERE site=$site AND status='A' AND type='BA'" );
      foreach ( @{$idx} ) {
        $site_info->{'abnormal_res'}->{uc($_->{'id'})} = $_->{'misc'};
      }

      # some basic info for the site
      my $org = &IBEX::UTILS::sql_hash ( 'SELECT opts,vscs,nctcs,rntimer FROM org WHERE site=? AND status=?', $pat->{'site'}, 'A');
      $site_info->{'site_setting'} = substr($org->{'opts'},214,1);
      $site_info->{'vscs'}         = $org->{'vscs'};
      $site_info->{'rntimer'}      = $org->{'rntimer'};

      # Chart type nct listings
      my %types;
      $idx = &IBEX::UTILS::sql_list ( "SELECT id,name FROM idx WHERE type='Y' AND status='A' AND site=$org->{'nctcs'}" );
      foreach ( @{$idx} ) {
        $types{$_->{'id'}} = uc $_->{'name'} ;
      }
      my $types_list = join ( ',', map { "'$_'" } keys %types );
      if ( $types_list ) {
        my $nct = &IBEX::UTILS::sql_list ( "SELECT DISTINCT num,doctype FROM nct WHERE site=$org->{'nctcs'} AND status='A' AND doctype IN ($types_list)" );
        foreach ( @{$nct} ) {
          push @{ $site_info->{'chart_types'}->{$types{$_->{'doctype'}}} }, $_->{'num'};
        }
      }

      # Gather the names of System and Medsvc Group timers to be used in rule evaluation
      # This is needed for rule evaluation of these timers that have not triggered.
      foreach ( keys %{IBEX::Timers::system_timer_service()}, keys %{IBEX::Timers::medication_timers($ROOT)} ) {
        $site_info->{'system_timer'}->{uc $_} = 1;
      }

    }
    die "Site $pat->{'site'} is NOT configured ($site_info->{'site_setting'}) to use the patient Rules Engine" if $site_info->{'site_setting'} !~ /[$VALID_PATIENT_RULESETTING]/;

    # clear out the Cached information to require checking against current information
		$self->{'rule_cache'} = undef;

    # copy IDX entries from the patient hash into a single hash for evaluations
    foreach ( keys %IDX ) {
      my $v = $pat->{$_} || '';
      $pat->{'idx'}->{$IDX{$_}} = $v;
    }

    # Chart type nct listings used in evaluations when searchin in the chart based on NCT info
    $pat->{'chart_types'} = $site_info->{'chart_types'};

    # Build the patients Chart data store.
    my $timestamp_now = IBEX::Time::timestamp ( $timezone_package ? IBEX::Time::site_time ( $site ) : time() );
    $pat->{'los'} = $pat->{'is_tracking'} ? IBEX::Time::diff_minutes( $pat->{'deptdate'}, $timestamp_now ) : $pat->{'losmins'};
    $pat->{'name'} = $pat->{'lname'} . ', ' . $pat->{'fname'};
    $pat->{'medrec'} =~ s/\s*$//;
    $pat->{'complaint'} = uc($pat->{'complaint'});    #rules are shifted to upper case
    $pat->{'age'} *= ( $pat->{'ageunits'} eq 'M' ? 30 : ( $pat->{'ageunits'} eq 'W' ? 7 : ( $pat->{'ageunits'} ne 'D' ? 365 : 1 ) ) ) if $pat->{'age'};
    $pat->{'notify_attending'}    = [$pat->{'doctor'}];
    $pat->{'notify_resident'}     = [$pat->{'resident'}];
    $pat->{'notify_drextender'}   = [$pat->{'drextender'}];
    $pat->{'notify_primarynurse'} = [$pat->{'primarynurse'}];
    $pat->{'notify_extender'}     = [$pat->{'extender'}];
    $pat->{'notify_other'}        = [map { $pat->{$_} } ('resident','drextender','extender')];
    $pat->{'weight'} = $pat->{'weight'} || -1;

    # Load patient sexual orientation
    my $sexual_orientation_code = IBEX::UTILS::sql_list ( 'SELECT id, other_text FROM demographics WHERE ibex=? and type=?', $ibex, 'SX' );
    if (scalar @{$sexual_orientation_code}) {
      $pat->{'sexual_orientation_code'} = [$sexual_orientation_code->[0]->{'id'} || uc $sexual_orientation_code->[0]->{'other_text'}];
    }

    # Load patient gender identity
    my $gender_identity = IBEX::UTILS::sql_list ( 'SELECT id, other_text FROM demographics WHERE ibex=? and type=?', $ibex, 'GI' );
    if (scalar @{$gender_identity}) {
      my @gender_identity_code;
      foreach ( @{$gender_identity} ) {
        push @gender_identity_code, $_->{'id'} || uc $_->{'other_text'};
      }
      $pat->{'gender_identity_code'} = \@gender_identity_code;
    }
    
    # Gather the RN timer info from the 'pat' table for the patient
    # The RN timer is only checked for patients on the tracking board.
    my $time = $timezone_package ? IBEX::Time::site_utc_time ( $site ) : time();
    if ( $pat->{'is_tracking'} ) {
      my $PATRNTIMER = ( $pat->{'rntimerset'} > 0 ) ? $pat->{'rntimerset'} : $site_info->{'rntimer'};
      my $rntimer    = $pat->{'rntimer'} || $time;
      my $minutes = $PATRNTIMER - int ( ( $time - $rntimer ) / 60 );
      $pat->{'timer'}->{'RN TIMER'} = $pat->{'timer'}->{'RN TIME'} = $minutes;
    }

    # Gather the info for Timers that have been triggered
    my $trx = IBEX::UTILS::sql_list ( "SELECT name,trxdate,thrudate,mins,type FROM trx WHERE ibex='$ibex' AND site=$pat->{'site'} AND status='A' AND type IN ('S','T')" );
    foreach ( @{$trx} ) {
      my $mins = $_->{'mins'};
      my $thrudate = $_->{'thrudate'};
      # The adjustment of Manual Timers is done here since the 'thrudate' is available here
      # System & Medsvc Group timers are done at evaluation to allow for proper 'exist' checking.
      $mins = IBEX::Time::diff_minutes( $_->{'trxdate'}, $timestamp_now ) if $_->{'type'} eq 'T' && $thrudate !~ /\S/;
      $pat->{'timer'}->{uc $_->{'name'}} = $mins;
      $pat->{'timer_elapsed'}->{uc $_->{'name'}} = IBEX::Time::diff_minutes( $thrudate, $timestamp_now ) if $thrudate;
    }

    # Set the patients system timer reference to what was loaded for the site.
    $pat->{'system_timer'} = $site_info->{'system_timer'};


    if ( $orders_package ) {
      #
      # Load the Magic Orders section every time since the Chart or Results file may not have been updated.
      #
      if ( my $orders_object = IBEX::Orders->new( $self->{'db'}, 0 ) ) {
        $orders_object->set_pat( $ibex );
        my $orders  = $orders_object->get_orders();
        my $queries = $orders_object->get_order_queries();
        foreach my $losecs ( keys %{$orders} ) {
          my $order = $orders->{$losecs};
          $pat->{'svc_count'}->{uc $order->{'alienkey'}}++;
          my $reason;
          foreach my $query ( @{ $queries->{$order->{'losecs'}} } ) {
            $pat->{'svc_query'}->{uc $order->{'alienkey'}}->{uc $query->get_description}->{uc $query->get_display_value}++;
            $reason = ' Reason: '.$query->get_display_value if $query->get_mnemonic eq 'REASON';
          }
          $pat->{'template_nct'}->{'205'} .= uc " $order->{'name'}$reason ";
        }
        $pat->{'template_nct'}->{'230'}  = $pat->{'template_nct'}->{205};
      } else {
        $args->{'log'}->debug( "Patient Data: Failed to load Orders for '$ibex' on site $site" );
      }
    }

    #
    # Read the chart for the patient info and store it.
    #
    # Also, there are operations that are read from the database
    # that only need to be re-entered when the chart has changed.
    #
    if ( $xml_data->{'load_chart'} ) {
      my @snomed;
      my %snomed;
      my @last_vs;
      my $vsc = 0;

      $args->{'log'}->debug( "Patient Data - Load Chart info for ibex = '$ibex'" );
      # Identify the Chart file for processing
      my $emr = IBEX::EMR->new($site, $ibex);
      my $chart_info = $emr->get_active_emr_lines();
      if ( scalar @{$chart_info} == 0 ) {

        # An empty array means that the file could not be opened.
        # Log the condition and reuse the last known info
        $args->{'log'}->print( "Patient Data - failed to open chart file for ibex = '$ibex'" );

      } else {

        # Remove info that will be reloaded. This allows for inactivations that could remove a value.
        delete $pat->{'cbd_group'};
        delete $pat->{'icd_list'};
        delete $pat->{'template_nct'};
        delete $pat->{'template'};
        delete $pat->{'last_vs_flags'};
        delete $pat->{'fd_text'};
        delete $pat->{'fd_code'};
        delete $pat->{'icd_list'};
        delete $pat->{'svc_list'};
        delete $pat->{'cpt_list'};
        delete $pat->{'rr'};
        delete $pat->{'rg'};

        foreach my $line ( @{$chart_info} ) {
          ## skip inactive entries and vitals
          next if $line->{'nct'} eq IBEX::EMR::NCT_FLOWSHEET_VS() || $line->{'nct'} eq IBEX::EMR::NCT_FLOWSHEET();

          my @ntext;
          my @atext;
          foreach my $data_segment (@{IBEX::EMR::Line->new($line)->data()}) {
            $snomed{$data_segment->clinical_id()} = 1 if $data_segment->clinical_id();
            my $cbd = $data_segment->cbd();
            $pat->{'cbd_group'}->{uc(substr($cbd,2))} = 1 if $cbd && substr($cbd, 0, 2) eq 'QX';
            my $icd_or_lmrp = $data_segment->lmrp();
            $pat->{'icd_list'}->{uc($icd_or_lmrp)} = 1 if $icd_or_lmrp;  # icd / lmrp
            my $tmp = substr($data_segment->chart_writer(),1);
            foreach my $s ( $tmp, $data_segment->value() ) {
              if ( substr($data_segment->chart_writer(),0,1) eq 'U' || $data_segment->abnormal() eq 'U' ) {
                push @atext, uc $s;
              } else {
                push @ntext, uc $s;
              }
            }
          }
          for ( @atext, @ntext ) {
            $_ =~ s/\<LF\>/  /g;
          }
          $pat->{'template_nct'}->{$line->{'section'}} = $line->{'nct'};
          $pat->{'template'}->{$line->{'nct'}}->{'normal_chart_text'}   .= ' '.join ( ' ', @ntext ).' ';
          $pat->{'template'}->{$line->{'nct'}}->{'abnormal_chart_text'} .= ' '.join ( ' ', @atext ).' ';
        }
      }


      # VITAL SIGNS
      if ( $pat->{'age'} ) {
        my %vs_out;
        my %vs_range;
        eval { %{$pat->{'last_vs_flags'}} = IBEX::VITALS::vscompare($pat->{'age'},'D',\%vs_out, $pat, \%vs_range, $ROOT, $site_info->{'vscs'}); };
        if ( $@ ) {
          my $err = $@;
          $args->{'log'}->print("Vital sign comparison failed (VSCS = $site_info->{'vscs'}): " . $err);
          foreach ( @VS_MAP ) {
            $pat->{'last_vs_flags'}->{$_} = -1;
          }
        } else {
          foreach ( keys %{$pat->{'last_vs_flags'}} ) {
            $pat->{'last_vs_flags'}->{$_} = -1 unless $pat->{$_};
          }
        }
      }


      # PROBLEM_LIST
      my $problems = IBEX::UTILS::sql_list ( 'SELECT * FROM problem_episode WHERE ibex=?', $ibex );
      for my $problem ( @{$problems} ) {
        $pat->{'problem'}->{'exists'}++;
        $pat->{'problem'}->{'name_count'}->{uc $problem->{'problem_name'}}++;
        $pat->{'problem'}->{'name_status'}->{uc $problem->{'problem_name'}}->{uc $problem->{'status_code'}}++;
        $pat->{'problem'}->{'name_status'}->{uc $problem->{'problem_name'}}->{uc $problem->{'status_display'}}++;
        $pat->{'problem'}->{'system_code_exists'}->{uc $problem->{'problem_code_system'}}->{uc $problem->{'problem_code'}}++;
        $pat->{'problem'}->{'system_code_status'}->{uc $problem->{'problem_code_system'}}->{uc $problem->{'problem_code'}}->{uc $problem->{'status_code'}}++;
        $pat->{'problem'}->{'system_code_status'}->{uc $problem->{'problem_code_system'}}->{uc $problem->{'problem_code'}}->{uc $problem->{'status_display'}}++;
        if ( $self->{'snomed_oid'} && $problem->{'snomed_code'} ) {
          $pat->{'problem'}->{'system_code_exists'}->{uc $self->{'snomed_oid'}}->{uc $problem->{'snomed_code'}}++;
          $pat->{'problem'}->{'system_code_status'}->{uc $self->{'snomed_oid'}}->{uc $problem->{'snomed_code'}}->{uc $problem->{'status_code'}}++;
          $pat->{'problem'}->{'system_code_status'}->{uc $self->{'snomed_oid'}}->{uc $problem->{'snomed_code'}}->{uc $problem->{'status_display'}}++;
        }
      }


      # RISK and SNOMED
      my @rr;
      my @rg;
      $trx = IBEX::UTILS::sql_list ( "SELECT service,alienkey,type,riskred,riskgreen,name FROM trx WHERE type IN ('Q','I') AND status<>'I' AND site = $pat->{'site'} AND ibex = '$ibex'" );
      foreach ( @{$trx} ) {
        if ( $_->{'type'} eq 'Q' ) {
          $_->{'alienkey'} =~ s/^\s+//;
          $_->{'alienkey'} =~ s/\s+$//;
          my $SVC = $_->{'service'};
          if ( $SVC == 201 ) {
            $_->{'name'} =~ s/^\s+//;
            $_->{'name'} =~ s/\s+$//;
            $pat->{'fd_text'} = $_->{'name'};
            $pat->{'fd_code'} = $_->{'alienkey'} if $_->{'alienkey'} =~ /\S/;
          }
          next unless $_->{'alienkey'};
          $pat->{'icd_list'}->{uc($_->{'alienkey'})} = 1 if $SVC == 200 || $SVC == 201 || $SVC == 203;
          $pat->{'svc_list'}->{uc($_->{'alienkey'})} = 1 if $SVC == 210;
          $pat->{'cpt_list'}->{uc($_->{'alienkey'})} = 1 if $SVC == 220;
        } else {
          push @rr, _risk_list ( $_->{'riskred'} ) if $_->{'riskred'};
          push @rg, _risk_list ( $_->{'riskgreen'} ) if $_->{'riskgreen'};
        }
      }

      foreach my $rr ( @rr ) {
        $rr = undef if grep { $rr eq $_ } @rg;
      }
      @rr = grep { defined($_) } @rr;
      $pat->{'rr'} = \@rr;
      $pat->{'rg'} = \@rg;

      @snomed = map{ uc($_); } keys %snomed;
      $pat->{'snomed_list'} = \@snomed;


      # KNOWN ALLERGIES
      my @alg_drug_ids = IBEX::DRUG::patient_drug_ids( $ibex, $pat->{'medrec'}, 'A', $pat->{'site'}, $self->{'db'} );
      $pat->{'alg_drugs'} = [ keys %{ $alg_drug_ids[0] } ];
      $pat->{'alg_cats'} = [ keys %{ $alg_drug_ids[1] } ];
      $pat->{'alg_classes'} = [ keys %{ $alg_drug_ids[2] } ];


      # CURRENT/HOME MEDICATIONS
      my @med_drug_ids = IBEX::DRUG::patient_drug_ids( $ibex, $pat->{'medrec'}, 'M', $pat->{'site'}, $self->{'db'} );
      $pat->{'current_meds_drugs'} = [ keys %{ $med_drug_ids[0] } ];
      $pat->{'current_meds_cat'}   = [];
      $pat->{'current_meds_class'} = [];
      my ( %class_done, %cat_done );
      if ( @{$pat->{'current_meds_drugs'}} ) {
        for my $sel( $drugdb->get_categories_by_drug_id( @{$pat->{'current_meds_drugs'}} ) ) {
          push @{$pat->{'current_meds_class'}}, $sel->{'cat'} unless $class_done{$sel->{'cat'}};
          $class_done{$sel->{'cat'}} = 1;
          push @{$pat->{'current_meds_cat'}}, $sel->{'subcat'} unless $cat_done{$sel->{'subcat'}};
          $cat_done{$sel->{'sub_cat'}} = 1;
        }
      }

      # MEDICATION SERVICES
      my $med_svc = IBEX::Patient::Meds::MedSvc->new ( $self->{'db'}, $ibex, $pat->{'site'}, 1 );
      my ( %give_meds, %all_meds, %give_cats, %all_cats, %need_cats );
      foreach my $med ( $med_svc->get_orders() ) {
        next if $med->is_freetext();
        next unless $med->is_active();
        foreach my $comp ( $med->get_components() ) {
          my $active_id = $comp->get_active_id();
          my $drug_category_id = $comp->get_drug_category_id();
          my ( $cat, $subcat ) = split '-', $drug_category_id;
          if ( $subcat ) {
            $all_cats{$subcat}{$cat} = 1;
          }
          else {
            $cat = 0; # placeholder since no cat is actually 0
            $subcat = $drug_category_id;
            $need_cats{$subcat} = 1;
          }
          if ( $med->is_given() ) {
            $give_meds{$active_id} = 1;
            $give_cats{$subcat}{$cat} = 1;
          }
          $all_meds{$active_id} = 1;
        }
      }

      foreach ( $drugdb->get_categories_by_subcat(keys(%need_cats)) ) {
        # a subcat can belong to multiple cats(classes)
        $all_cats{$_->{'subcat'}}{$_->{'cat'}} = 1;
        if ( exists $give_cats{$_->{'subcat'}} ) {
          $give_cats{$_->{'subcat'}}{$_->{'cat'}} = 1;
          delete $give_cats{$_->{'subcat'}}{0}; # remove the '0' cat entries
        }
      }

      $pat->{'med_svc_meds_ordered'} = [keys %all_meds];
      $pat->{'med_svc_meds_given'}   = [keys %give_meds];
      $pat->{'med_svc_cats_ordered'} = [keys %all_cats];
      $pat->{'med_svc_cats_given'}   = [keys %give_cats];
      $pat->{'med_svc_class_ordered'} = [map { keys %{$all_cats{$_}} } keys %all_cats];
      $pat->{'med_svc_class_given'}   = [map { keys %{$give_cats{$_}} } keys %give_cats];
    }


    # Process the lab results if any exist.
    if ( $xml_data->{'load_lab'} ) {

      # Identify the Lab files for processing
      $pat->{'lab_result_path'} = $pat->{'acctnum'} =~ /\S/ ? $ROOT . 'link'. $IBEX::DIR . 'ord' . $IBEX::DIR . $pat->{'site'} . $pat->{'acctnum'} . '.txt' : '';
      $pat->{'lab_result_path_alt'} = $pat->{'acctnum'} =~ /\S/ ? $ROOT . 'link'. $IBEX::DIR . 'ord' . $IBEX::DIR . $pat->{'site'} . '-' . $pat->{'acctnum'} . '.txt' : '';

      delete $pat->{'lab_results'};
      if ( $pat->{'acctnum'} ) {
        $args->{'log'}->debug( "Patient Data - Load Results info for ibex = '$ibex'" );
        my $lab_path =
            -e $pat->{'lab_result_path'} ? $pat->{'lab_result_path'} :
            -e $pat->{'lab_result_path_alt'} ? $pat->{'lab_result_path_alt'} : '';
        if ( $lab_path ) {
          my $LAB;
          if ( open $LAB, $lab_path ) {
            my @lab = <$LAB>;
            close $LAB;
            my $delimit = substr($lab[0],3,1) || '|';
            my $subd = substr($lab[0],4,1) || '^';
            my %labs;
            my $numerical_result = qr/^[0-9\.\-]+(?: - [HL])?/i;
            foreach ( @lab ) {
              my ( $type, $testname, $val, $range, $flag ) = (split /\Q$delimit/, $_)[0,3,5,7,8];
              next unless $type eq 'OBX';
              $testname = uc((split /\Q$subd/, $testname)[1]);
              $testname =~ s/^\s+//;
              $testname =~ s/\s+$//;
              next if ! $testname;
              if ( $pat->{'lab_results'}->{$testname}->{'value'} && $pat->{'lab_results'}->{$testname}->{'value'} =~ $numerical_result ) {
                next if $val !~ $numerical_result;  # don't replace a numerical value with a blank or non-numerical value
              }
              my $levels = IBEX::Results::Levels->new( { 'codes' => $site_info->{'abnormal_res'} } );
              my $l = $levels->get_level( { 'flag' => $flag, 'range' => $range, 'result' => $val } );
              my $out_of_range = defined $l ? ( ( index($l,'l') > -1 ) ? 2 : ( index($l,'h') > -1 ) ? 3 : 1 ) : -1;
              $pat->{'lab_results'}->{$testname}->{'test_name'} = $testname;
              $pat->{'lab_results'}->{$testname}->{'value'} = $val;
              $pat->{'lab_results'}->{$testname}->{'range'} = $range;
              $pat->{'lab_results'}->{$testname}->{'out_of_range'} = $out_of_range;
              $pat->{'lab_results'}->{$testname}->{'flag'} = uc($flag);
            }
          } else {
          }
        }
      }
    }
    
    # Load the indicators for the patient
    while (my $row = $self->{'db'}->select_rows('select * from pat_indicators where ibex=?', $ibex)) {
      $pat->{'indicators'}->{ $row->{'type'} } = $row->{'code'};
    }

    1;
  }

  sub DESTROY {
    my $self = shift;
    $self->{'args'}->{'log'}->print('An instance of ' . ref($_[0]) . ' unloaded');
  }

  sub _risk_list {
    grep { $_ && !/\D/ } split(/\,/, $_[0]);
  }

  sub get_all_notify {
    my $self = shift;
    my %notify;
    my $pat = $self->{$self->{'ibex'}};
    foreach my $an ( @_ ) {
      next if ref($pat->{$an}) ne 'ARRAY';
      foreach my $an2 ( @{ $pat->{$an} } ) {
        $notify{$an2} = 1 if int($an2) > 0;
      }
    }
    return ( keys %notify );
  }

1;
