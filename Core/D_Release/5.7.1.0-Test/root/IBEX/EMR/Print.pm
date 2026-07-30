use strict;

## Package: IBEX::EMR::Print
##
## Purpose: Have an object-oriented class to facilitate printing a patient's chart
##
## Methods: new
##          audit_view
##          check_med_rec
##          get_org
##          get_patient
##          get_print_file
##          get_print_settings
##          load_pat
##          log_chart_print
##          read_idx
##          send_chart
##          set_org
##          set_print_file
##          set_print_settings_site
##          vital_sign_entry
##          _prepare_chart_view
##          _setup_chart_view
##
## Tests: EMR_Print.t
package IBEX::EMR::Print;
use base 'IBEX::EMR';
use IBEX::EMR qw(_add_error _is_invalid_db _is_invalid_site get_errors get_last_error);

use IBEX::AlgMed::CurrentMeds::Reconciliation;
use IBEX::EMR::Line;
use IBEX::EMR::Line::DataSegment;
use IBEX::EMR::Print::Font_constants;
use IBEX::Escape;
use IBEX::OrgOptions;
use IBEX::PDF;
use IBEX::Permission;
use IBEX::PostScript::Grid;
use IBEX::Print;
use IBEX::Print_settings;
use IBEX::Time;

use constant {
  BOLD            => 'bold',
  CHRONOLOGICAL   => 'chrono',
  EXCLUDE_HDR_FTR => 'excl_hdr_ftr',
  GROUP_BY_USER   => 'grp_user',
  MED_RECON       => 'med_recon',
  PRINT_IMAGES    => 'prt_images',
  SHOW_DELETED    => 'show_del',
  SUMMARY_OF_CARE => 'soc',
  TIME_PERSON     => 'time_person',

  MED_RECON_TXT => IBEX::AlgMed::CurrentMeds::Reconciliation::MEDICATION_RECONCILIATION(),

  IDX_CHART_TYPE       => 'Y',

  POST_TRIAGE => '2',    ##printing done after a patient was triaged
};

use constant VITAL_SIGN_ENTRIES => [
                                    {'chart_writer' => 'CBP:',     'javascript' => 'VVEBPS'},
                                    {'chart_writer' => 'CPulse:',  'javascript' => 'VVEPulse'},
                                    {'chart_writer' => 'CResp:',   'javascript' => 'VVEResp'},
                                    {'chart_writer' => 'CTemp:',   'javascript' => 'VVETemp'},
                                    {'chart_writer' => 'CPain:',   'javascript' => 'VVEPain'},
                                    {'chart_writer' => 'CO2 sat:', 'javascript' => 'VVEO21'},
                                    {'chart_writer' => 'CTime:',   'javascript' => 'VVETime'},
                                    {'chart_writer' => 'CMAP:',    'javascript' => 'VVEMAP'},
                                    {'chart_writer' => 'CEnd-Tidal CO2:', 'javascript' => 'VVEEnd-Tidal CO2'},
                                   ];

use constant PRINT_VIEW_SETTINGS => {
      IBEX::Print_settings::PRINT1() => {
        BOLD()            => IBEX::Print_settings::PRINT1_BOLDING(),
        TIME_PERSON()     => IBEX::Print_settings::PRINT1_TIME_PERSON(),
        SHOW_DELETED()    => IBEX::Print_settings::PRINT1_SHOW_DELETED(),
        PRINT_IMAGES()    => IBEX::Print_settings::PRINT1_IMAGES(),
        GROUP_BY_USER()   => IBEX::Print_settings::PRINT1_GROUP_BY_USER(),
        CHRONOLOGICAL()   => IBEX::Print_settings::PRINT1_CHRONOLOGICAL(),
        MED_RECON()       => IBEX::Print_settings::PRINT1_MED_RECON(),
        SUMMARY_OF_CARE() => IBEX::Print_settings::PRINT1_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::PRINT2() => {
        BOLD()            => IBEX::Print_settings::PRINT2_BOLDING(),
        TIME_PERSON()     => IBEX::Print_settings::PRINT2_TIME_PERSON(),
        SHOW_DELETED()    => IBEX::Print_settings::PRINT2_SHOW_DELETED(),
        GROUP_BY_USER()   => IBEX::Print_settings::PRINT2_GROUP_BY_USER(),
        CHRONOLOGICAL()   => IBEX::Print_settings::PRINT2_CHRONOLOGICAL(),
        MED_RECON()       => IBEX::Print_settings::PRINT2_MED_RECON(),
        SUMMARY_OF_CARE() => IBEX::Print_settings::PRINT2_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::PRINT3() => {
        BOLD()            => IBEX::Print_settings::PRINT3_BOLDING(),
        TIME_PERSON()     => IBEX::Print_settings::PRINT3_TIME_PERSON(),
        SHOW_DELETED()    => IBEX::Print_settings::PRINT3_SHOW_DELETED(),
        GROUP_BY_USER()   => IBEX::Print_settings::PRINT3_GROUP_BY_USER(),
        CHRONOLOGICAL()   => IBEX::Print_settings::PRINT3_CHRONOLOGICAL(),
        MED_RECON()       => IBEX::Print_settings::PRINT3_MED_RECON(),
        SUMMARY_OF_CARE() => IBEX::Print_settings::PRINT3_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::PRINT4() => {
        BOLD()            => IBEX::Print_settings::PRINT4_BOLDING(),
        TIME_PERSON()     => IBEX::Print_settings::PRINT4_TIME_PERSON(),
        SHOW_DELETED()    => IBEX::Print_settings::PRINT4_SHOW_DELETED(),
        GROUP_BY_USER()   => IBEX::Print_settings::PRINT4_GROUP_BY_USER(),
        CHRONOLOGICAL()   => IBEX::Print_settings::PRINT4_CHRONOLOGICAL(),
        MED_RECON()       => IBEX::Print_settings::PRINT4_MED_RECON(),
        SUMMARY_OF_CARE() => IBEX::Print_settings::PRINT4_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::PRINT5() => {
        BOLD()            => IBEX::Print_settings::PRINT5_BOLDING(),
        TIME_PERSON()     => IBEX::Print_settings::PRINT5_TIME_PERSON(),
        SHOW_DELETED()    => IBEX::Print_settings::PRINT5_SHOW_DELETED(),
        GROUP_BY_USER()   => IBEX::Print_settings::PRINT5_GROUP_BY_USER(),
        CHRONOLOGICAL()   => IBEX::Print_settings::PRINT5_CHRONOLOGICAL(),
        MED_RECON()       => IBEX::Print_settings::PRINT5_MED_RECON(),
        SUMMARY_OF_CARE() => IBEX::Print_settings::PRINT5_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::PRINT6() => {
        BOLD()            => IBEX::Print_settings::PRINT6_BOLDING(),
        TIME_PERSON()     => IBEX::Print_settings::PRINT6_TIME_PERSON(),
        SHOW_DELETED()    => IBEX::Print_settings::PRINT6_SHOW_DELETED(),
        GROUP_BY_USER()   => IBEX::Print_settings::PRINT6_GROUP_BY_USER(),
        CHRONOLOGICAL()   => IBEX::Print_settings::PRINT6_CHRONOLOGICAL(),
        MED_RECON()       => IBEX::Print_settings::PRINT6_MED_RECON(),
        SUMMARY_OF_CARE() => IBEX::Print_settings::PRINT6_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::PRINT7() => {
        BOLD()            => IBEX::Print_settings::PRINT7_BOLDING(),
        TIME_PERSON()     => IBEX::Print_settings::PRINT7_TIME_PERSON(),
        SHOW_DELETED()    => IBEX::Print_settings::PRINT7_SHOW_DELETED(),
        GROUP_BY_USER()   => IBEX::Print_settings::PRINT7_GROUP_BY_USER(),
        CHRONOLOGICAL()   => IBEX::Print_settings::PRINT7_CHRONOLOGICAL(),
        MED_RECON()       => IBEX::Print_settings::PRINT7_MED_RECON(),
        SUMMARY_OF_CARE() => IBEX::Print_settings::PRINT7_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::PRINT8() => {
        BOLD()            => IBEX::Print_settings::PRINT8_BOLDING(),
        TIME_PERSON()     => IBEX::Print_settings::PRINT8_TIME_PERSON(),
        SHOW_DELETED()    => IBEX::Print_settings::PRINT8_SHOW_DELETED(),
        GROUP_BY_USER()   => IBEX::Print_settings::PRINT8_GROUP_BY_USER(),
        CHRONOLOGICAL()   => IBEX::Print_settings::PRINT8_CHRONOLOGICAL(),
        MED_RECON()       => IBEX::Print_settings::PRINT8_MED_RECON(),
        SUMMARY_OF_CARE() => IBEX::Print_settings::PRINT8_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::INF1() => {
         BOLD()          => IBEX::Print_settings::INF1_BOLDING(),
         TIME_PERSON()   => IBEX::Print_settings::INF1_TIME_PERSON(),
         GROUP_BY_USER() => IBEX::Print_settings::INF1_GROUP_BY_USER(),
         CHRONOLOGICAL() => IBEX::Print_settings::INF1_CHRONOLOGICAL(),
         MED_RECON()     => IBEX::Print_settings::INF1_MED_RECON(),
         EXCLUDE_HDR_FTR() => IBEX::Print_settings::INF1_EXCL_HDR_FTR(),
         SUMMARY_OF_CARE() => IBEX::Print_settings::INF1_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::INF2() => {
         BOLD()          => IBEX::Print_settings::INF2_BOLDING(),
         TIME_PERSON()   => IBEX::Print_settings::INF2_TIME_PERSON(),
         GROUP_BY_USER() => IBEX::Print_settings::INF2_GROUP_BY_USER(),
         CHRONOLOGICAL() => IBEX::Print_settings::INF2_CHRONOLOGICAL(),
         MED_RECON()     => IBEX::Print_settings::INF2_MED_RECON(),
         EXCLUDE_HDR_FTR() => IBEX::Print_settings::INF2_EXCL_HDR_FTR(),
         SUMMARY_OF_CARE() => IBEX::Print_settings::INF2_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::INF3() => {
         BOLD()          => IBEX::Print_settings::INF3_BOLDING(),
         TIME_PERSON()   => IBEX::Print_settings::INF3_TIME_PERSON(),
         GROUP_BY_USER() => IBEX::Print_settings::INF3_GROUP_BY_USER(),
         CHRONOLOGICAL() => IBEX::Print_settings::INF3_CHRONOLOGICAL(),
         MED_RECON()     => IBEX::Print_settings::INF3_MED_RECON(),
         EXCLUDE_HDR_FTR() => IBEX::Print_settings::INF3_EXCL_HDR_FTR(),
         SUMMARY_OF_CARE() => IBEX::Print_settings::INF3_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::INF4() => {
         BOLD()          => IBEX::Print_settings::INF4_BOLDING(),
         TIME_PERSON()   => IBEX::Print_settings::INF4_TIME_PERSON(),
         GROUP_BY_USER() => IBEX::Print_settings::INF4_GROUP_BY_USER(),
         CHRONOLOGICAL() => IBEX::Print_settings::INF4_CHRONOLOGICAL(),
         MED_RECON()     => IBEX::Print_settings::INF4_MED_RECON(),
         EXCLUDE_HDR_FTR() => IBEX::Print_settings::INF4_EXCL_HDR_FTR(),
         SUMMARY_OF_CARE() => IBEX::Print_settings::INF4_SUMMARY_OF_CARE(),
      },
      IBEX::Print_settings::FAX() => {
         BOLD()          => IBEX::Print_settings::FAX_BOLDING(),
         TIME_PERSON()   => IBEX::Print_settings::FAX_TIME_PERSON(),
         SHOW_DELETED()  => IBEX::Print_settings::FAX_SHOW_DELETED(),
         GROUP_BY_USER() => IBEX::Print_settings::FAX_GROUP_BY_USER(),
         CHRONOLOGICAL() => IBEX::Print_settings::FAX_CHRONOLOGICAL(),
         MED_RECON()     => IBEX::Print_settings::FAX_MED_RECON(),
         SUMMARY_OF_CARE() => IBEX::Print_settings::FAX_SUMMARY_OF_CARE(),
      },
};


## Method: new
##
## Purpose: Create a new IBEX::EMR::Print object
##
## Parameters: 0 - an IBEX::DB object
##             1 - the hospital site number
##             2 - A hash reference with the user's information (drs table)
##             3 - a hash reference with additional options
##               - patient_site - used if the patient is from a different site than the hospital
##
## Returns: an IBEX::EMR::Print object upon success, undef otherwise
sub new {
  my $class = shift;

  my ( $idb, $site, $user, $options ) = @_;

# Make sure we were given valid-looking site, user number, and options hash ref
  if (
          _is_invalid_site( $site )
       || ref( $user ) ne ref {}
       || ( defined $options && ref( $options ) ne ref {} )
       || ( exists $options->{ 'patient_site' }
            && _is_invalid_site( $options->{ 'patient_site' } ) )
     )
  {
    _add_error( IBEX::EMR::INVALID_PARAMS() );
    return;
  }

  if ( _is_invalid_db( $idb ) ) {
    _add_error( IBEX::EMR::INVALID_DB_OBJ() );
    return;
  }

  my $self = {
               'idb'  => $idb,
               'user' => $user,
               'site' => $site,
             };

  bless $self, $class;

  $self->{ 'patient_site' } = defined $options && exists $options->{ 'patient_site' } ? $options->{ 'patient_site' } : $site;

  $self->set_org();

  return $self;
}

## Method: audit_view
##
## Purpose: Store in the database a record of the user printing the chart
##
## Parameters: 0 - the vue.type
##             1 - an IBEX::DB object
##             2 - the user's site
##             3 - the user's drs.num
##             4 - the patient's ibex number
##
## Returns: None
sub audit_view {
  my ( $type, $IDB, $SITE, $USER, $IBEX ) = @_;
  my $TRXDAY = ( localtime )[6];
  my $now    = IBEX::Time::timestamp();

  # Store the user access info based on the site of the user
  $IDB->execute(
    "INSERT INTO vue(site,usr,ibex,vuedate,vueday,type,ip,ref)
                 VALUES($SITE,$USER,'$IBEX','$now',$TRXDAY,'$type','$ENV{REMOTE_ADDR}','ibex4h')"
               );
  return;
}

## Method: check_med_rec
##
## Purpose: Check if a patient has a Medication Reconciliation chart entry
##
## Parameters: None
##
## Returns: a boolean indicating if the patient has a Medication Reconciliation entry
##
## Note: This is a wrapper for the _patient_chart_view object and its
##       check_med_rec function, but this way code outside this file
##       can call the method without accessing the "internal" object.
sub check_med_rec {
  my $self = shift;
  return $self->{ 'view_obj' }->check_med_rec();
}

{
  our $orig_prep = '';

  ## Method: set_orig_prep
  ##
  ## Purpose: Set the string indicating who prepared the chart to print
  ##
  ## Parameters: 0 - the initials of the user who prepared the chart
  ##
  ## Returns: None
  sub set_orig_prep {
    my $self = shift if ref $_[0] eq __PACKAGE__;
    my $user_init = shift;
    $orig_prep = '  Prepared: ' . IBEX::Time::datetime_str() . ' by ' . ( $user_init =~ /\S/ ? $user_init : 'Interface' );
    $self->{ 'orig_prep' } = $orig_prep if $self;
    return;
  }

  ## Method: get_orig_prep
  ##
  ## Purpose: Get the string indicating who prepared the chart to print
  ##
  ## Parameters: None
  ##
  ## Returns: The string indicating who prepared the chart to print
  sub get_orig_prep {
    my $self = shift if ref $_[0] eq __PACKAGE__;
    return $self ? $self->{ 'orig_prep' } : $orig_prep;
  }
}

{
  our $page_footer = '';

  ## Method: set_page_footer
  ##
  ## Purpose: Set the site's page_footer info
  ##
  ## Parameters: 0 - the site's root directory ($ROOT)
  ##             1 - the number of the site
  ##
  ## Returns: None
  ##
  ## Note: Can work as an object-oriented call or as a method call
  sub set_page_footer {
    my $self = shift if ref $_[0] eq __PACKAGE__;
    my $root = shift;
    my $site = shift;
    if ( open my $fh,
       $root . 'inc' . $IBEX::DIR . $site . $IBEX::DIR . 'pfooter.txt' )
    {
      $page_footer = <$fh>;
      close $fh;
    }
    $self->{ 'page_footer' } = $page_footer if $self;
    return;
  }

  ## Method: get_page_footer
  ##
  ## Purpose: Get the site's page_footer info
  ##
  ## Parameters: None
  ##
  ## Returns: The site's page_footer info
  sub get_page_footer {
    my $self = shift if ref $_[0] eq __PACKAGE__;
    return $self ? $self->{ 'page_footer' } : $page_footer;
  }
}

## Method: get_org
##
## Purpose: get the object's org hash
##
## Parameters: None
##
## Returns: A reference to the org hash for the site of the patient
sub get_org {
  my $self = shift;
  return $self->{ 'org' };
}

## Method: get_patient
##
## Purpose: get the current patient's info
##
## Parameters: None
##
## Returns: A hash reference with the current patient's info
sub get_patient {
  my $self = shift;
  return $self->{ 'pat' };
}

## Method: get_print_file
##
## Purpose: get the file to which the object is printing
##
## Parameters: None
##
## Returns: The object's file used for printing
sub get_print_file {
  my $self = shift;
  return $self->{ 'print_file' };
}

## Method: get_print_settings
##
## Purpose: get the current printer settings for the object
##
## Parameters: None
##
## Returns: The IBEX::Print_settings object currently used
sub get_print_settings {
  my $self = shift;
  return $self->{ 'prtset' };
}

## Method: load_pat
##
## Purpose: Load the patient-specific information, which only needs to be done once per output
##
## Parameters: 0 - patient's ibex number
##
## Returns: None
sub load_pat {
  my $self = shift;
  my $ibex = shift;

  require IBEX::Patient;
  my $patient = IBEX::Patient->new($ibex);
  my $patres = $patient->get_all_fields();
  unless($patres->{'ibex'}) {
    require IBEX::Utils;
    IBEX::Utils::wlr('K');
  }

  ##Some medrec and account numbers have trailing spaces, so get rid of them
  $patres->{ 'medrec' }  =~ s/\s+$//;
  $patres->{ 'acctnum' } =~ s/\s+$//;

  my $idxcodes = {};
  if ( $patres->{ 'eun' } ) {
    IBEX::EMR::_idx_code_lookup(
                                 $self->{ 'idb' },
                                 $idxcodes,
                                 IBEX::EMR::IDX_URGENCY(),
                                 $self->{ 'org' }->{ 'urgcs' }
                               );
    $patres->{ 'urgency' } =
      $idxcodes->{ IBEX::EMR::IDX_URGENCY() }->{ $patres->{ 'eun' } };
  }

  my $dob = IBEX::Time::short_date( $patres->{ 'dob' } );

  my $weight = $patres->{ 'weight' };
  if ( $weight > 0 ) {
    $weight .= ' Kg';
  } elsif ( $weight < 0 ) {
    $weight = sprintf( '%0.1f %s', -$weight, 'Kg (est.)' );
  } else {
    $weight = '';
  }

  if ( $patres->{ 'height' } > 0) {
    $weight .= ' ' . $patres->{ 'height' } . ' cm.';
  }

  my $CANADIAN = $self->{'org_opts'}->is_YES( IBEX::OrgOptions::CANADIAN() );
  my $custom_insurance_id_label = $self->{'org'}->{'custom_insurance_id_label'};
  my $custom_insurance_short_label = $self->{'org'}->{'custom_insurance_short_label'};
  my $patname = $patient->get_name({'site' => {'opts' => $self->{'org'}->{'opts'}}, 'truncate' => 1});
  my $age_gender = $patient->get_gender_age();
  $patres->{ 'patient_footer_line' } =
      'Name: ' . $patname
    . '  DOB: '  . $dob . ' ' . $age_gender
    . '  MedRec: ' . IBEX::Print::mask_medrec($patres->{ 'medrec' })
    . '  AcctNum: ' . $patres->{ 'acctnum' };
  if ( $custom_insurance_id_label && $CANADIAN ) {
	  $patres->{'patient_footer_line'} .= '  '.$custom_insurance_short_label.': '. IBEX::Print::mask_cin($patres->{ 'custom_insurance_id' });
	}
  my @psheading;
  if ( $self->{ 'org' }->{ 'psheading' } ) {
    #you can't add an array element here without adding spacing in ps_top()
    @psheading = (
                   $patname,
                   sprintf( '%s: %s %s', 'DOB', $dob, $age_gender ),
                   "Wt/Ht: $weight",
                   ("MedRec: " . IBEX::Print::mask_medrec($patres->{'medrec'})),
                   "AcctNum: $patres->{'acctnum'}"
                 );
    if ($custom_insurance_id_label &&  $CANADIAN) { 
      push @psheading, $custom_insurance_short_label.': '. IBEX::Print::mask_cin($patres->{ 'custom_insurance_id' });
    }
  }
  $patres->{ '_psheading' } = \@psheading;

  ##Get all of the patient's active images (trx.type == 'K')
  my @images;
  my $sql = "SELECT losecs,name,trxdate
           FROM trx
           WHERE site = ? AND
                 ibex = ? AND
                 type = 'K' AND
                 status = 'A'";
  while (
          my $res =
          $self->{ 'idb' }->select_rows(
                                         $sql,
                                         $self->{ 'patient_site' },
                                         $patres->{ 'ibex' }
                                       )
        )
  {
    push @images,
      [ $res->{ 'losecs' }, $res->{ 'name' }, $res->{ 'trxdate' } ];
  }
  $patres->{ 'images' } = \@images;

  $self->{ 'pat' } = $patres;
  return $self->_setup_chart_view();
}

## Method: log_chart_print
##
## Purpose: Log to the patient's chart the chart print/preview
##
## Parameters: 0 - a hash refence with options
##               - print_preview - indicate we're currently previewing the chart
##               - current_site_name - the name of the user's site (needed when
##                                     viewing the chart of a patient from a
##                                     different site
##               - user_name - the name of the user
##               - interface - a boolean indicating the interface viewed the chart
##
## Returns: None
sub log_chart_print {
  my $self = shift;
  my $opts = shift;

  my ( $fh, $vue );
  $opts = defined $opts && ref $opts eq ref {} ? $opts : {};

  my $EMR = IBEX::EMR->new($self->{'org'}->{'site'}, $self->{'view_obj'}->get_patient_field('ibex'), {'for_writing' => 1});
  if ($EMR) {
    my $line = IBEX::EMR::Line->new({
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $self->{'user'}->{'num'},
      'section'  => IBEX::EMR::SECT_ADMIN(),
    });
    my $data;
    if ($opts->{'print_preview'}) {
      $line->{'nct'} = IBEX::EMR::NCT_CHART_VIEW();
      $line->{'part'} = 'CHART VIEW';
      $vue = 'W';##Indicates Print Preview
      if ($opts->{'current_site_name'} =~ /\S/ && $opts->{'user_name'} =~ /\S/) {
        $data = IBEX::EMR::Line::DataSegment->new({
          'type'  => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
          'value' => $opts->{'user_name'} . ' (' .  $opts->{'current_site_name'} . ')',
        });
      }
    } else {
      $line->{'nct'} = IBEX::EMR::NCT_CHART_PRINT();
      $line->{'part'} = 'CHART PRINT';
      $vue = 'P';##Indicates regular print/fax/interface
      if ($opts->{'interface'}) {
        $data = IBEX::EMR::Line::DataSegment->new({
          'type'  => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
          'value' => 'Chart sent by text interface',
        });
      }
    }

    $line->{'data'} = [$data];
    $EMR->write_lines($line);
  }

  if ( $vue && $self->{'org_opts'}->get_option( IBEX::OrgOptions::LOG_CHART_VIEWS() ) eq IBEX::OrgOptions::YES() ) {
    audit_view($vue, $self->{'idb'}, $self->{'site'}, $self->{'user'}->{'num'}, $self->{'pat'}->{'ibex'} );
  }

  return;
}

## Method: read_idx
##
## Purpose: Read the idx table to find chrono print and repeating phrase settings
##
## Parameters: None
##
## Returns: None
sub read_idx {
  my $self = shift;

  my $sql = "SELECT id,name,misc,type FROM idx
             WHERE site=? AND type = ? AND status = 'A'
             ORDER BY name";

  my (@idxvals, $spl);
  while (my $res = $self->{'idb'}->select_rows($sql, $self->{'org'}->{'nctcs'}, IDX_CHART_TYPE)) {
    if ( $res->{'id'} ne 'SYS' ##ignore the Core SYS settings
         && substr($res->{'misc'}, 3, 1) eq 'Y' ##Chrono print
         && substr($res->{'misc'}, 1, 1) eq 'Y')##Grouped in chart view
    {
      $self->{'typechrono'}->{$res->{'id'}} = 1;
    }
  }
  return;
}

## Method: send_chart
##
## Purpose: send a chart to the printer/fax/interface
##
## Parameters: 0 - a hash reference with the settings for the chart and device
##                 file_handle (required) - an open file handle
##                 sequence - the nct column to use for the chart sequence
##
## Returns: 1 on success, 0 otherwise
sub send_chart {
  my $self = shift;
  my $settings = shift;

  return unless ref $settings eq ref {} &&
                exists $settings->{'file_handle'} &&
                (exists $settings->{'fax_num'} ||
                 (exists $settings->{'sequence'} &&
                  exists $settings->{'settings'} &&
                  exists $settings->{'output_type'} &&
                  exists $settings->{'format_type'}
                 )
                );
  $self->{'view_obj'}->set_print_file($self->{'print_file'});
  $self->{'view_obj'}->set_file_handle($settings->{'file_handle'});

  my $font_obj = IBEX::EMR::Print::Font_constants::set_postscript_fonts();
  $self->{'view_obj'}->set_font_obj($font_obj);

  if ($settings->{'fax_summary'} || $settings->{'include_soc'}) {
    my $bad_fax = $self->{'view_obj'}->fax($settings->{'fax_num'}, $settings);
    if ($bad_fax =~ /\S/) {
      $self->_add_error($bad_fax) ;
      return 0;
    }
  }
  else {
    $self->_prepare_chart_view($settings);

    if (exists $settings->{'fax_num'}) {
      my $bad_fax = $self->{'view_obj'}->fax($settings->{'fax_num'});

      if ($bad_fax =~ /\S/) {
        $self->_add_error($bad_fax);
        return 0;
      }
    }
    else {
      $self->{'view_obj'}->print_chart($settings->{'printer'}, $settings);
    }
  }

  return 1;
}

## Method: set_org
##
## Purpose: Setup the org information for the site
##
## Parameters: 0 (optional) - the site whose settings should be used
##
## Returns: None
sub set_org {
  my $self = shift;

  ##The patient's site should be used for the org settings, so the proper name and site settings are used
  ##  when displaying the chart
  my $site = shift || $self->{'patient_site'};

  my $orgres = $self->{'idb'}->select_row(
    ' SELECT timeout, nct, opts, name, ccowclsid, ccowsuffix, ccowpage,
    generic, root, firstnct, gotfax, siteshare, scanroot, site,
    mdmancopy, t1copy, trcopy, nctcs, drcopy, exitcs, admdoc, attdoc,
    refdoc, prtset, auxprint, barcode, orderssection, mdtplsite,
    faxserverip,visitsvc,mdvisitsvc,
    ifmargins, medroutecs, medunitcs, urgcs, urglabel, tidcs, custom_insurance_id_label,
    custom_insurance_short_label,gotmeds FROM org WHERE site =
    ?', $site);

  ##If chart code sharing is done, get the settings from the other site
  if ($orgres->{'nctcs'} != $site) {
    my $res = $self->{'idb'}->select_row("select auxprint, prtset
                                          from org
                                          where site = $orgres->{'nctcs'}");
    $orgres->{'auxprint'} = $res->{'auxprint'};
    $orgres->{'prtset'} = $res->{'prtset'};
  }

  $self->{'org_opts'} = IBEX::OrgOptions->new($orgres->{'opts'});
  $self->{'prtset'} = IBEX::Print_settings->new($orgres->{'prtset'});

  ##Postscript Header location (T = Top)
  $orgres->{'psheading'} = $self->{'org_opts'}->get_option( IBEX::OrgOptions::PS_HEADER_LOC() ) eq IBEX::OrgOptions::TOP_RIGHT();

  ##Postscript use barcode
  $orgres->{'psbarcode'} = $self->{'org_opts'}->get_option( IBEX::OrgOptions::PS_BARCODE() ) eq IBEX::OrgOptions::YES();
  $self->{'org'} = $orgres;
  return;
}

## Method: set_print_file
##
## Purpose: Set the file location printing is done to
##
## Parameters: 0 - the location of the file
##
## Returns: None
sub set_print_file {
  my $self = shift;
  my $file = shift;
  $self->{'print_file'} = $file;
  return;
}

## Method: set_print_settings_site
##
## Purpose: Set the site and printer settings from the site
##
## Parameters: 0 - the site which should be used for printer settings (actually looks at that site's org.nctcs)
##
##
## Returns: None
sub set_print_settings_site {
  my $self = shift;
  my $site_with_settings = shift;

  ##if it's the same site or we already have the settings for the site, nothing needs to change
  return if $site_with_settings == $self->{'org'}->{'site'} ||
            $site_with_settings == $self->{'print_settings_site'};

  my $res = $self->{'idb'}->select_row("select nctcs, auxprint, prtset from org where site = $site_with_settings");

  return if $res->{'nctcs'} == $self->{'org'}->{'site'};

  $self->{'org'}->{'nctcs'} = $res->{'nctcs'}; ##this is the nctcs we actually care about
  if ($res->{'nctcs'} != $site_with_settings) {
    $res = $self->{'idb'}->select_row("select auxprint, prtset from org where site = $res->{'nctcs'}");
  }

  $self->{'org'}->{'auxprint'} = $res->{'auxprint'};
  $self->{'org'}->{'prtset'} = $res->{'prtset'};
  $self->{'prtset'} = IBEX::Print_settings->new($res->{'prtset'});

  return;
}

## Method: vital_sign_entry
##
## Purpose: Create a chart entry of vital signs that can get interpreted the same as other chart entries
##
## Parameters: 0 - the chart line data for the vital signs
##             1 - the attributes which match up to the vital signs
##
## Returns: An ampersand-delimited list of the vital sign entries, ready to be read
##            like a normal chart line entry
sub vital_sign_entry {
  my ($vs_entry, $attrib_entry) = @_;

  my @attributes = ref $attrib_entry ? @{$attrib_entry} : ();
  my @vs = @{$vs_entry};

  my $has_vitals     = (join('', @vs[0..5, 7 .. 8])) =~ /\S/;
  my $has_attributes = (join('', @attributes)) =~ /\S/;
  return unless ($has_vitals || $has_attributes);

  my @new_segments;
  ## Create an EMR line's data section so vital signs properly display

  for my $ix ( 0, 7, 1..5, 8, 6 ) {
    $vs[$ix]  = '' if $vs[$ix] eq '/';
    my $value = $vs[$ix];
    my $delimiter = ' ';
    my $attrib = $attributes[$ix];
    $attrib =~ s/^\s*(?:on)?\s*\((.+)\)/$1/;
    if ($ix == 5) {
      $attrib =~ s/^\s*on:? //i;
      $delimiter .= 'on ' if $attrib =~ /\S/;
    }
    $value .= "$delimiter($attrib)" if $attrib =~ /\S/;
    push @new_segments, IBEX::EMR::Line::DataSegment->new({
      $ix <= $#{VITAL_SIGN_ENTRIES()} ? %{VITAL_SIGN_ENTRIES->[$ix]} : (),
      'value' => $value,
    });
  }

  return \@new_segments;
}

## Method: _prepare_chart_view
##
## Purpose: Prepare the object's chart view for printing
##
## Parameters: 0 - a hash reference with margins, output_type, sequence,
##                 title, and line_length set
##
## Returns: None
sub _prepare_chart_view {
    my $self     = shift;
    my $settings = shift;

    $self->{'view_obj'}->set_output_settings( $settings->{'settings'} );    ##set the settings first, as other routines may rely on them
    $self->{'view_obj'}->reset_lines();    ##make sure when printing multiple chart views extra info doesn't display on the secondary views
    $self->{'view_obj'}->mark_triageheader_incomplete();

    $self->{'view_obj'}->load_nct( $self->{'org'}->{'nctcs'}, $settings->{'sequence'} );

    $self->{'view_obj'}->set_format_type( $settings->{'format_type'} );
    $self->{'view_obj'}->set_max_margins( $settings->{'margins'} );
    $self->{'view_obj'}->set_output_type( $settings->{'output_type'} );
    $self->{'view_obj'}->set_sequence( $settings->{'sequence'} );
    $self->{'view_obj'}->set_should_print_images( $self->{'view_obj'}->is_selected(PRINT_IMAGES) );
    $self->{'view_obj'}->set_title( $settings->{'title'} );
    $self->{'view_obj'}->set_line_length( $settings->{'line_length'} ) if $settings->{'line_length'} =~ /^\d+$/;

    $self->{'view_obj'}->prepare_chart();    ##call this after all of the view_obj settings are done

    return;
}

## Method: _setup_chart_view
##
## Purpose: Add the "magic" sections to the chart and create the _patient_chart_view object
##
## Parameters: None
##
## Returns: One on success, undef otherwise
sub _setup_chart_view {
  my $self = shift;

  my $emr = IBEX::EMR->new(
                            $self->{ 'patient_site' },
                            $self->{ 'pat' }->{ 'ibex' },
                            {
                              'idb'            => $self->{ 'idb' },
                              'keep_raw_lines' => 1
                            }
                          );
  unless ( $emr ) {
    $self->_add_error( IBEX::EMR::get_last_error() );
    return;
  }

  ##Add the magic sections
  $emr->add_magic_allergy( $self->{ 'pat' }->{ 'medrec' }, 1 );
  $emr->add_magic_med_admin( $self->{ 'user' }->{ 'num' }, $self->{ 'org' } );
  $emr->add_magic_orders( $self->{ 'org' } );
  $emr->add_magic_problem_list();

  my ( @fsvitals, %fsattributes, $vsnum, $known_vital_signs_cnt, $assessments_cnt );

  ##Find the vital signs and attributes
  foreach my $vs_entry ( @{ $emr->get_active_emr_lines( IBEX::EMR::NCT_FLOWSHEET_VS(), IBEX::EMR::NCT_FLOWSHEET() ) } ) {
    if ( $vs_entry->{ 'section' } eq IBEX::EMR::SECT_VITAL_SIGNS() ) {
      $vsnum = $vs_entry->{ 'nct' };
    }

    my $emr_line = IBEX::EMR::Line->new($vs_entry);

    if ($vs_entry->{'nct'} == IBEX::EMR::NCT_FLOWSHEET_VS()) {
      if ( $vs_entry->{ 'section' } eq IBEX::EMR::SECT_VITAL_SIGNS() ) {
        $known_vital_signs_cnt += $emr_line->data();
      }
      else {
        $assessments_cnt += $emr_line->data();
      }
    }

    if ( $vs_entry->{ 'nct' } == IBEX::EMR::NCT_FLOWSHEET() ) {
      if ( $vs_entry->{ 'section' } eq IBEX::EMR::SECT_FLOWSHEET() ) {
        push @fsvitals, $vs_entry;
      }
      elsif ( $vs_entry->{ 'section' } eq IBEX::EMR::SECT_FLOWSHEET_ATTRIB() ) {
        ##make sure the flowsheet attributes appear next to the correct chart entry
        $fsattributes{ $vs_entry->{ 'chart_xref' } } = $emr_line->data();
      }
    }
  }

  if ( $fsvitals[0] ) {    ##First vital signs
    ##we want to make a copy of the entry, so that any changes made to the entry for display purposes aren't affecting the
    ## ability to show the first vitals in the header
    my %vitals_hash = %{ $fsvitals[0] };
    $self->{ 'pat' }->{ 'first_vitals' } = \%vitals_hash;
    $self->{ 'pat' }->{ 'first_vitals_attributes' } =
      exists $fsattributes{ $fsvitals[0]->{ 'chart_xref' } } ? $fsattributes{ $fsvitals[0]->{ 'chart_xref' } } : [];
  }

  ##If we don't have a a VITAL SIGNS entry, we need to find the nct.num for it
  if ( @fsvitals && !$vsnum ) {
    $vsnum = $self->{ 'idb' }->select_row(
                                           "SELECT num
                                            FROM nct
                                            WHERE doctype='CORE' AND hname='VITAL SIGNS' AND
                                                  tname='VITAL SIGNS' AND status='A' AND
                                                  site=$self->{'org'}->{'nctcs'}"
                                         )->{ 'num' };
  }

  ##If we do have vitals signs, we need to create the VITAL SIGNS section
  if ( $vsnum ) {
    foreach my $line ( @fsvitals ) {
      my $parsed_line = IBEX::EMR::Line->new($line);

      ## make sure we didn't have any assessments that were done when we didn't know about vitals like MAP or End-Tidal C02
      my @possible_vitals = @{$parsed_line->data()};
      if ($known_vital_signs_cnt < 8 && $assessments_cnt) {
        splice @possible_vitals, $known_vital_signs_cnt - 1, 0, ('') x (8 - $known_vital_signs_cnt);
      }

      my $new_segments = vital_sign_entry(\@possible_vitals, $fsattributes{ $line->{ 'chart_xref' } });
      $parsed_line->nct($vsnum);
      $parsed_line->data($new_segments);
      @{$line}{'data', 'nct'} = @{$parsed_line->emr_line()}{'data', 'nct'};

      $line->{ 'section' } = IBEX::EMR::SECT_VITAL_SIGNS();
      $line->{ 'part' }    = 'VITAL SIGNS';
      $line->{ 'no_link' } = 1;
    }
  }

  for my $vital_line ( @{$emr->get_active_emr_lines()} ){ # Triage and Templates
    next if $vital_line->{'part'} ne 'VITAL SIGNS';
    next if grep { $vital_line->{'nct'} eq $_ } ( IBEX::EMR::NCT_FLOWSHEET_VS(), IBEX::EMR::NCT_FLOWSHEET(), $vsnum );

    my $parsed_line = IBEX::EMR::Line->new($vital_line);
    my $vital_segments = $parsed_line->data();
    my ($vital_data, $vital_attributes) = _extract_vitals_from_template_segments($parsed_line->nct(), $vital_segments, IBEX::Time::short_date_time($parsed_line->user_time()));
    my $reformatted_segments = vital_sign_entry($vital_data, $vital_attributes);
    $parsed_line->data($reformatted_segments);

    $vital_line->{'data'} = $parsed_line->emr_line()->{'data'};
  }

  ##Once we have a chart, we need the idx info for grouping and repeating phrases
  $emr->setup_repeating_phrases($self->{'org'}->{'nctcs'});
  $self->{'emr'} = $emr;
  $self->read_idx();

  $self->{ 'view_obj' } =
    _patient_chart_view->new(
                              $self->{ 'idb' },
                              $self->{ 'emr' },
                              $self->{ 'pat' },
                              $self->{ 'user' },
                              $self->{ 'org' },
                              $self->{ 'prtset' }
                            );
  return 1;
}


# Handle Triage and Template vital signs lines, which use different orderings and different naming conventions for the vitals signs.
sub _extract_vitals_from_template_segments {
  my $nct = shift;
  my $data_segments = shift;
  my $time = shift; # Triage VS lines include a time among the data segments, other templates do not (so the user_time value was sent instead)

  my @order = qw(BP Pulse Resp Temp Pain O21 Time MAP EndTidal);

  my %vital_data;
  my %vital_attributes;
  @vital_data{@order} = ('') x @order;
  @vital_attributes{@order} = ('') x @order;

  if ($nct eq IBEX::EMR::NCT_TRIAGE) {
    my $current = '';
    for my $segment (@{$data_segments}) {
      if ($segment->chart_writer() =~ /^[Cc](\w+)/) {
        $current = $1;
        $vital_data{$current} = $segment->value();
      } elsif ($segment->chart_writer() =~ /^s$/i) {
        $vital_attributes{$current} .= ($vital_attributes{$current} =~ /\S/ ? ', ' : '') . $segment->value();
      }
    }
  } else {
    for my $segment (@{$data_segments}) {
      if ($segment->javascript() =~ /^VVEA(\w+)/) {
        my $type = $1;
        $type =~ s/_\d+$//;
        $vital_attributes{$type} .= ($vital_attributes{$type} =~ /\S/ ? ', ' : '') . $segment->value();
      } elsif ($segment->javascript() =~ /^VVE(\w+)/) {
        my $type = $1;
        $type =~ s/^(BP)[SD]$/$1/;
        if ($type eq 'BP' && $vital_data{$type} =~ /\S/) {
          $vital_data{$type} .= '/';
        }
        $vital_data{$type} .= $segment->value();
      }
    }
    $vital_data{'Time'} = $time;
  }

  return [@vital_data{@order}], [@vital_attributes{@order}];
}


## Package: _patient_chart_view
##
## Purpose: Internal object holding the chart
##
## Methods: new
##          add_summary_of_care
##          add_line
##          check_med_rec
##          entry_audit_display
##          fax
##          format_chart
##          format_chart_entry
##          format_date
##          get_font_obj
##          get_headerfooter_exclude
##          get_images
##          get_left_indent
##          get_line_length
##          get_lines
##          get_margin_indent
##          get_max_margins
##          get_org
##          get_output_type
##          get_page_number
##          get_patient_field
##          get_postscript_position
##          get_sequence
##          get_setting
##          get_title
##          get_triage_order
##          get_user_key
##          increment_pages
##          init_time_stamp
##          is_pcl
##          is_postscript
##          is_selected
##          line_count
##          load_nct
##          make_table
##          mark_triageheader_complete
##          mark_triageheader_incomplete
##          overflow
##          paragraph_write
##          pcl_eop
##          pcl_print
##          prepare_chart
##          prepend_line
##          print_chart
##          process_chart_markup
##          ps_eop
##          add_user_key
##          ps_print
##          ps_top
##          reset_lines
##          reset_pages
##          section_header
##          set_chrono_by_entrytime
##          set_chrono_by_systemtime
##          set_file_handle
##          set_font_obj
##          set_format_type
##          set_headerfooter_exclude
##          set_left_indent
##          set_line
##          set_line_length
##          set_max_margins
##          set_org
##          set_output_settings
##          set_output_type
##          set_postscript_position
##          set_print_file
##          set_sequence
##          set_should_print_images
##          set_title
##          should_do_triageheader
##          should_print_images
##          should_print_med_rec
##          should_show_date
##          show_date_index
##          _add_line
##          _drs_names_inits
##          _set_chrono_value
##
## Tests: IBEX_EMR.t (kind of)
package _patient_chart_view;

use IBEX::EMR;
use IBEX::OrgOptions;
use IBEX::Print_settings;

use constant {
  FIND_PRE => qr/\<(\/)?pre\>/,

  NO  => IBEX::Print_settings::NO,
  YES => IBEX::Print_settings::YES,

  TOP_MARGIN    => 'top',
  BOTTOM_MARGIN => 'bottom',
  LEFT_MARGIN   => 'left',
  RIGHT_MARGIN  => 'right',

  OTHER_USER     => 'Other',
  OTHER_USER_NUM => 0,
};

use constant MARGIN_ORDER => [
  TOP_MARGIN(),
  BOTTOM_MARGIN(),
  LEFT_MARGIN(),
  RIGHT_MARGIN(),
];

use constant NO_TIMESTAMP => {
                               IBEX::EMR::NCT_KNOWN_ALLERGY() => 1,
                               IBEX::EMR::NCT_MED_ADMIN()     => 1,
                               IBEX::EMR::NCT_PROBLEM_LIST()  => 1,
                             };

## Method: new
##
## Purpose: Create a new _patient_chart_view object
##
## Parameters: 0 - an IBEX::DB object
##             1 - an IBEX::EMR object for the current patient
##             2 - a hash reference with the patient's info
##             3 - a hash reference with the user's info
##             4 - a hash reference with the site's info
##             5 - an IBEX::Print_settings object with the patient's site's print options
##
## Returns:
sub new {
  my ( $class, $idb, $emr, $rpat, $user_hash, $org, $print_settings ) = @_;


  my @users = ($emr->get_users(), $rpat->{ 'doctor' }, $rpat->{ 'primarynurse' }, $emr->get_magic_orders_users());
  # Remove duplicate elements from this array to avoid duplicate contents in chart preview/print
  { my %hash = map { $_, undef } @users;
    @users = keys %hash;
  }


  my $self = {
               emr            => $emr,
               fileusers      => \@users,
               chart_nums     => [ $emr->get_nct_nums() ],
               triageheader   => 1,
               prts           => [],
               pat            => $rpat,
               site           => $org->{ 'site' },
               idb            => $idb,
               user           => $user_hash,
               print_settings => $print_settings,
             };

  bless $self, $class;

  ##Setup the names and initials of the users who have chart entries
  $self->{ 'users' } = _drs_names_inits( $idb, @users );

  $self->set_org( $org );

  return $self;
}

## Method: add_line
##
## Purpose: Allows new lines to be added to the displayed chart
##
## Parameters: 0 - The string representing the new line
##             1 - a boolean indicating the line should be bold
##             2 - a boolean indicating the line should be shaded
##             3 - a boolean indicating the line is a section header
##             4 - a boolean indicating the line should be not escape the values
##
## Returns: None
sub add_line {
  my $self = shift;
  $self->_add_line( 1, 0, @_ );
  return;
}

## Method: add_summary_of_care
##
## Purpose: Adds the summary of care to the object's file
##
## Parameters: None
##
## Returns: None
sub add_summary_of_care {
  my $self = shift;

  require IBEX::CareBridge;

  ##Summary of Care is only done on postscript
  my $cb = IBEX::CareBridge->new({'pat' => {'ibex' => $self->get_patient_field( 'ibex' )},
                                  'org' => $self->get_org(),
                                 });
  my $file_handle = $self->{'file_handle'};
  my $soc = IBEX::PDF::pdf_to_ps($cb->soc_file, $self->get_org('root'));
  foreach (@{$soc}) {
    print $file_handle $_;
  }
  return;
}

## Method: add_user_key
##
## Purpose: Adds the user key to the end of a chart display
##
## Parameters: None
##
## Returns: None
sub add_user_key {
  my $self = shift;

  my @user_keys = $self->get_user_key();

  ##If we don't have any users or are doing Group by User, the key shouldn't display
  return
    unless @user_keys
      && !$self->is_selected( IBEX::EMR::Print::GROUP_BY_USER() );

  $self->add_line( '' );
  $self->add_line( 'Key:', 1 );
  my $i = 0;
  my $tmp;
  my $break = 3;
  $break = 2 unless $self->is_postscript();

  foreach ( @user_keys ) {
    if ( /\S/ ) {
      if ( $i > $break && $i < 5 ) {
        $i = 0;
        $self->add_line( $tmp, 1 );
        $tmp = '';
      }
      $tmp = $tmp . '  ' . $_;
      $i++;
    }
  }
  $self->add_line( $tmp, 1 );
  return 1;
}

## Method: check_med_rec
##
## Purpose: Check to see if the patient had a medication reconciliation
##
## Parameters: None
##
## Returns: a boolean indicating if the patient has a Medication Reconciliation entry
sub check_med_rec {
  my $self = shift;
  return $self->{ 'emr' }->is_nct_present( IBEX::EMR::NCT_MED_REC() );
}

## Method: entry_audit_display
##
## Purpose: potentially return a formatted user and date/time display entry
##
## Parameters: 0 - an IBEX::EMR line of the patient's chart
##             1 - a font constant to indicate small text
##             2 - a font constant to indicate normal-sized text
##
## Returns: The time stamp with a user's initials, if there is a time entry
sub entry_audit_display {
  my $self = shift;

  my ( $chart_line, $small_markup, $norm_markup ) = @_;
  my $date_position = $self->show_date_index();

  if ( $chart_line->{ $date_position } ) {
    my $time_stamp =
      $self->init_time_stamp(
                              $chart_line->{ $date_position },
                              $chart_line,
                            );
    if ( $time_stamp =~ /\S/ ) {
      my $entry = ' (' . $time_stamp . ')';
      if ($small_markup && $norm_markup) {
        $entry = $small_markup . $entry . $norm_markup;
      }
      return $entry;
    }
  }
  return;
}

## Method: fax
##
## Purpose: Faxes a patient's chart
##
## Parameters: 0 - the number which should be faxed to
##             1 - a hash reference with additional options
##               - include_med_rec - include the Medication Reconciliation
##               - summary - fax a summary of the chart
##               - include_soc - include Summry Of Care
##
## Returns: undef on success, otherwise an error message
sub fax {
  my $self    = shift;
  my $faxto   = shift;
  my $options = shift || {};

  my $file_handle = $self->{ 'file_handle' };
  if ( $options->{ 'include_med_rec' } ) {
    my $medrecprint =
      IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(
        $self->{ 'site' },
        $self->{ 'pat' },
        $self->{ 'org' },
        $self->{ 'user' },
        $self->{ 'emr' }->get_emr_lines(),
      );
    print $file_handle IBEX::Print::text2ps(
                            $medrecprint,
                            $self->{ 'pat' }->{ 'patient_footer_line' },
                            IBEX::EMR::Print::get_orig_prep(),
                            $self->{ 'org' }->{ 'name' },
                            IBEX::EMR::Print::MED_RECON_TXT(),
                            $self->{ 'org' },
                            $self->{ 'pat' }
    );
  }
  elsif ( $options->{ 'include_soc' } ) {
    $self->add_summary_of_care();
  }
  elsif ( !$options->{ 'fax_summary' } ) {
    if ( $self->{ 'org' }->{ 'gotfax' } eq 'E' ) {
      $self->set_format_type( 'C' );
      $self->pcl_print();
    }
    else {
      $self->set_format_type( 'P' );
      $self->add_user_key();
      $self->ps_print();
      $self->add_summary_of_care() if $self->is_selected( IBEX::EMR::Print::SUMMARY_OF_CARE() );
    }
  }

  close $file_handle;#make sure output file is closed before trying to fax

  require 'lib21.ibx';
  my ( $FAXES, $ERRTXT ) =
    IBEX::FAX::vfx(
                    'vfx',
                    $self->{ 'org' }->{ 'faxserverip' },
                    $self->get_patient_field( 'ibex' ),
                    $faxto,
                    $self->{ 'print_file' },
                    'ps'
                  );

  if ( $FAXES =~ /\S/ ) {
    chomp $FAXES;

    my $EMR = IBEX::EMR->new($self->{'org'}->{'site'}, $self->get_patient_field('ibex'), {'for_writing' => 1});
    if ($EMR) {
      my $sys_time = IBEX::Time::timestamp();
      my $user     = $self->{'user'}->{'num'};
      my @lines;
      if ($options->{'include_med_rec'} || $self->should_print_med_rec()) {
        push(@lines, IBEX::EMR::Line->new({
          'sys_time' => $sys_time,
          'user'     => $user,
          'nct'      => 224,
          'section'  => IBEX::EMR::SECT_ADMIN(),
          'part'     => IBEX::EMR::Print::MED_RECON_TXT() . ' FAX',
          'data'     => [$FAXES],
        }));
      }
      if ($options->{'include_soc'}) {
        push(@lines, IBEX::EMR::Line->new({
          'sys_time' => $sys_time,
          'user'     => $user,
          'nct'      => 227,
          'section'  => IBEX::EMR::SECT_ADMIN(),
          'part'     => 'SUMMARY OF CARE FAX',
          'data'     => [$FAXES],
        }));
      }
      unless ($options->{'include_med_rec'} && $options->{'include_soc'}) {
        push(@lines, IBEX::EMR::Line->new({
          'sys_time' => $sys_time,
          'user'     => $user,
          'nct'      => 8,
          'section'  => IBEX::EMR::SECT_ADMIN(),
          'part'     => 'CHART FAX',
          'data'     => [$FAXES],
        }));

        ##If the org.opts setting wants a chart view audit, do the audit of the fax here
        if ($self->{'org_opts'}->get_option(IBEX::OrgOptions::LOG_CHART_VIEWS()) eq IBEX::OrgOptions::YES()) {
          IBEX::EMR::Print::audit_view( 'F',
                                        $self->{ 'idb' },
                                        $self->{ 'site' },
                                        $self->{ 'user' }->{ 'num' },
                                        $self->{ 'pat' }->{ 'ibex' } );
        }
      }

      $EMR->write_lines(@lines);
    }
  }

  if ( $ERRTXT =~ /\S/ ) {
    return
        $ERRTXT . ' '
      . $self->{ 'org' }->{ 'faxserverip' } . ' '
      . $self->get_patient_field( 'ibex' ) . ' '
      . $faxto . ' '
      . $self->{ 'print_file' };
  }
  return;
}

## Method: format_chart
##
## Purpose: Main format routine: handles grouping by section, sub-section chrono prints, and paragraph printing
##
## Parameters: 0 (optional) - a user number whose entries should be used
##
## Returns: None
sub format_chart {
    my $self = shift;
    my $user = shift;

    $self->{'emr'}->set_current_user($user);

    ##We're either sorting chronologically, or with the settings done in Admin->Chart View
    my $sort_type = exists $self->{'chrono'} ? $self->{'chrono'} : $self->get_sequence();

    ##Orders are a little different and we need to make sure they're included properly
    if ( $self->{'emr'}->get_nct_value( IBEX::EMR::NCT_ORDERS(), $self->get_sequence() ) ) {
      $self->{'emr'}->get_magic_orders_output($self->{'org'}->{'orderssection'}, $self->{'users'},
                { 'use_line_feed' => 1,
                  'show_user_unsigned_only' => 0,
                  'show_all_unsigned_only' => 0,
                  'for_printing' => 1
                });

    }

    my $show_deletes = $self->is_selected( IBEX::EMR::Print::SHOW_DELETED() );
    if ( $self->{'emr'}->get_nct_value( IBEX::EMR::NCT_ORDER_DETAILS(), $self->get_sequence() ) ) {
	  my @users;
	  foreach (keys %{$self->{'users'}}) {
	    push @users, $_;
	  }
      $self->{'emr'}->get_magic_orders_output(
                                               $self->{'org'}->{'orderssection'},
                                               $self->{'users'},
                                               {
                                                 'use_line_feed' => 1,
                                                 'order_details' => 1,
                                                 'show_deletes' => $show_deletes ? 1 : 0,
                                                 'show_user_unsigned_only' => 0,
                                                 'show_all_unsigned_only' => 0,
                                                 'for_printing' => 1,
												 'users_to_display' => \@users
                                               }
      );
    }

    $self->{'emr'}->sort_emr_lines($sort_type);

    ## If we are doing "Group by User" we need to find the entries a particular user made,
    ## but we don't want to apply the filter
    ## and remove entries made by other users, because we may need them later for other prints
    ## Deleted entries only display on postscript views
    my @lines = $show_deletes && $self->is_postscript() ?
                  @{ $self->{'emr'}->get_emr_lines() } :
                  @{ $self->{'emr'}->get_active_emr_lines() };

    # Only get entries made by a particular user, except for follow ups, which are special
    if ( defined $user ) {

      # All entries (except medication services) associated with a particular user
      my @user_lines = grep {
        ( $_->{'nct'} != IBEX::EMR::NCT_MED_SVC() && $_->{'user'} == $user ) ||
          ( $user == OTHER_USER_NUM               && exists NO_TIMESTAMP()->{ $_->{'nct'} } )
      } @lines;

      # All medication services entries
      my @medsvc_lines = grep { $_->{'nct'} == IBEX::EMR::NCT_MED_SVC() } @lines;

      # Go through each medication service entry and find the entries for this
      # user, then add in any follow ups associated with that line, regardless of user
      foreach my $ml (@medsvc_lines) {
        if ($ml->{'user'} == $user && $ml->{'losecs'} =~ /\S/) {
          push(@user_lines, $ml);
          my @followups = grep { $_->{'chart_xref'} == $ml->{'losecs'} } @medsvc_lines;
          push(@user_lines, @followups);
        }
      }

      @lines = @user_lines;
    }

    ##make sure the sections are set to display
    @lines = grep { $self->{'emr'}->get_nct_value( $_->{'nct'}, $self->get_sequence() ) } @lines;

    return unless @lines;

    my( $PREV, %typechrono, $PREVPART, $paragraph_write, $HDGDTE );
    my $PREVCHART     = -1;
    my $date_position = $self->show_date_index();  ##are we using sys_time or user_time?

    foreach my $line (@lines) {
      my %chart_types;
      @chart_types{map {substr($_->chart_writer(), 0, 1)} @{IBEX::EMR::Line->new($line)->data()}} = ();

      next
        if (
            ##Entries which are the actual instructions written to the chart should be skipped
            $line->{'nct'} == IBEX::EMR::NCT_INSTRUCTION() &&
            $line->{'section'} eq IBEX::EMR::SECT_INSTRUCTION() &&
            ($line->{'part'}   eq 'INSTRUCTIONS' || $line->{'part'} eq 'PROCEDURES AND TESTS')
           ) ||
           (
            ##Inactive Digital Signature entries should also get skipped
            $line->{'nct'} == IBEX::EMR::NCT_DIG_SIG() && $line->{'status'} eq IBEX::EMR::INACTIVE()
           ) ||
           (
            ##Chart entries which have all of their data stripped out (meta data only) should not display
            exists $chart_types{'m'} && keys %chart_types == 1
           );

      ##Keep a list of the users who made entries in the sections displaying,
      ## as well as the users who were involved with orders
      $self->{'shown_users'}{ $line->{'user'} } = 1;

      if ($line->{'nct'} == IBEX::EMR::NCT_MEDICATIONS()) {
        my ($med, $med_details) = split(/ : /, $line->{'part'}, 2);
        $med_details =~ s/^\s+//;
        if ($med_details =~ /\S/) {
          $line->{'part'} = $med;

          my $parsed_line = IBEX::EMR::Line->new($line);
          my $data_segments = $parsed_line->data();
          my $markup   = $data_segments->[0]->chart_writer();
          $markup = $markup || 'c';
          $data_segments->[0]->chart_writer($markup);
          my $data_val = $data_segments->[0]->value();
          $data_val = '<LF>' . $med_details . $data_val;
          $data_segments->[0]->value($data_val);
          $parsed_line->data($data_segments);

          $line->{'data'} = $parsed_line->emr_line()->{'data'};
        }
      }

      my $paragraph;
      if ( $self->{'emr'}->get_nct_value( $line->{'nct'}, 'forceparagraphprt' ) eq 'Y' ) {
        $paragraph = \$paragraph_write;
      }

      my $TYPE = $self->{'emr'}->get_nct_value( $line->{'nct'}, 'doctype' );
      my $chrono = exists $self->{'typechrono'}->{$TYPE};
      if ( $line->{'section'} ne $PREV) {
        $self->paragraph_write( \$paragraph_write );

        ##If we're in a new section, we need to find out if all of the entries happened at the same minute,
        ##  of if we need to put a timestamp on each line
        $HDGDTE = 1;
        my $check = substr( $line->{$date_position}, 0, 12 ) . $line->{'user'};
        $HDGDTE = !grep {
          $check ne ( substr( $_->{$date_position}, 0, 12 ) . $_->{'user'} )
            &&
          (
           $_->{'nct'} == $line->{'nct'} ||
           ( $line->{'section'} eq IBEX::EMR::SECT_ADMIN() &&
             $_->{'section'} eq $line->{'section'} )
          )
        } @lines;

        $self->section_header( $line->{'section'}, $PREV ? 1 : 0, $line->{'nct'}, $HDGDTE, $line );
        $PREVPART = '';
        $PREV     = $line->{'section'};
      }
      elsif ( $chrono && !exists $typechrono{$TYPE} ) {

        #document type should be handled chronologically(once), see Admin - Chart Type
        my $prev;
        my $heading_date = 0;
        my $check        = $line->{$date_position} . $line->{'user'} . $line->{'nct'};    #same time, same user, same chart

        if ( $check ne $prev ) {
          $heading_date = 1;
          $self->section_header( $line->{'section'}, 1, undef, $heading_date, $line );
          $PREVPART = '';
          $prev     = $check;
        }
        # chrono doctypes can not honor the paragraph print setting because we don't have the paragraph
        # print setting for each nct.num right here
        $self->format_chart_entry( $line, $line->{'part'}, undef, $heading_date );

        $typechrono{$TYPE} = 1;
      }

      # Admin and Forms should use the section entry (instead of part) so proper grouping is done
      my $PART;
      if ( $line->{'section'} eq IBEX::EMR::SECT_ADMIN() || $line->{'nct'} == IBEX::EMR::NCT_FORM() ) {
        $PART = $line->{'section'};
      }
      else {
        $PART = $line->{'part'};
      }

      #should we skip because we might be only working on one subsection at a time...
      #non-chronological sub sections should only process one sub-section at a time...
      #but... Maybe this sub-section is not even in the database and therefore should be allowed to continue
      #skip if working on one user at a time and aren't in a magic section
      #
      # The ADMIN sub-sections (ie Chart View, Digital Signature, etc.) are handled separately because
      # they are individually selectable and will be grouped under a single ADMIN section header when
      # no other sections fit between these sub-sections. If there are other sections to be output between
      # the separated ADMIN sub-sections, they are each output with their own ADMIN section header.
      if ( $PART eq IBEX::EMR::SECT_ADMIN() ) {
        next
          if ( $chrono ne 'Y' && $PART ne $line->{'part'} && $self->{'emr'}->{'nct'}->{ $line->{'nct'} }->{ $line->{'part'} } ) ||
             ( $user && !exists NO_TIMESTAMP()->{ $line->{'nct'} } && $line->{'user'} ne $user );
      } else {
        next
          if (( $chrono ne 'Y' &&
                $PART ne $line->{'part'} &&
                $self->{'emr'}->{'nct'}->{ $line->{'nct'} }->{ $line->{'section'} }->{ $line->{'part'} } ) ||
              ( $user &&
                !exists NO_TIMESTAMP()->{ $line->{'nct'} } &&
                ($line->{'user'} ne $user && $line->{'nct'} != IBEX::EMR::NCT_MED_SVC())));
      }

      #should we skip because we are only working on one user at a time...
      my $part_send = $line->{'part'};
      if ( $line->{'part'} eq $PREVPART &&
           $line->{'nct'} != IBEX::EMR::NCT_MED_SVC() &&
           $line->{'nct'} != IBEX::EMR::NCT_ORDERS() &&
           !$paragraph ) {
        $part_send = '  ';
      }

      ## We don't want the part title showing for entries that are from the same one,
      ## but we want to make sure that inactive entries are displaying
      $PREVPART = $line->{'status'} eq IBEX::EMR::INACTIVE() ? '' : $line->{'part'};
      $self->format_chart_entry( $line, $part_send, $paragraph, $HDGDTE );
    }

    $self->paragraph_write( \$paragraph_write ) if $paragraph_write;
    return;
}

## Method: format_chart_entry
##
## Purpose: Formats a single chart line to properly display
##
## Parameters: 0 - an IBEX::EMR chart line
##             1 - the title of the sub section ($PART)
##             2 - if doing paragraph print, a refernce to the string
##             3 - a boolean indicating the heading has the timestamp for the entries
##
## Returns: None
sub format_chart_entry {
  my $self = shift;
  my ( $rchartrow, $subsection_title, $rpara, $headingdte ) = @_;
  my $bold_val    = 0;
  my $line_length = 0;
  my $has_fixed   = 0;
  my $fixed_font  = 0;

  my $rdata_segments = IBEX::EMR::Line->new($rchartrow)->data();

  ## Orders display differently
  ## If one of the sections should display "No documented" (the empty_label), display that if the section is empty
  my $chart_row =
      $rchartrow->{ 'data' } !~ /\S/ && exists IBEX::EMR::NO_DOCUMENTED()->{ $rchartrow->{ 'nct' } }
    ? $rchartrow->{ 'empty_label' }
    : $rchartrow->{ 'nct' } == IBEX::EMR::NCT_KNOWN_ALLERGY()
    ? $rchartrow->{ 'data' }
    : $self->process_chart_markup( $rdata_segments );

  my ( $norm_markup, $small_markup, $italic_markup, $bold_markup );

  if ( $self->is_pcl() ) {
    $norm_markup   = IBEX::EMR::Print::Font_constants::NORM();
    $small_markup  = '';
    $italic_markup = IBEX::EMR::Print::Font_constants::BOLD();
    $bold_markup   = IBEX::EMR::Print::Font_constants::BOLD();
  }
  else {
    $norm_markup  = IBEX::EMR::Print::Font_constants::PS_NORM_MARKUP();
    $small_markup = IBEX::EMR::Print::Font_constants::PS_SMALL_MARKUP();
    $italic_markup = IBEX::EMR::Print::Font_constants::PS_ITALIC_MARKUP();
    $bold_markup = IBEX::EMR::Print::Font_constants::PS_BOLD_MARKUP();
  }

  #use fixed-width font
  if ( $chart_row =~ s/${\FIND_PRE}//gi && $self->is_postscript() ){
    $fixed_font  = 1;
    $has_fixed   = 1;
  }

  my $has_tables = ( index( $chart_row, '%TBL%' ) > -1 ) ? 1 : 0;
  my $paragraph =
    (    $has_fixed
      || $has_tables
      || $rchartrow->{ 'status' } eq IBEX::EMR::INACTIVE )
    ? undef
    : $rpara;

  my $PRT = IBEX::Escape::chart_unescape($subsection_title);

  # Add the 'follow up tag
  $PRT = ' : Follow Up '
    if $rchartrow->{ 'chart_xref' } =~ /\S/
      && $rchartrow->{ 'doc_id' } !~ /\S/
      && (!grep{$_->javascript() =~ /^VVE/} @{$rdata_segments})
      && $rchartrow->{ 'nct' } == IBEX::EMR::NCT_MED_SVC()
      && $PRT !~ /\(CANCELL?ED\)/
      && $PRT !~ /\(DELETED\)/;

  # sub section header
  $PRT .= ': ' if $PRT =~ /\S/ && $PRT !~ /:$/ && $chart_row;   #The subsections should have colons after them

  $PRT = $italic_markup . $PRT . $norm_markup if $PRT =~ /\S/;  #italic subsections

  my $should_have_audit = ( !$headingdte && $self->should_show_date() ) ? 1 : 0;

  #handle potential multi line entries
  if ($rchartrow->{'section'} eq IBEX::EMR::SECT_ADMIN() && !$chart_row) {
    $chart_row = $PRT;
    $PRT       = '';
  }
  elsif ( $has_tables ) {
    if ( $should_have_audit ) { #date/time and user always go on the beginning if tables (if turned on)
      $PRT .= $self->entry_audit_display( $rchartrow, $small_markup, $norm_markup );    #maybe add date/time person
      $should_have_audit = 0;
    }

    $self->add_line( $PRT, 0, 0, 0, 1 );    #force normal font
  }
  else {
    $chart_row = $PRT . $chart_row unless $chart_row =~ /^\Q$PRT/;
  }

  #date/time/user on end of line (if on and not table)
  if ( $should_have_audit ) {
    if ( $rchartrow->{ 'chart_xref' } or $rchartrow->{ 'nct' } != IBEX::EMR::NCT_MED_SVC ) {
      $chart_row .= $self->entry_audit_display( $rchartrow, $small_markup, $norm_markup );
    }
  }

  my $pad;
  my @multi_line_rows = split( /<LF>/, $chart_row );

  foreach my $arow ( @multi_line_rows ) {
    $arow = IBEX::Escape::strip_invalid_characters($arow, 1);
    $arow =~ s/<b>/$bold_markup/ig;
    $arow =~ s/<\/b>/$norm_markup/ig;

    if ( $has_tables && index( $arow, '%TBL%' ) > -1 ) {
      $self->add_line( $arow, $bold_val, 0, 0, $fixed_font, 0, 1 );
    }
    else {
      my $tmp = $pad . $self->get_margin_indent(LEFT_MARGIN()) . $arow;
      $pad = '  ';

      if ( $paragraph ) {
        $$paragraph .= ' ' if $$paragraph;
        $$paragraph .= $tmp;
      }
      else {
        $self->overflow( $tmp, $rchartrow->{ 'status' },
                         $bold_val, $line_length );
      }
    }
  }

  return;
}

## Method: format_date
##
## Purpose: Formats a time/date stamp
##
## Parameters: 0 - the date which should be formatted
##             1 - optional flag to force the display of a full timestamp
##
## Returns: If the passed-in date is the same as the patient's triage,
##          a time stamp, otherwise a time/date stamp.  A full time/date
##          stamp is always returned for the triage date.
sub format_date {
  my $self = shift;
  my $timestamp = shift;
  my $force_full = shift;

  return unless $timestamp;

  my $ibex = $self->get_patient_field( 'ibex' );
  return ( $timestamp eq $ibex
           || substr( $timestamp, 0, 8 ) ne substr( $ibex, 0, 8 )
           || $force_full )
    ? IBEX::Time::date2str( $timestamp )
    : IBEX::Time::short_time( $timestamp );
}

## Method: get_font_obj
##
## Purpose: Get the current font constants object (from IBEX::EMR::Print::Font_constants::set_postscript_fonts)
##
## Parameters: None
##
## Returns: the current font constants object
sub get_font_obj {
  return $_[0]->{ 'font_obj' };
}

## Method: get_headerfooter_exclude
##
## Purpose: Get the flag indicating whether headers and footers should be excluded or not
##
## Parameters: None
##
## Returns: The flag indicating whether headers and footers should be excluded or not
sub get_headerfooter_exclude {
  return $_[0]->{ 'footer_exclude' };
}

## Method: get_images
##
## Purpose: Get the patient's images
##
## Parameters: None
##
## Returns: An array reference of the patient's images
sub get_images {
  my $self = shift;
  return $self->get_patient_field( 'images' );
}

## Method: get_left_indent
##
## Purpose: Get the number of spaces the left side should be indented
##
## Parameters: None
##
## Returns: The number of spaces the left side should be indented
sub get_left_indent {
  my $self = shift;
  return $self->{ 'left_indent' };
}

## Method: get_line_length
##
## Purpose: Get the length a line should be in the current chart display
##
## Parameters: None
##
## Returns: The length a line should be in the current chart display
sub get_line_length {
  my $self = shift;
  return $self->{ 'line_length' };
}

## Method: get_lines
##
## Purpose: Get the IBEX::EMR lines which have entries
##
## Parameters: None
##
## Returns: An array of IBEX::EMR lines
sub get_lines {
  my $self = shift;
  return grep { defined $_ && defined $_->{'data'} } @{ $self->{ 'prts' } };
}

## Method: get_margin_indent
##
## Purpose: Get the indentation for margins
##
## Parameters: 0 - the side whose margins are wanted
##
## Returns: The indentation for margins for the chosen side
sub get_margin_indent {
  my $self  = shift;
  my $value = shift;

  return ' ' x $self->get_max_margins( $value );
}

## Method: get_max_margins
##
## Purpose: Get one or all of the max margins
##
## Parameters: 0 (optional) - the side whose margin is wanted
##
## Returns: The margins of the sent-in side, if not wanting an array, otherwise
##            an array of all margins
sub get_max_margins {
  my ($self, $value) = @_;

  return
    wantarray
    ? @{$self->{'margins'}}{@{MARGIN_ORDER()}}
    : $self->{'margins'}{$value};
}

## Method: get_org
##
## Purpose: Get either one org value, or a hash refence to org
##
## Parameters: 0 (optional) - a org column whose value is wanted
##
## Returns: If wanting one column's value, returns the org's value for the column,
##            otherwise returns a hash refernce with the org settings
sub get_org {
  my $self  = shift;
  my $value = shift;

  return
    defined $value ? $self->{ 'org' }->{ $value } : $self->{ 'org' };
}

## Method: get_output_type
##
## Purpose: Get the output type of the current chart view
##
## Parameters: None
##
## Returns: the chart display's output type
sub get_output_type {
  return $_[0]->{ 'output_type' };
}

## Method: get_page_number
##
## Purpose: Get the number of pages of the current chart view
##
## Parameters: None
##
## Returns: The number of pages of the current chart view
sub get_page_number {
  return $_[0]->{ 'pages' };
}

## Method: get_patient_field
##
## Purpose: Get a specific value from the patient hash
##
## Parameters: 0 - The field which should be used as a key for the patient hash
##
## Returns: the value of the patient hash which corresponds to the passed-in key
sub get_patient_field {
  my $self = shift;
  return $self->{ 'pat' }->{ $_[0] };
}

## Method: get_postscript_position
##
## Purpose: Get the position the postscript file should "move to"
##
## Parameters: None
##
## Returns: The position the postscript file should "move to"
sub get_postscript_position {
  return $_[0]->{ 'pslines' };
}

## Method: get_sequence
##
## Purpose: Get the nct column or chronological type which should be used for sequencing current chart view
##
## Parameters: None
##
## Returns: The nct column or chronological type which should be used for sequencing current chart view
sub get_sequence {
  my $self = shift;
  return $self->{ 'sequence' };
}

## Method: get_setting
##
## Purpose: Get a flag for a particular print setting
##
## Parameters: 0 - the print setting whose status is wanted
##
## Returns: a boolean indicating whether the print setting is on or not
sub get_setting {
  my $self          = shift;
  my $setting_index = $_[0];
  return NO
    if $setting_index eq IBEX::EMR::Print::SHOW_DELETED
      && !$self->is_postscript()
  ;    #show deletes needs to be turned off if not postscript output

  if ( exists $self->{ 'output_settings' }->{ $setting_index } ) {
    return $self->{ 'print_settings' }->get_print_setting(
                     $self->{ 'output_settings' }->{ $setting_index } );
  }
  return;
}

## Method: get_title
##
## Purpose: Get the title of the current chart view
##
## Parameters: None
##
## Returns: The chart view's title
sub get_title {
  return $_[0]->{ 'title' };
}

## Method: get_triage_order
##
## Purpose: Get the triage order sheet text
##
## Parameters: None
##
## Returns: A string with the triage order sheet properly indented
sub get_triage_order {
  my $self = shift;

  my $triage_order;
  open my $fh,
      $self->{ 'org' }->{ 'root' } . 'inc'
    . $IBEX::DIR
    . $self->{ 'site' }
    . $IBEX::DIR
    . 'triageorder.txt';
  while ( <$fh> ) {
    $triage_order .= $self->get_margin_indent(LEFT_MARGIN()) . $_;
  }
  close $fh;
  $triage_order .= "\n" if $triage_order;
  return $triage_order;
}

## Method: get_user_key
##
## Purpose: Get a string which is the list of users to initials
##
## Parameters: None
##
## Returns: a array of strings, which is the list of initials=user
sub get_user_key {
  my $self = shift;
  my @inits_to_names;
  foreach my $user_num (
    sort {
      lc( $self->{ 'users' }->{ $a }->{ 'init' } ) cmp
        lc( $self->{ 'users' }->{ $b }->{ 'init' } )
    } keys %{ $self->{ 'shown_users' } }
    )
  {
    next
      unless $user_num
        && $self->{ 'users' }->{ $user_num }->{ 'init' };
    push @inits_to_names,
      $self->{ 'users' }->{ $user_num }->{ 'init' } . '='
      . $self->{ 'users' }->{ $user_num }->{ 'name' };
  }
  return @inits_to_names;
}

## Method: increment_pages
##
## Purpose: Increment the current chart view's pages
##
## Parameters: None
##
## Returns: The new number of pages for the chart view
sub increment_pages {
  $_[0]->{ 'pages' }++;
  return $_[0]->{ 'pages' };
}

## Method: init_time_stamp
##
## Purpose: Create a time/date stamp with the user's initials
##
## Parameters: 0 - The time/date a chart entry was made
##             1 - The user who made a chart entry
##             2 - The time/date a chart entry was inactivated
##             3 - The user who inactivated the chart entry
##
## Returns: The time stamp entry with the users' initials
sub init_time_stamp {
  my $self = shift;
  my ( $date, $chart_line ) = @_;

  $chart_line ||= {};
  my ($user, $inactive_time, $inactive_user) =
    @{$chart_line}{'user','inactive_time','inactive_user'};

  my $force_full;
  my $triage_day_ts = $self->{'org_opts'}->get_option( IBEX::OrgOptions::TRIAGE_DAY_TIMESTAMP() );
  if (($triage_day_ts eq IBEX::OrgOptions::TIMESTAMP_ALWAYS()) ||
      ($triage_day_ts eq IBEX::OrgOptions::TIMESTAMP_SIGNATURE_ONLY() &&
       $chart_line->{'nct'} eq IBEX::EMR::NCT_DIG_SIG())) {
    $force_full = 1;
  }

  my $user_init =
    $user > 0
    ? ' ' . $self->{ 'users' }->{ $user }->{ 'init' }
    : '';

  ##inactive_user and inactive_date entries are made when deleting meds,
  ## and possibly in old 3.x charts, before the NCT -1 was appended
  my $inactive_info;
  if ( $inactive_time ) {
  	my $str = ' Updated: ';
  	$str = ' Ownership taken: ' if ($self->{'users'}->{$inactive_user}->{'type'} eq 'D' &&
  	                                  $self->{'users'}->{$user}->{'scribe_perm'} &&
  	                                  $inactive_user ne $user);
    $inactive_info = $str . $self->format_date( $inactive_time, $force_full );
    $inactive_info .= ' ' . $self->{ 'users' }->{ $inactive_user }->{ 'init' } if $inactive_user;
  } elsif ($inactive_user) {
  	$inactive_info .= '/' . $self->{ 'users' }->{ $inactive_user }->{ 'init' }
  }
  return $self->format_date( $date, $force_full ) . $user_init . $inactive_info;
}

## Method: is_pcl
##
## Purpose: Determine if the output should be in PCL
##
## Parameters: None
##
## Returns: A boolean indicating whether the chart format will be in PCL or not
sub is_pcl {
  return $_[0]->{ 'format_type' } eq 'C';
}

## Method: is_postscript
##
## Purpose: Determine if the output should be in postscript
##
## Parameters: None
##
## Returns: A boolean indicating whether the chart format will be in postscript or not
sub is_postscript {
  return $_[0]->{ 'format_type' } eq 'P';
}

## Method: is_selected
##
## Purpose: Determine if a particular print setting is selected
##
## Parameters: 0 - the print setting whose status is wanted
##
## Returns: A boolean indicating the status of the print setting
sub is_selected {
  my $self  = shift;
  my $index = shift;
  return $self->{'print_settings'}->is_selected($self->{'output_settings'}->{$index});
}

## Method: line_count
##
## Purpose: Find out the number of lines in the output
##
## Parameters: None
##
## Returns: The number of lines in the current view's output
sub line_count {
  return scalar( @{ $_[0]->{ 'prts' } } );
}

## Method: load_nct
##
## Purpose: Loads the object's nct values needed for the EMR
##
## Parameters: 0 - the site's nctcs
##             1+ - extra columns which should get loaded from nct
##
## Returns: None
sub load_nct {
  my $self = shift;
  $self->{ 'emr' }->load_nct( @_ );
  return;
}

## Method: make_table
##
## Purpose: Takes a chart entry's data and ensures the table markup
##          is properly written
##
## Parameters: An IBEX::EMR chart line's data
##
## Returns: An array with the different entries from the line's data section,
##          with proper markup
sub make_table {
  my @pairs = @{$_[0]};
  my $doing_row = 0;
  my @out;

  foreach (@pairs) {
    my $type = substr($_->chart_writer(), 0, 1);
    if ( $type eq 'G' ) {
      $doing_row = 0;
      push @out, $_;
    }
    elsif ( $type eq 'g' ) {
      $doing_row = 1;
      push @out, $_;
    }
    else {
      push @out, $_ unless $doing_row;
    }
  }

  #catch in case the table pairs do not contain an ending ^G= like they are supposed to (works around lab result posting bug).
  # This does NOT work when mixing table items and non-table items on the same nct row.
  if ($doing_row) {
    push @out, IBEX::EMR::Line::DataSegment->new({'chart_writer' => 'G',
                                                  'value'        => '',
                                                 });
  }
  return @out;
}

## Method: mark_triageheader_complete
##
## Purpose: Change the flag to indicate the triage header has already displayed
##
## Parameters: None
##
## Returns: None
sub mark_triageheader_complete {
  $_[0]->{ 'triageheader' } = 0;
  return;
}

## Method: mark_triageheader_incomplete
##
## Purpose: Change the flag to indicate the triage header has not displayed
##
## Parameters: None
##
## Returns: None
sub mark_triageheader_incomplete {
  $_[0]->{ 'triageheader' } = 1;
  return;
}

## Method: overflow
##
## Purpose: Takes a chart line which has too much data to display on a single line on the printout
##          and adds wrapping so the chart line will appear on multiple printout lines
##
## Parameters: 0 - an IBEX::EMR lines data, after chart markup has been accounted for
##             1 - the status (active or inactive) of the line
##             2 - a boolean indicating the line should be bold
##             3 - the length the line should be before wrapping is applied
##
## Returns: None
sub overflow {
  my $self = shift;
  my ( $linedata, $line_status, $bold, $line_length, $do_not_add_line ) = @_;
  my $RX;

  my $wrap_indent = $self->get_margin_indent(LEFT_MARGIN()) . ( ' ' x $self->get_left_indent() );
  my $TVX = $line_length || $self->get_line_length() || 76;    #initial line length to wrap by

  my $indent = '';
  my $is_postscript = $self->is_postscript();
  my @return_lines;
  foreach my $line ( split ( "\n", $linedata ) ) {
    while ( length( $line ) > 0 ) {
      my $max_length = my $wrap_position = $TVX - length $indent;

      if ( $is_postscript ) {
        # Proportional font:
        # If the check is over the whole line, chars that would never be part of the line affect the adjustment
        # so only check against the max length of the printable line.
        # The initial max line length is based on all characters being thin.
        $max_length = length $line if length $line < $TVX;
        while ( 1 ) {
          my $check = substr $line, 0, $max_length;
          # Find the count of caharacters that are larger than tnin chars based on type
          my $huge   = $check =~ tr/CDGMOQW@_//;
          my $big    = $check =~ tr/ABEFHJKLNPRSTUVXYZ\-+~&<>?\*//;
          my $medium = $check =~ tr/abcdeghkmnopqrsuvwxyz234567890#$%\(\)//;
          my $small  = $max_length - ( $huge + $big + $medium );
          # Determine how many thin characters would overflow
          my $adjust = int ( $small + ( $huge * 3.45 ) + ( $big * 2.60 ) + ( $medium * 2.20 ) ) - $TVX;
          # Accept the line if it will fit
          last if $adjust < 0;
          # reduce the length of the line by the number of thin characters that are too big.
          $max_length--;
        }
      }

      $wrap_position = rindex( $line, ' ', $max_length ) if length $line > $max_length;
      $wrap_position = $max_length if ( $wrap_position < 1 );  #in case there is no space in the line, break line here

      my $line_sub = substr( $line, 0, $wrap_position );
      if ($do_not_add_line) {
        push(@return_lines, $indent . $line_sub);
      } else {
        $self->add_line( $indent . $line_sub, $bold, ( $line_status eq IBEX::EMR::INACTIVE ) );
      }

      $line = substr( $line, $wrap_position );
      $line =~ s/^\s+//;
      $indent = '  ' . $wrap_indent;
    }
  }

  return $do_not_add_line ? (join("\n", @return_lines)) : undef;
}

## Method: paragraph_write
##
## Purpose: Writes a chart section in paragraph print (all entries for
##          the section are grouped together, instead of being on separate lines
##
## Parameters: 0 - reference to string to build
##
## Returns: None
sub paragraph_write {
  my $self = shift;
  return unless $_[0];
  $self->overflow( ${ $_[0] }, undef, 0, 0, 0 );
  ${ $_[0] } = '';
  return;
}

## Method: pcl_eop
##
## Purpose: Print the PCL text which is needed at the end of each page
##
## Parameters: None
##
## Returns: None
sub pcl_eop {
  my $self = shift;

  return if $self->get_headerfooter_exclude();

  my $fl     = $self->get_patient_field( 'patient_footer_line' );
  my $NAME   = ( ' ' x ( ( 80 - length( $fl ) ) / 2 ) ) . $fl;
  my $PCLBOX = 280 - ( $self->{ 'margins' }{BOTTOM_MARGIN()} * 5 );
  my $PAGES  = $self->increment_pages();
  my $PREP   = IBEX::EMR::Print::get_orig_prep();
  $PREP .= ' ' x ( 66 - length( $PREP ) ) . 'Page: ';

  my $fh = $self->{ 'file_handle' };
  print $fh IBEX::EMR::Print::Font_constants::ESC(), '*p1x', $PCLBOX,
    '5Y',
    IBEX::EMR::Print::Font_constants::ESC(), '*c2400A',
    IBEX::EMR::Print::Font_constants::ESC(),
    '*c150B', IBEX::EMR::Print::Font_constants::ESC(), '*c15G',
    IBEX::EMR::Print::Font_constants::ESC(), '*c2P',
    "\n", IBEX::EMR::Print::Font_constants::BOLD(), $NAME,
    "\n", $PREP, $PAGES, ' of ', $self->{ '_totpages' },
    "\n", ' ', IBEX::EMR::Print::get_page_footer(),
    IBEX::EMR::Print::Font_constants::NORM(),
    IBEX::EMR::Print::Font_constants::FF();

  return;
}

## Method: pcl_print
##
## Purpose: Prints the chart display to a file in PCL
##
## Parameters: None
##
## Returns: None
sub pcl_print {
  my $self = shift;
  my $fh   = $self->{ 'file_handle' };
  my $top_margin = $self->{ 'margins' }{TOP_MARGIN()} == 0 ? "\n" : "\n" x int( $self->{ 'margins' }{TOP_MARGIN()} );

  my @pcl_lines;
  foreach my $aline ( $self->get_lines() ) {
    next unless $aline->{ 'data' };
    foreach my $data ( split ( "\n", $aline->{ 'data' } ) ) {
      push @pcl_lines, $data."\n";
    }
  }
  print $fh IBEX::Print::text2pcl(
    \@pcl_lines,
    $self->get_patient_field( 'patient_footer_line' ),
    IBEX::EMR::Print::get_orig_prep(),
    IBEX::EMR::Print::get_page_footer(),
    $self->{ 'org' }->{ 'name' },
    $self->get_title(),
    {
      'top_margin'    => int $self->{ 'margins' }{TOP_MARGIN()} + 1,
      'bottom_margin' => int $self->{ 'margins' }{BOTTOM_MARGIN()},
      'left_margin'   => int $self->{ 'margins' }{LEFT_MARGIN()},
      'right_margin'  => int $self->{ 'margins' }{RIGHT_MARGIN()},
      'page_counts'   => 1,
      'no_header'     => $self->get_headerfooter_exclude(),
    },
  );


  if ( $self->should_print_med_rec() ) {
    my $patient = $self->{ 'pat' };
    my $medrecprint =
      IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(
        $self->{ 'site' },
        $patient,
        $self->{ 'org' },
        $self->{ 'user' },
        $self->{ 'emr' }->get_emr_lines(),
      );

    print $fh IBEX::Print::text2pcl(
                      $medrecprint,
                      $self->get_patient_field( 'patient_footer_line' ),
                      IBEX::EMR::Print::get_orig_prep(),
                      IBEX::EMR::Print::get_page_footer(),
                      $self->{ 'org' }->{ 'name' },
                      IBEX::EMR::Print::MED_RECON_TXT()
    );
  }

  if ( $self->{'org_opts'}->get_option( IBEX::OrgOptions::PRINT_TRIAGE_ORD() ) eq IBEX::OrgOptions::YES() ) {
    my $triage_order = $self->get_triage_order();
    if ( $triage_order =~ /\S/ ) {
      require IBEX::PatientSummary;
      my @order_print = (
        ' ' x 34 . IBEX::EMR::Print::Font_constants::ESC() . '<CENTER><B>ORDER SHEET</B>',
        ' ',
        ( grep { $_ =~ /\S/ } IBEX::PatientSummary::patient_summary_header( $self->{ 'pat' }, $self->{ 'org' } ) ),
        ' ',
        $self->get_triage_order(),
      );
      print $fh IBEX::Print::text2pcl(
        \@order_print,
        $self->get_patient_field( 'patient_footer_line' ),
        IBEX::EMR::Print::get_orig_prep(),
        IBEX::EMR::Print::get_page_footer(),
        uc( $self->{'org'}->{'name'}),
        $self->get_title(),
        {
          'top_margin'    => int $self->{ 'margins' }{TOP_MARGIN()} + 1,
          'bottom_margin' => int $self->{ 'margins' }{BOTTOM_MARGIN()},
          'left_margin'   => int $self->{ 'margins' }{LEFT_MARGIN()},
          'right_margin'  => int $self->{ 'margins' }{RIGHT_MARGIN()},
          'page_counts'   => 1,
          'no_header'     => $self->get_headerfooter_exclude(),
        },
      );
    }
  }

  return;
}

## Method: prepare_chart
##
## Purpose: Prepares the chart to be displayed, by setting up the margins
##          and formatting the entries to be grouped by user or to follow
##          the nct sequence
##
## Parameters: None
##
## Returns: None
sub prepare_chart {
    my $self = shift;

    my $line_length = $self->get_line_length();

    my( $over_length, $left_indent );
    if ( $self->get_output_type() eq 'X' ) {    ##faxing
        if ( $self->{'org'}->{'gotfax'} eq 'E' ) {
            $over_length = IBEX::EMR::Print::Font_constants::PCL_LINE_LENGTH();
            $left_indent = 2;
        }
        else {
            $over_length = $line_length ||
              IBEX::EMR::Print::Font_constants::PS_LINE_LENGTH();
            $left_indent = 4;
        }
        my( undef, undef, $left_charts, $right_chars ) = $self->get_max_margins();
        $over_length -= ( $left_charts + $right_chars );
    }
    elsif ( $self->get_output_type() eq 'B' ) {    ##either printing or interface
        my( undef, undef, $left_charts, $right_chars ) = $self->get_max_margins();
        $left_indent = 4;
        $over_length = $line_length ||
          ( $self->is_postscript() ? IBEX::EMR::Print::Font_constants::PS_LINE_LENGTH() : IBEX::EMR::Print::Font_constants::PCL_LINE_LENGTH() );
        $over_length -= ( $left_charts + $right_chars );
    }
    $self->set_line_length($over_length);
    $self->set_left_indent($left_indent);

    if ( $self->is_selected( IBEX::EMR::Print::GROUP_BY_USER() ) ) {
        ##Get the users who made entries, but make sure to strip out the ones which aren't associated with a user
        foreach my $user (
                           (
                              grep { $_ != 0 }
                              sort { lc( $self->{'users'}->{$a}->{'name'} ) cmp lc( $self->{'users'}->{$b}->{'name'} ) } @{ $self->{'fileusers'} }
                           ),
                           OTHER_USER_NUM
          ) {    ##end with the 'Other' user
            my $ub       = $self->line_count();
            my $userline = 'Entered By: ' . uc( $self->{'users'}->{$user}->{'name'} );
            if ( $self->is_pcl() ) {
                my $len = 74;
                my $half = int( ( $len - length($userline) ) / 2 );
                $userline =
                  ( '*' x $half ) . IBEX::EMR::Print::Font_constants::BOLD() . $userline . IBEX::EMR::Print::Font_constants::NORM() . ( '*' x $half );
            }

            #reserve space for user line entry
            $self->add_line('');
            $self->add_line('');

            my $check = $self->line_count();

            $self->format_chart($user);
            if ( $check < $self->line_count() ) {    #user has data that will display. Filling in user line;
                $self->set_line( $ub, '' );
                $self->set_line( $ub + 1, $userline, 0, 0, 1, 0, 1 );
            }
        }
    }
    else {
        $self->format_chart();                       ##We are doing a regular print, without Group by User, so format each entry
    }

    return;
}

## Method: prepend_line
##
## Purpose: Prepends a new line to the beginning of the chart display
##
## Parameters: 0 - a boolean indicating a new line should be appended
##             1 - a line position which should be replaced
##             2 - The string representing the new line
##             3 - a boolean indicating the line should be bold
##             4 - a boolean indicating the line should be shaded
##             5 - a boolean indicating the line is a section header
##             6 - a boolean indicating the line should be not escape the values
##
## Returns: None
sub prepend_line {
  my $self = shift;
  $self->_add_line( 0, 0, @_ );
  return;
}

## Method: print_chart
##
## Purpose: Actually prints the chart!
##
## Parameters: 0 - the printer which is getting the output
##             1 - a hash reference with additional options set
##               - print_preview - indicates a print preview is being performed
##               - next          - the next page to redirect to when the print is done
##               - site          - use a different site for the images
##               - interface     - the print job is done by an interface
##               - postscript    - force a postscript print for the flowsheet
## Returns: None
sub print_chart {
  my $self = shift;
  my ( $printer, $opts_hash ) = @_;

  $self->add_user_key();
  if (
       $opts_hash->{ 'print_preview' } == -1 ||
       ( $opts_hash->{ 'next' } ne IBEX::EMR::Print::POST_TRIAGE() && $opts_hash->{ 'next' } != -1 )
     ) {
    if ( $self->should_print_images() && !$opts_hash->{ 'print_preview' } &&
         $self->is_postscript() &&
         $self->{'org_opts'}->get_option( IBEX::OrgOptions::PRINT_QUEUE() ) eq IBEX::OrgOptions::YES() ) {    #print images if print queue
      my @scandir = ( $self->{ 'org' }->{ 'scanroot' } );
      my $site = $opts_hash->{ 'site' } || $self->{ 'site' };

      #media locations
      my $sql = 'SELECT name FROM idx WHERE type = ? AND status = ? AND site = ?';
      while ( my $res = $self->{ 'idb' }->select_rows( $sql, 'AL', 'A', $site ) ) {
        push @scandir, $res->{ 'name' };
      }

      require 'lib31.ibx';
      my $outfile = $self->{ 'org' }->{ 'root' } . 'temp' . $IBEX::DIR . $self->{ 'user' }->{ 'num' } . $self->get_patient_field( 'ibex' ) . '.scan';

      if ( IBEX::IMAGES::print_images( $outfile, $self->{ 'pat' }, $self->get_images(), \@scandir, $self->{ 'org' }->{ 'opts' }) ) {
        IBEX::Print::make_print( $printer, $outfile, 1 );
      }

      unlink $outfile;
    }

    #print flowsheet
    #only do this when not running from the command line
    if (
         $self->get_output_type() eq 'B' &&
         (
           ( $self->{ 'print_settings' }->is_selected( IBEX::Print_settings::PRINT1_FLOWSHEET ) && !$opts_hash->{ 'interface' } ) ||
           ( $opts_hash->{ 'interface' } && $opts_hash->{ 'postscript' } && !$opts_hash->{'no_flowsheet'} )
         )
       ) {
      my $file_handle = $self->{'file_handle'};
      require IBEX::Flowsheet;
      IBEX::Flowsheet::flowsheet(
                                  $self->{ 'pat' },
                                  $self->{ 'org' },
                                  $file_handle,
                                  $self->{ 'user' }->{ 'init' },
                                  0,
                                  $self->{ 'format_type' }
                                );
    }
  }

  #### setting to exclude header and footer #####
  $self->set_headerfooter_exclude( $opts_hash->{ 'interface' } && $self->is_selected( IBEX::EMR::Print::EXCLUDE_HDR_FTR ) );

  if ( $self->is_postscript() ) {
    $self->ps_print();
    $self->add_summary_of_care() if $self->is_selected(IBEX::EMR::Print::SUMMARY_OF_CARE());
  }
  else {
    $self->pcl_print();
  }
  return;
}

## Method: process_chart_markup
##
## Purpose: Process the chart markup (^letter) in a chart line's data
##
## Parameters: None
##
## Returns: A string with the chart line's data properly formatted for display
sub process_chart_markup {
  my $self  = shift;
  my $PAIRS = $_[0];

  return unless @{$PAIRS};

  my $NORM = quotemeta( IBEX::EMR::Print::Font_constants::NORM() );
  my $PSNORM = quotemeta( IBEX::EMR::Print::Font_constants::PS_NORM_MARKUP() );

  my ($currentpre, $chartrow, $PSTBL, @pstbl, $pstb);

  my $is_postscript = $self->is_postscript();
  my $is_pcl = $self->is_pcl();
  my ( @DROPCTR, @DROPMX );
  my $ECPREV;

  my @PRS = $is_postscript && (grep {$_->chart_writer() =~ /^G/} @{$PAIRS}) ? make_table( $PAIRS ) : @{$PAIRS};

  #skip those chart entries which only have a ^H in them
  return if scalar @PRS == 1 && substr( $PRS[0]->chart_writer(), 0, 1 ) eq 'H';
  my $inactive = 0; ## need to set it to zero
  my $alt_pipe = chr(166); ## substitute '|'(pipe) with '¦' so not to break the table on print outs
  foreach my $chart_info ( @PRS ) {
    next unless ref $chart_info eq 'IBEX::EMR::Line::DataSegment';

    my $VAL = $chart_info->value();
    $VAL =~ s/\|/$alt_pipe/g;

    my $PC = substr($chart_info->chart_writer(), 0, 1);
    my $EC = substr($chart_info->chart_writer(), 1);
    my $POSITIVE = $chart_info->abnormal();

    my $found_new = $self->{'emr'}->remove_repeating_phrases($VAL);
    if ($found_new && substr($chartrow, -2) eq ', ') {
      substr $chartrow, -2, 2, '. ';
    }

    if ( $EC eq $ECPREV ) {
      $EC = '';
    }
    else {
      $ECPREV = $EC;
    }

    if ( $PC eq 'U' && $VAL ne '' ) {
      $POSITIVE = 'U';
      $PC       = 'C';
    }
    elsif ( $PC eq 'u' && $VAL ne '' ) {
      $POSITIVE = 'U';
      $PC       = 'c';
    }

    if ( $is_postscript ) {
      if ( $PC eq 'G' ) {
        $PSTBL = '%TBL%SS%<LF>' unless $PSTBL;

        if ( @pstbl ) {
          my $bold = ( $pstb ) ? '1' : '0';
          $PSTBL .= '%TBL%R' . $bold . $inactive . '%';
          $PSTBL .= join( '|', @pstbl );
          $PSTBL .= '<LF>';
        }
        $inactive = 0; ## reset to zero

        @pstbl = ();
        $pstb  = $EC;
      }

      if ( $PC eq 'g' ) {
        if ( $POSITIVE eq 'I' ) {
          $inactive = 1;
        }

        push @pstbl, $VAL;
      }
    }

    if ( $POSITIVE eq 'I' && $is_pcl ) {
      next;
    }

    my ($POSLT, $POSRT);
    if ( $POSITIVE eq 'U' ) {
      if ( $self->is_selected( IBEX::EMR::Print::BOLD ) ) {
        if ( $is_pcl ) {
          $POSLT = IBEX::EMR::Print::Font_constants::BOLD();
          $POSRT = IBEX::EMR::Print::Font_constants::NORM();
        }
        elsif ( $is_postscript ) {
          $POSLT = IBEX::EMR::Print::Font_constants::PS_BOLD_MARKUP();
          $POSRT = IBEX::EMR::Print::Font_constants::PS_NORM_MARKUP();
        }
      }
    }

    my $VL = ( $VAL =~ /\n$/ ) ? '' : ', ';
    $VAL = $POSLT . $VAL . $POSRT;
    if ( $PC eq 'D' || $PC eq 'd' || $PC eq 'N' || $PC eq 'n' ) {
      if ( ref $VAL eq ref {} ) {
        $VAL = $VAL->{'value'};
      }

      $chartrow .= IBEX::Escape::chart_unescape($VAL) . $VL;
      next;
    }
    elsif (
         $VAL =~ /\S/
         && (    $PC eq 'Y'
              || $PC eq 'C'
              || $PC eq 'c'
              || $PC eq 'S'
              || $PC eq 's'
              || $PC eq 'E')
       )
    {
      $chartrow .= IBEX::Escape::chart_unescape($EC . ' ' . $VAL) . $VL;
      next;
    }
    elsif ( $PC eq 'h' && $VAL =~ /\S/ ) {
      $currentpre = $VAL;   #tag to allow prepending of text onto ^H row
    }
  }

  $self->{'emr'}->reset_phrase_count();

  $PSTBL .= '%TBL%EE%<LF>' if $PSTBL;
  $chartrow = substr( $chartrow, 0, -2 ) if substr( $chartrow, -2 ) eq ', ';

  if ( $chartrow !~ /\.(?:$NORM|$PSNORM)?$/ && $chartrow =~ /[a-zA-Z0-9]/ ) {
    $chartrow .= '.';
  }

  if ( $currentpre ) {
    $chartrow = $currentpre . ' ' . $chartrow;
  }

  $chartrow =~ tr/ //s unless $chartrow =~ /${\FIND_PRE}/gi;    #should be treated as fixed width

  return $PSTBL . $chartrow;
}

## Method: ps_eop
##
## Purpose: When a postscript print needs to go to the next page, the
##          number of pages needs to be incremented and a postscript
##          footer needs to be added to the printout
##
## Parameters: None
##
## Returns:
sub ps_eop {
  my $self  = shift;
  my $PAGES = $self->increment_pages();
  my $fo    = $self->get_font_obj();
  my $OUT;

  if ( !$self->get_headerfooter_exclude() ) {

    # Draw the rectangle to contain the footer
    my $RECTSTART = 20;
    my $RECTHEIGHT = $self->{ 'org' }->{ 'psheading' } ? 30 : 40;
    my $left_start = 40;
    my $box_width  = 520;
    $OUT .=
        '0.0 setgray 1 setlinewidth' . "\n"
      . $left_start . ' ' . $RECTSTART . ' moveto' . "\n"
      . '0 ' . $RECTHEIGHT . ' rlineto stroke ' . "\n"
      . $left_start . ' ' . ( $RECTSTART + $RECTHEIGHT ) . ' moveto' . "\n"
      . $box_width . ' 0 rlineto stroke ' . "\n"
      . ( $left_start + $box_width ) . ' ' . ( $RECTSTART + $RECTHEIGHT ) . ' moveto' . "\n"
      . '0 ' . ( $RECTHEIGHT * -1 ) . ' rlineto stroke ' . "\n"
      . ( $left_start + $box_width ) . ' ' . $RECTSTART . ' moveto' . "\n"
      . ( $box_width * -1 )  . ' 0 rlineto stroke' . "\n"
      . '1 setlinewidth' . "\n"
      . $fo->ps_font( 8 ) . "\n"
      . "%rectstart\n";

    my $page_footer = IBEX::EMR::Print::get_page_footer();
    if ( IBEX::PostScript::Grid::char_length($page_footer, 8) > $box_width ) {
      # adjust the text in the box when the footer line must split
      $RECTSTART += 3;
    }

    # Output the Patient info when the site setting places it in the footer
    if ( !$self->{ 'org' }->{ 'psheading' } ) {
      my $pfl = $self->get_patient_field( 'patient_footer_line' );
      my $width = IBEX::PostScript::Grid::char_length($pfl, 8);
      $OUT .=
          ( 299 - ( $width / 2 ) ) . ' ' . ( $RECTSTART + 28 ) . ' moveto' . "\n"
        . '(' . IBEX::EMR::Print::Font_constants::escape_ps( $pfl ) . ') show' . "\n";
    }

    # output the prep info and the page info on the same line
    my $prep_info = IBEX::EMR::Print::get_orig_prep();
    my $page_text = 'Page: ' . $PAGES . ' of ~TOTPAGES~';    #localization problem
    $OUT .=
        '70 ' . ( $RECTSTART + 18 ) . ' moveto' . "\n"
      . '(' . IBEX::EMR::Print::Font_constants::escape_ps( $prep_info ) . ') show' . "\n"
      . '490 ' . ( $RECTSTART + 18 ) . ' moveto' . "\n"
      . '(' . IBEX::EMR::Print::Font_constants::escape_ps( $page_text ) . ') show' . "\n";

    # output the site defined page footer
    my $page_footer_extra;
    my $width = IBEX::PostScript::Grid::char_length($page_footer, 8);
    if ( $width > $box_width ) {
      # find portion of the line that will fit the box width
      my $len = length $page_footer;
      my $loc;
      while ( ( $loc = rindex ( $page_footer, ' ', $len ) ) > -1 ) {
        if ( IBEX::PostScript::Grid::char_length( substr ( $page_footer, 0, $loc ), 8 ) < $box_width ) {
          # Split at this $loc allows the first part of the text to fit
          if ( IBEX::PostScript::Grid::char_length( substr ( $page_footer, $loc ), 8 ) < $box_width ) {
            # The remaining text will fit on the next line, so do the split
            $page_footer_extra = substr ( $page_footer, $loc );
            $page_footer = substr ( $page_footer, 0, $loc );
          } else {
            # the remaining part will not fit, so split the so the lines lengths match as close as possible
            $loc++;
            while ( IBEX::PostScript::Grid::char_length( substr ( $page_footer, 0, $loc ), 8 ) < $box_width ) {
             $loc++;
            }
            $page_footer_extra = substr ( $page_footer, $loc );
            $page_footer = substr ( $page_footer, 0, $loc ) . '-';
          }
          last;
        }
        $len = $loc - 1;
      }
      if ( $loc == -1 ) {
        # just split the line
        $loc = ( length $page_footer ) / 2;
        $page_footer_extra = substr ( $page_footer, $loc );
        $page_footer = substr ( $page_footer, 0, $loc ) . '-';
      }
    }
    $width = IBEX::PostScript::Grid::char_length($page_footer, 8);
    $OUT .=
        ( 299 - ( $width / 2 ) ) . ' ' . ( $RECTSTART + 8 ) . ' moveto' . "\n"
      . '(' . IBEX::EMR::Print::Font_constants::escape_ps( $page_footer ) . ') show'
      . "\n%rectstop\n";
    if ( $page_footer_extra ) {
      $width = IBEX::PostScript::Grid::char_length($page_footer_extra, 8);
      $OUT .=
          ( 299 - ( $width / 2 ) ) . ' ' . ( $RECTSTART - 2 ) . ' moveto' . "\n"
        . '(' . IBEX::EMR::Print::Font_constants::escape_ps( $page_footer_extra ) . ') show'
        . "\n%rectstop\n";
    }

    my $start = 40;
    if ( ref $self->{'_tmp_strike'} eq ref [] ) {
      foreach my $astrike ( @{ $self->{'_tmp_strike'} } ) {
        if ( $astrike eq 'Y' ) {
          next;
        }
        elsif ( $astrike !~ /[0-9]/ ) {
          $astrike = undef;
          next;
        }
        elsif ( defined( $astrike ) ) {
          my $vert = $astrike + 4;
          $OUT .=
              $start . ' '
            . $vert
            . ' moveto '
            . ( $start + 525 ) . ' '
            . $vert
            . ' lineto stroke' . "\n";
          $astrike = undef;
        }
      }
    }
  }

  $OUT .= 'closepath' . "\n";
  $OUT .= 'showpage' . "\n";
  return $OUT;
}

## Method: ps_print
##
## Purpose: Prints the chart display to a postscript printer
##
## Parameters: None
##
## Returns: None
sub ps_print {
  my $self     = shift;
  my $font_obj = $self->get_font_obj();
  my $limit    = 60;
  my $OUT      = $font_obj->ps_start();
  my $tbl;
  my $inittab = 0;
  $OUT .= ps_top( $self );
  my $PSLINES     = $self->get_postscript_position();
  my $left_margin = $self->get_margin_indent(LEFT_MARGIN()) ;    ##create a string of spaces for padding the left side

  require IBEX::PostScript;

  my $newtbl = sub {
    my ( $start_pos ) = @_;
    my $h = 42 + IBEX::PostScript::Grid::char_length( $left_margin, 8 );
    IBEX::PostScript::Grid->new(
      vertical   => $start_pos,
      horizontal => $h,
      fontsize   => 8,
    );
  };

  my $PREV  = {};
  my @lines = $self->get_lines();
  my @rows_to_inactivate;

  foreach my $aline ( @lines ) {
    my $is_grid = ( index( $aline->{ 'data' }, '%TBL%' ) > -1 ) ? 1 : 0;
    my $reached_eop = 0;

    if ( $PSLINES < $limit ) {
      $reached_eop = 1;
      $OUT .= $self->ps_eop();
      $OUT .= $self->ps_top();
      $PSLINES = $self->get_postscript_position();
      $PREV    = {};
    }

    if ( $is_grid ) {
      if ( $aline->{'data'} eq '%TBL%SS%' ) {
        $tbl     = &$newtbl( $PSLINES );
        $inittab = 0;
      }
      elsif ( $aline->{'data'} =~ s/\%TBL\%R(\d)(\d)\%// ) {
        my $grid_bold = $1;
        my $grid_inactive = $2;

        my @vals = split /\|/, $aline->{'data'};
        $inittab = $inittab || scalar( @vals );

        if ( @vals == 1 ) {
          $vals[0] = $self->overflow($vals[0], ($grid_inactive ? 'I' : 'A'), $grid_bold, 124, 1);
        }

        if ( ref $tbl eq 'IBEX::PostScript::Grid' ) {
          $tbl->add_row( \@vals, $grid_bold );
        }
        else {
          $tbl = &$newtbl( $PSLINES );
          $tbl->add_row( \@vals, $grid_bold );
        }

        if ( $grid_inactive && $self->is_selected( IBEX::EMR::Print::SHOW_DELETED() ) ) {
          push @rows_to_inactivate, $tbl->rowcount();
        }

        my $span = $inittab - scalar( @vals );
        if ( $span > 0 ) {
          $tbl->merge_cells( ( $inittab - 1 ) - $span, $inittab );
        }
      }
      elsif ( $aline->{'data'} eq '%TBL%EE%' ) {
        if ( $tbl->rowcount() ) {
          while ( $tbl->render_next(1) ) {
            $OUT .= $tbl->get_row();
            $PSLINES = $tbl->get_vertical() - 5;

            if ( $PSLINES < $limit ) {
              $reached_eop = 1;

              ## When starting a new page we need to take care of the inactive/deleted items
              ## Need to see if the table will span more than 1 page and adjust the inactive location
              my $last_row_count = $tbl->rowcount();
              ## Removing the first element from the array and building a new list if the table spans more
              ## than 1 page
              my @temp_inactive_rows;
              while ( my $row_position =shift @rows_to_inactivate) {
                ## need to adjust the vertical position by 15 in order to get the strike through to the
                ## proper position
                if ( $tbl->get_vertical($row_position) > $tbl->get_vertical($last_row_count) ) {
                  push @{ $self->{'_tmp_strike'} }, ( $tbl->get_vertical($row_position) + 15 );
                }
                else {
                  push @temp_inactive_rows, ($row_position - $last_row_count);
                }
              }
              @rows_to_inactivate = @temp_inactive_rows;

              $OUT .= $self->ps_eop();
              $OUT .= $self->ps_top();

              $PSLINES = $self->get_postscript_position();
              $tbl->set_vertical($PSLINES);
            }
          }
        }

        foreach my $row_position (@rows_to_inactivate) {
          ## need to adjust the vertical position by 15 in order to get the strike through to the
          ## proper position
          push @{ $self->{'_tmp_strike'} }, ( $tbl->get_vertical($row_position) + 15 );
        }
        @rows_to_inactivate = ();

        $OUT .= "40 " . $PSLINES . " moveto\n";
      }
      next;
    }
    elsif ( $aline->{'section_header'} ) {
      if ( $aline->{'shade'} ) {    #shade the line of text
        $OUT .= 'newpath 40 ' . ( $PSLINES - 1 ) . ' moveto' . "\n";
        $OUT .= '520 0 rlineto 0 11 rlineto -520 0 rlineto 0 -11 rlineto closepath .7 setgray fill 0 setgray' . "\n";
        $OUT .= '40 ' . $PSLINES . ' moveto' . "\n%shadestart\n";
      }

      $OUT .= $font_obj->ps_font_bold( 11 );
    }
    else {
      #only switch font when you have to there is a bug here that I haven't been able to find out how to fix.
      #if an entry uses inline bolding (which most do) and that entry spans pages and that entry should be
      #bolded (large free text entry),then we are losing track of the fact that the entry should be bold when
      #the page flips. Since that type of entry will NOT have the bold flag set on the individual line
      #(because inline font changes do not necessarily apply to the entire line).
      #The font gets reset in order to throw the top header of the page and is set back to normal here.
      #I can't figure out the condition of knowing that we are in the middle of an inline bold. Ticket 1-17069890
      if ( $reached_eop || $aline->{'bold'} != $PREV->{'bold'} ||
           $aline->{'section_header'} != $PREV->{'section_header'} ||
           $aline->{'font_flag'} || $aline->{'normal_font'} ) {
        if ( $aline->{'bold'} ) {
          $OUT .= $font_obj->ps_font_bold( IBEX::EMR::Print::Font_constants::PS_NORM_FONTSIZE() );
        }
        elsif ( substr( $aline->{'font_flag'}, 0, 1 ) eq 'F' ) {    #font being specified
          my $fo = IBEX::PostScript->new( substr( $aline->{'font_flag'}, 1 ) );
          $OUT .= $fo->ps_font( IBEX::EMR::Print::Font_constants::PS_NORM_FONTSIZE() );
        }
        else {
          $OUT .= $font_obj->ps_font( IBEX::EMR::Print::Font_constants::PS_NORM_FONTSIZE() );
        }
      }
    }

    $PREV = $aline;
    if ( $aline->{'inactive'} && $self->is_selected( IBEX::EMR::Print::SHOW_DELETED() ) ) {
      push @{ $self->{'_tmp_strike'} }, $PSLINES;
    }

    $OUT .= '(  ' . $aline->{ 'data' } . ') show';
    $PSLINES -= 12;
    $OUT .= ' 40 ' . $PSLINES . ' moveto' . "\n";
    $self->set_postscript_position( $PSLINES );
  }    # @PRTS

  $OUT .= $self->ps_eop();

  my $totpages = $self->get_page_number();
  $self->reset_pages();
  $OUT =~ s/~TOTPAGES~/$totpages/g;
  my $outfh = $self->{ 'file_handle' };
  print $outfh $OUT;

  ## If the chart view says to print med rec and we have one, do it.  If the chart does not display the med rec section,
  ##  we need to check if we have one and if the print view should include it
  if ( $self->should_print_med_rec() || ( $self->is_selected( IBEX::EMR::Print::MED_RECON ) &&
       !$self->{ 'emr' }->is_nct_present( IBEX::EMR::NCT_MED_REC ) ) ) {
    my $medrecprint =
      IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(
        $self->{ 'site' },
        $self->{ 'pat' },
        $self->{ 'org' },
        $self->{ 'user' },
        $self->{ 'emr' }->get_emr_lines(),
      );

    print $outfh IBEX::Print::text2ps(
                      $medrecprint,
                      $self->get_patient_field( 'patient_footer_line' ),
                      IBEX::EMR::Print::get_orig_prep(),
                      $self->{ 'org' }->{ 'name' },
                      IBEX::EMR::Print::MED_RECON_TXT(),
                      $self->{ 'org' },
                      $self->{ 'pat' }
    );
  }
  return;
}

## Method: ps_top
##
## Purpose: When doing a postscript print, a unique header is added to
##          the first page of the chart view
##
## Parameters: None
##
## Returns: A string with the output for the first page's header
sub ps_top {
    my $self     = shift;
    my $font_obj = $self->get_font_obj();
    my $PAGES    = $self->get_page_number() + 1;

    my $PSLINES = 747;
    $PSLINES -= ( $self->{'margins'}{ TOP_MARGIN() } );

    my $OUT = '%%Page: ' . $PAGES . ' ' . $PAGES . "\n" . '0.0 0.0 0.0 setrgbcolor' . "\n" .
              'initclip' . "\n" . '10 10 moveto' . "\n" . '590 10 lineto' .  "\n" .
              '590 800 lineto' . "\n" . '10 800 lineto' . "\n" . 'closepath eoclip newpath' . "\n";

    if ( $self->{'org'}->{'psbarcode'} ) {
        my $mp = 40;
        my $ap = 40;
        my( $mror, $acor ) = split /\:/, ( split /\|/, $self->{'org'}->{'barcode'} )[0];
        $mror =~ s/^\s+//;
        $acor =~ s/^\s+//;

        require IBEX::PostScript::Barcode;
        if ( $self->{'org_opts'}->get_option( IBEX::OrgOptions::SWAP_BARCODES() ) eq IBEX::OrgOptions::NO() ) {
            my $did_bc = 0;

            if ( $mror ne '0' ) {
                my $barcode = $mror || $self->get_patient_field('medrec');
                $barcode = uc($barcode);
                $barcode =~ tr/A-Z0-9//dc;

                if ($barcode) {
                    $did_bc++;
                    $OUT .= IBEX::PostScript::Barcode::barcode39( $mp, $PSLINES, $barcode ) . "\n";
                }
            }

            $PSLINES -= 35 if $did_bc;

            if ( $acor ne '0' ) {
                my $barcode = $acor || $self->get_patient_field('acctnum');
                $barcode = uc($barcode);
                $barcode =~ tr/A-Z0-9//dc;

                if ($barcode) {
                    $did_bc++;
                    $OUT .= IBEX::PostScript::Barcode::barcode39( $ap, $PSLINES, $barcode ) . "\n";
                }
            }

            $PSLINES -= 60 if $did_bc;
        }
        else {
            my $did_bc = 0;

            if ( $acor ne '0' ) {
                my $barcode = $acor || $self->get_patient_field('acctnum');
                $barcode = uc($barcode);
                $barcode =~ tr/A-Z0-9//dc;

                if ($barcode) {
                    $did_bc++;
                    $OUT .= IBEX::PostScript::Barcode::barcode39( $ap, $PSLINES, $barcode ) . "\n";
                }
            }

            $PSLINES -= 35 if $did_bc;

            if ( $mror ne '0' ) {
                my $barcode = $mror || $self->get_patient_field('medrec');
                $barcode = uc($barcode);
                $barcode =~ tr/A-Z0-9//dc;

                if ($barcode) {
                    $did_bc++;
                    $OUT .= IBEX::PostScript::Barcode::barcode39( $mp, $PSLINES, $barcode ) . "\n";
                }
            }
            $PSLINES -= 60 if $did_bc;
        }
    }

    my $start_header_print = $PSLINES + 21;    #top spacing for $psheading below
    $OUT .= $font_obj->ps_font_bold(14) . ' 40 ' . $PSLINES . ' moveto' . "\n";
    $PSLINES -= 16;

    if ( !$self->get_headerfooter_exclude() ) {
        $OUT .= '(' . IBEX::EMR::Print::Font_constants::escape_ps( uc( $self->{'org'}->{'name'} ) ) . ') show 40 ' . $PSLINES . ' moveto' . "\n";
    }

    $PSLINES -= 10;

    unless ( $self->get_headerfooter_exclude() ) {
        $OUT .= '(' . IBEX::EMR::Print::Font_constants::escape_ps( $self->get_title() ) . ') show' . "\n";
    }

    $OUT .= $font_obj->ps_font( IBEX::EMR::Print::Font_constants::PS_NORM_FONTSIZE() ) . ' 2 setlinewidth' . "\n";

    if ( $self->should_do_triageheader() ) {
        $OUT .=
          '40 ' . $PSLINES . ' moveto 226 0 rlineto 270 ' . ( $PSLINES - 4 ) .
          ' moveto (Patient Data) show 328 '    #localization problem (spacing of 'Patient Data' fits text English text only)
          . $PSLINES . ' moveto 230 0 ';
    }
    else {
        $OUT .= '40 ' . $PSLINES . ' moveto 2 setlinewidth 520 0 ';
    }

    $OUT .= 'rlineto stroke 1 setlinewidth %rlineto' . "\n";
    $PSLINES -= 5;
    $OUT .= '40 ' . $PSLINES . ' moveto' . "\n" . $font_obj->ps_font( IBEX::EMR::Print::Font_constants::PS_NORM_FONTSIZE() );

    if ( $self->{'org'}->{'psheading'} && !$self->get_headerfooter_exclude() ) {
        my $pshc     = 0;
        my $fontsize = 9;

        foreach ( @{ $self->get_patient_field('_psheading') } ) {
            $pshc++;
            my $size = $pshc == 1 ? $font_obj->ps_font_bold($fontsize) : $font_obj->ps_font($fontsize);
            $OUT .= $size . '415 ' . $start_header_print . ' moveto' . "\n" . '(' . IBEX::EMR::Print::Font_constants::escape_ps($_) . ') show' . "\n";
            $start_header_print -= $fontsize;
        }
    }

    $PSLINES -= 10;
    $OUT .= '40 ' . $PSLINES . ' moveto' . "\n";

    if ( $self->should_do_triageheader() ) {
      my @vitals;
      my $vital_time;

      if ( $vital_time = $self->get_patient_field('first_vitals') ) {
        my @vitals_data = @{IBEX::EMR::Line->new($vital_time)->data()};
        my @attributes = @{$self->get_patient_field('first_vitals_attributes')};

        if (my $vital_list = IBEX::EMR::Print::vital_sign_entry(\@vitals_data, \@attributes)) {
          @vitals = map {$_->value()} @$vital_list;

          $vital_time = $vitals[8] || $self->init_time_stamp( $vital_time->{'user_time'} );    #user entered time or system time
        }
      }

      my $vitals_positioning = {
                                'left-column' => 46,
                                'right-column' => 348,
                               };

      #[title of triage header section, absolute horizontal ps position, relative vertical position,value,font size]
      my @triage_header = (
                           [ 'Complaint: ',                       40, 0,  $self->get_patient_field('complaint') ],
                           [ $self->{'org'}->{'urglabel'} . ': ', 40, 20, $self->get_patient_field('urgency') ],
                           [ 'Bed: ',                 40,  30, join( ' ', map { $self->get_patient_field($_) } ( 'dept', 'ward', 'bed' ) ) ],
                           [ 'BP:',                   $vitals_positioning->{'left-column'},  $self->_triage_vitals_row_offset(1), $vitals[0] ],
                           [ 'R:',                    $vitals_positioning->{'right-column'}, $self->_triage_vitals_row_offset(1), $vitals[3] ],
                           [ 'MAP:',                  $vitals_positioning->{'left-column'},  $self->_triage_vitals_row_offset(2), $vitals[1] ],
                           [ 'P:',                    $vitals_positioning->{'right-column'}, $self->_triage_vitals_row_offset(2), $vitals[2] ],
                           [ 'T:',                    $vitals_positioning->{'left-column'},  $self->_triage_vitals_row_offset(3), $vitals[4] ],
                           [ 'O2 sat:',               $vitals_positioning->{'right-column'}, $self->_triage_vitals_row_offset(3), $vitals[6] ],
                           [ 'Pain:',                 $vitals_positioning->{'left-column'},  $self->_triage_vitals_row_offset(4), $vitals[5] ],
                           [ 'End-Tidal CO2:',        $vitals_positioning->{'right-column'}, $self->_triage_vitals_row_offset(4), $vitals[7] ],
                           [ 'Triage Time: ',         40,  10, $self->format_date( $self->get_patient_field('ibex') ) ],
                           [ 'Initial Vital Signs: ', 40,  40, $vital_time ],
                           [
                            'ED Attending: ',
                            350, 10,
                            $self->get_patient_field('doctor') ? $self->{'users'}->{ $self->get_patient_field('doctor') }->{'name'} :
                            ''
                           ],
                           [
                            'Primary RN: ',
                            350,
                            20,
                            $self->get_patient_field('primarynurse') ? $self->{'users'}->{ $self->get_patient_field('primarynurse') }->{'name'} :
                            ''
                           ],
                          );
      my $max_height = 0;

      foreach my $ahead (@triage_header) {
        $max_height = $ahead->[2] if $ahead->[2] > $max_height;

        $OUT .= $ahead->[1] . ' ' . ( $PSLINES - $ahead->[2] ) . ' moveto' . "\n";
        my $fontsize = $ahead->[4] || IBEX::EMR::Print::Font_constants::PS_NORM_FONTSIZE();
        $OUT .=
          $font_obj->ps_font_bold( IBEX::EMR::Print::Font_constants::PS_NORM_FONTSIZE() ) . '(' .
            IBEX::EMR::Print::Font_constants::escape_ps( $ahead->[0] ) . ') show' . "\n";

        if ( $ahead->[3] || $ahead->[3] eq '0' ) {
          $OUT .= $font_obj->ps_font($fontsize) . '(' . IBEX::EMR::Print::Font_constants::escape_ps( $ahead->[3] ) . ") show\n";
        }
      }

      $OUT .= $font_obj->ps_font( IBEX::EMR::Print::Font_constants::PS_NORM_FONTSIZE() );
      $PSLINES -= $max_height + 8;
      $OUT .= '40 ' . $PSLINES . ' moveto 2 setlinewidth 520 0 rlineto stroke 1 setlinewidth' . "\n";
      $PSLINES -= 6;
      $OUT .= '40 ' . $PSLINES . ' moveto' . "\n";
      $self->mark_triageheader_complete();
    }

    $self->set_postscript_position($PSLINES);

    return $OUT;
}

## Method: reset_lines
##
## Purpose: Resets the lines and users displayed in a chart view
##
## Parameters: None
##
## Returns: None
sub reset_lines {
  my $self = shift;
  $self->{ 'shown_users' } = {};
  $self->{ 'prts' }        = [];
  return;
}

## Method: reset_pages
##
## Purpose: Resets the current number of pages to 0
##
## Parameters: None
##
## Returns: None
sub reset_pages {
  $_[0]->{ 'pages' } = 0;
  return;
}

## Method: section_header
##
## Purpose: Adds a heading for a new section to the chart display
##
## Parameters: 0 - the title of the new section
##             1 - A boolean indicating the section is not the first displaying
##                 in the chart view
##             2 - the nct number of the section
##             3 - the time/date which should display with the heading
##             4 - an IBEX::EMR chart line
##
## Returns: None
sub section_header {
  my $self = shift;
  my ( $section_title, $not_first, $chart_num, $headingdte, $rline ) =
    @_;

  my $prt;
  my $shrink = IBEX::EMR::Print::Font_constants::PS_SMALL_MARKUP();
  my $norm   = IBEX::EMR::Print::Font_constants::PS_NORM_MARKUP();

  if ( $self->is_postscript() || $not_first ) {
    $self->add_line( ' ' );
  }

  if ( $self->is_postscript() ) {
    $prt = IBEX::EMR::Print::Font_constants::escape_ps(
                  $self->get_margin_indent(LEFT_MARGIN()) . $section_title );
  }
  else {
    $prt =
        $self->get_margin_indent(LEFT_MARGIN())
      . IBEX::EMR::Print::Font_constants::BOLD()
      . $section_title
      . IBEX::EMR::Print::Font_constants::NORM();
    $shrink = '';
    $norm   = '';
  }

#maybe print date/user on section header
#The Triage entry always gets the date and user in order to specify the triage date/time
  if (
    !exists NO_TIMESTAMP()->{ $chart_num }
    &&    ##The magic sections should not have timestamps
    (
      $chart_num == IBEX::EMR::NCT_TRIAGE()
      || ( $headingdte && $self->should_show_date() )
    )
    )
  {
    $prt .= $self->entry_audit_display( $rline, $shrink, $norm );
  }
  $self->add_line( $prt, 0, 0, 0, 0, 1 );
  return;
}

## Method: set_chrono_by_entrytime
##
## Purpose: Indicate the chart view should use user-entered time
##
## Parameters: None
##
## Returns: None
sub set_chrono_by_entrytime {
  my $self = shift;
  $self->_set_chrono_value( IBEX::EMR::USER_TIME() );
  return;
}

## Method: set_chrono_by_systemtime
##
## Purpose: Indicate the chart view should use system time
##
## Parameters: None
##
## Returns: None
sub set_chrono_by_systemtime {
  my $self = shift;
  $self->_set_chrono_value( IBEX::EMR::SYS_TIME() );
  return;
}

## Method: set_file_handle
##
## Purpose: Set the output file handle the chart display should output to
##
## Parameters: 0 - the file handle the chart display will output to
##
## Returns: None
sub set_file_handle {
  my $self = shift;
  my $fh   = shift;
  $self->{ 'file_handle' } = $fh;
  return;
}

## Method: set_font_obj
##
## Purpose: Set the IBEX::PostScript object the chart display should use
##
## Parameters: 0 - an IBEX::PostScript object, with fonts initialized
##
## Returns: None
sub set_font_obj {
  my $self     = shift;
  my $font_obj = shift;

  $self->{ 'font_obj' } = $font_obj;
  return;
}

## Method: set_format_type
##
## Purpose: Set the format type of the printer
##
## Parameters: 0 - a printer format type
##
## Returns: None
sub set_format_type {
  my $self = shift;
  $self->{ 'format_type' } = $_[0];
  return;
}

## Method: set_headerfooter_exclude
##
## Purpose: Set the flag indicating whether or not headers and footers should not display
##
## Parameters: 0 - a boolean indicating whether or not headers and footers should not display
##
## Returns: None
sub set_headerfooter_exclude {
  $_[0]->{ 'footer_exclude' } = $_[1];
  return;
}

## Method: set_left_indent
##
## Purpose: Set the size of the left indentation
##
## Parameters: 0 - the size of the left indentation should be
##
## Returns: None
sub set_left_indent {
  my $self = shift;
  $self->{ 'left_indent' } = shift;
  return;
}

## Method: set_line
##
## Purpose: Replace a specific line with a new line
##
## Parameters: 0 - the location of the line getting replaced (the prtset index)
##             1 - a boolean indicating a new line should be appended
##             2 - a line position which should be replaced
##             3 - The string representing the new line
##             4 - a boolean indicating the line should be bold
##             5 - a boolean indicating the line should be shaded
##             6 - a boolean indicating the line is a section header
##             7 - a boolean indicating the line should be not escape the values
##
## Returns: None
sub set_line {
  my $self     = shift;
  my $set_line = shift;

  $self->_add_line( 0, $set_line, @_ );
  return;
}

## Method: set_line_length
##
## Purpose: Set the maximum length each line should be
##
## Parameters: 0 - the maximum length each line should be
##
## Returns: None
sub set_line_length {
  my $self = shift;
  $self->{ 'line_length' } = shift;
  return;
}

## Method: set_max_margins
##
## Purpose: Set the maximum size each margin can be, adjusting to make sure
##          they aren't out of range. Top, bottom, and left can be no greater than 20,
##          while right can be no greater than 50 (to prevent text in all caps from
##          becoming chopped off)
##
## Parameters: 0 - an 8 character string for the margins (generally org.ifmargins or dvc.charthem)
##
## Returns: None
sub set_max_margins {
  my $self = shift;
  my ( $top, $bot, $left, $right ) = unpack 'A2A2A2A2', $_[0];
  for ( $top, $bot, $left ) {
    $_ = 20 if $_ > 20;
  }
  $right = 50 if $right > 50;
  @{$self->{ 'margins' }}{@{MARGIN_ORDER()}} = ($top, $bot, $left, $right);
  return;
}

## Method: set_org
##
## Purpose: Set the object's org reference
##
## Parameters: 0 - a hash reference with the org settings
##
## Returns: None
sub set_org {
  my $self = shift;
  my $org  = shift;
  $self->{'org_opts'} = IBEX::OrgOptions->new($org->{'opts'});
  $self->{ 'org' } = $org;
  return;
}

## Method: set_output_settings
##
## Purpose: Store the settings (IBEX::EMR::Print constants) needed for ouput
##
## Parameters: 0 - a hash reference with IBER::EMR::Print constants as the keys
##                 and IBEX::Print_settings constants as the values
##
## Returns: None
sub set_output_settings {
  my $self = shift;
  $self->{ 'output_settings' } = $_[0];

  ##make sure this is cleared so it's not carried through on multi-view prints
  delete $self->{'date_index'};

  if ( $self->is_selected( IBEX::EMR::Print::CHRONOLOGICAL() ) ) {
    if ( $self->show_date_index() eq IBEX::EMR::SYS_TIME() ) {
      $self->set_chrono_by_systemtime();
    }
    elsif ( $self->show_date_index() eq IBEX::EMR::USER_TIME() ) {
      $self->set_chrono_by_entrytime();
    }
  }

  return;
}

## Method: set_output_type
##
## Purpose: Stores the printer's output type
##
## Parameters: 0 - the output type of the printer
##
## Returns: None
sub set_output_type {
  my $self = shift;
  $self->{'output_type'} = $_[0];
  return;
}

## Method: set_postscript_position
##
## Purpose: Set the starting position for new postscript pages
##
## Parameters: 0 - The line position new postscript pages should start at
##
## Returns: None
sub set_postscript_position {
  $_[0]->{'pslines'} = $_[1];
  return;
}

## Method: set_print_file
##
## Purpose: Set the location of the file which will be printed to
##
## Parameters: 0 - the location of the file which will be printed to
##
## Returns: None
sub set_print_file {
  my $self = shift;
  $self->{'print_file'} = shift;
  return;
}

## Method: set_sequence
##
## Purpose: Set the sequence from the nct which should be used
##
## Parameters: 0 - the nct column which should be used for sequencing
##
## Returns: None
sub set_sequence {
  my $self     = shift;
  my $sequence = shift;
  $self->{'sequence'} = $sequence;

  return;
}

## Method: set_should_print_images
##
## Purpose: Set a flag to indicate the patient's images should print
##
## Parameters: 0 - a boolean indicating whether images should print or not
##
## Returns: None
sub set_should_print_images {
  my $self = shift;
  $self->{ 'doimg' } = $_[0];
  return;
}

## Method: set_title
##
## Purpose: Set the title of the current print view
##
## Parameters: 0 - The current print view's title
##
## Returns: None
sub set_title {
  my $self = shift;
  $self->{ 'title' } = uc( $_[0] );
  return;
}

## Method: should_do_triageheader
##
## Purpose: Determine if the triage header should print
##
## Parameters: None
##
## Returns: a boolean indicating the triage header should print
sub should_do_triageheader {
  return $_[0]->{ 'triageheader' };
}

## Method: should_print_images
##
## Purpose: Determine if the patient's images should print
##
## Parameters: None
##
## Returns: a boolean indicating the patient's images should print
sub should_print_images {
  my $self = shift;
  return scalar @{ $self->get_patient_field( 'images' ) }
    && $self->{ 'doimg' };
}

## Method: should_print_med_rec
##
## Purpose: Determine if the chart should include the Medication Reconciliation print
##
## Parameters: None
##
## Returns: a boolean indicating the Medication Reconciliation print should be included
sub should_print_med_rec {
  my $self = shift;
  return $self->is_selected( IBEX::EMR::Print::MED_RECON )
    && $self->{ 'emr' }->is_nct_present( IBEX::EMR::NCT_MED_REC );
}

## Method: should_show_date
##
## Purpose: Find out if the time/date stamp should display
##
## Parameters: None
##
## Returns: a boolean indicating whether or not the time/date stamp should display
sub should_show_date {
  my $self = shift;
  return $self->get_setting( IBEX::EMR::Print::TIME_PERSON )
    && index(
              IBEX::Print_settings::SYS_TIME()
                . IBEX::Print_settings::USER_TIME(),
              $self->get_setting( IBEX::EMR::Print::TIME_PERSON )
            ) != -1;
}

## Method: show_date_index
##
## Purpose: Find out which time/date entry should be used (System time or user-entered)
##
## Parameters: None
##
## Returns: A constant indicating which time/date entry to use
sub show_date_index {
  my $self = shift;

  if (!exists $self->{'date_index'} && $self->should_show_date()) {
    my $date_index;
    if ( $self->get_setting( IBEX::EMR::Print::TIME_PERSON ) eq
         IBEX::Print_settings::SYS_TIME() )
    {
      $date_index = IBEX::EMR::SYS_TIME;
    }
    else {
      $date_index = IBEX::EMR::USER_TIME;
    }
    $self->{ 'date_index' } = $date_index;
  }

  return $self->{ 'date_index' };
}

## Method: _add_line
##
## Purpose: Appends or prepends a new line or replaces an existing line
##
## Parameters: 0 - a boolean indicating a new line should be appended
##             1 - a line position which should be replaced
##             2 - The string representing the new line
##             3 - a boolean indicating the line should be bold
##             4 - a boolean indicating the line should be shaded
##             5 - a boolean indicating the line is a section header
##             6 - a boolean indicating the line should be not escape the values
##
## Returns: None
sub _add_line {
  my $self         = shift;
  my $add_new_line = shift;
  my $set_line     = shift;

  my ( $data, $bold, $inactive, $shade, $normal_font, $section_header, $suppress_escape ) = @_;

  #translate $bold flag from old 'Y' or 'N' and possible font selection
  my $font_flag;
  if ( $bold ) {
    if ( $bold eq 'N' ) {
      $bold = 0;
    }
    elsif ( $bold eq 'Y' ) {
      $bold = 1;
    }
    elsif ( $bold =~ /\D/ ) {
      $font_flag   = $bold;
      $normal_font = 0;
      $bold        = 0;
    }
  }

  if ( $self->is_postscript() && !$suppress_escape ) {
    $data = IBEX::EMR::Print::Font_constants::escape_ps( $data );
  }

  ##Set the flags for the changed/newly added line
  my $href = {
               data           => $data,
               bold           => $bold,
               inactive       => $inactive,
               shade          => $shade,
               normal_font    => $normal_font,
               font_flag      => $font_flag,
               section_header => $section_header,
             };
  if ( $set_line ) {
    $self->{ 'prts' }->[$set_line] = $href;
  }
  elsif ( $add_new_line ) {    ##append line
    push @{ $self->{ 'prts' } }, $href;
  }
  else {                       ##prepends line
    unshift @{ $self->{ 'prts' } }, $href;
  }

  return;
}

## Method: _drs_names_inits
##
## Purpose: Get the names and initials of the users who made chart entries
##
## Parameters: 0+ - a list of user numbers
##
## Returns: two hash references, keyed off user number, with the users' names and initials
sub _drs_names_inits {
  my $idb   = shift;
  my @users = @_;
  my %users;

  my $userlist = join ',', @users;

  my $sql = "SELECT num,last,first,init,type,grid FROM drs WHERE num in ($userlist)";
  while ( my $res = $idb->select_rows( $sql ) ) {
  	my $GRID = IBEX::Permission->new($res->{'grid'});
    $users{ $res->{ 'num' } } = {
                    'name' => $res->{ 'last' } . ', ' . $res->{ 'first' },
                    'init' => $res->{ 'init' },
                    'type' => $res->{ 'type' },
                    'scribe_perm' => ($GRID->is_write(IBEX::Permission::SCRIBE()) ? 1 : '')
    };
  }

  $users{ 0 } = {
                  'name' => OTHER_USER(),
                  'init' => OTHER_USER()
                };

  return \%users;
}

## Method: _set_chrono_value
##
## Purpose: Sets the object's attribute used for chronological sort and display
##
## Parameters: the time which should be used for chronological sort/display
##
## Returns: None
sub _set_chrono_value {
  my $self      = shift;
  my $sort_type = shift;

  $self->{ 'chrono' } = $sort_type
    ; #marks the view type as being chronological, two type of chronological, by system date, by entry date
  return;
}

## Method: _vitals_row
##
## Purpose: Sets the y-axis offset for the triage vitals values
##
## Parameters: the row number (Line 1 == 1, method will decrement line number in calculation)
##
## Returns: Offset number for the pdf
sub _triage_vitals_row_offset {
  my ($self, $rowNumber) = @_;
  my $init_offset = 50;

  $rowNumber--;

  return $init_offset + ($rowNumber * 10);
}

1;
