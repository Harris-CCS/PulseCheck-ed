use strict;

# Package: IBEX::Report::Dynamic
#
# Purpose: Allow creation of "Dynamic" report listings - Reports that allow
#          the user to choose which columns they want to see.
#
# Methods: new
#          drill_columnlinks
#          drill_header
#          drill_output
#          drill_selects
#          _get_ci_order
#          _get_column_setting
#          _get_los_selection
#          _get_report_parameters
#          _set_report_parameters
#
# Tests:
package IBEX::Report::Dynamic;

use base 'IBEX::Report';
use IBEX::CodeShare;
use IBEX::CustomIndicators;
use IBEX::DB;
use IBEX::Demographics;
use IBEX::Escape;
use IBEX::Patient;
use IBEX::SitePreferences;
use IBEX::Time;

require 'lib14.ibx';

my $gender_systems_label = join(' / ', sort values %{IBEX::SitePreferences::GENDER_SYSTEM_TABLE()});

# default values define the items that can be selected for optional display
#
# And yes, this list changes.  No constant here!  I know you were thinking
# about it.
our @defaults = (
                  [ 'fname',         'First Name',              1, 1 ],
                  [ 'lname',         'Last Name',               1, 1 ],
                  [ 'gender',        $gender_systems_label,     1, 0 ],
                  [ 'age',           'Age',                     1, 1 ],
                  [ 'dob',           'Date of Birth',           1, 0 ],
                  [ 'zip',           'Zip',                     1, 0 ],
                  [ 'phone',         'Phone',                   1, 1 ],
                  [ 'ssn',           'SSN',                     1, 0 ],
                  [ 'language',      'Preferred Language',      1, 0 ],
                  [ 'race',          'Race',                    1, 0 ],
                  [ 'ethnicity',     'Ethnicity',               1, 0 ],
                  [ 'height',        'Height',                  1, 0 ],
                  [ 'weight',        'Weight',                  1, 0 ],
                  [ 'bmi',           'BMI',                     1, 0 ],
                  [ 'bilstatus',     'Facility Billing Status', 1, 0 ],
                  [ 'bilstatus2',    'Profee Billing Status',   1, 0 ],
                  [ 'person',        'Person ID',               1, 0 ],
				  [ 'custom_insurance_id', 'Customer Insurance ID', 1, 0 ],
                  [ 'site',          'Site',                    1, 0 ],
                  [ 'complaint',     'Complaint',               2, 1 ],
                  [ 'concode',       'Condition',               2, 0 ],
                  [ 'diagnosis',     'Diagnosis',               2, 1 ],
                  [ 'feun',          'First Urgency',           2, 0 ],
                  [ 'eun',           'Last Urgency',            2, 0 ],
                  [ 'acuity',        'Acuity',                  2, 1 ],
                  [ 'admitarea',     'Admit Floor',             2, 0 ],
                  [ 'admitroom',     'Admit Room',              2, 0 ],
                  [ 'exittype',      'Disposition Type',        2, 0 ],
                  [ 'exitcode',      'Disposition',             2, 0 ],
                  [ 'follow',        'Callback Status',         2, 0 ],
                  [ 'cbreason',      'Callback Reason',         2, 0 ],
                  [ 'losmins',       'LOS',                     2, 1 ],
                  [ 'acctnum',       'Account Number',          3, 0 ],
                  [ 'medrec',        'Medical Record',          3, 0 ],
                  [ 'paycode',       'Payment',                 3, 0 ],
                  [ 'ibex',          'Triage Date',             3, 1 ],
                  [ 'admitcode',     'Triage Source',           3, 0 ],
                  [ 'ttranscode',    'Triage Transport',        3, 0 ],
                  [ 'exitdate',      'Discharge Date',          3, 0 ],
                  [ 'dtranscode',    'Disposition Transport',   3, 0 ],
                  [ 'doctor',        'Attending',               4, 1 ],
                  [ 'resident',      'Resident',                4, 1 ],
                  [ 'drextender',    'Doctor Extender',         4, 0 ],
                  [ 'primarynurse',  'Primary Nurse',           4, 1 ],
                  [ 'extender',      'Nurse Extender',          4, 0 ],
                  [ 'triagenurse',   'Triage Nurse',            4, 0 ],
                  [ 'chargenurse',   'Charge Nurse',            4, 0 ],
                  [ 'scribe',        'Scribe',                  4, 0 ],
                  [ 'care_coordinator','Care Coordinator',      4, 0 ],
                  [ 'regperson',     'Registered By',           4, 0 ],
                  [ 'admdoc',        'Admitting MD',            4, 0 ],
                  [ 'attdoc',        'Attending MD',            4, 0 ],
                  [ 'refdoc',        'Referring MD',            4, 0 ],
                  [ 'firstdoctor',   'First Doctor',            4, 0 ],
                  [ 'facilitycoder', 'Facility Coder',          4, 0 ],
                  [ 'profeecoder',   'Profee Coder',            4, 0 ],

                  ['losecs'],   ['gtime'],    ['dept'],     ['ward'],
                );
# Method:  new
#
# Purpose: Create a new IBEX::Report::Dynamic object using IBEX::Report
#
# Params:  0: File name for the gridfile (where Report object is saved to disk)
#
# Returns: A new IBEX::Report::Dynamic object
sub new {
  my ( $class, $filename, $options ) = @_;

  my $self = $class->SUPER::new( $filename, $options );
  bless $self, $class;

  return $self;
}

# Method:  drill_columnlinks
#
# Purpose: Create a scalar of ampersand-delimited name=value pairs defining
#          columns (name) and whether or not they should display (value) to be
#          used for drilling down on reports and retaining the user's column
#          display choices.
#
# Params:  0: Report name (eg, rep06)
#          1: User number
#          2: Reference to a hash of org table information containing the
#             following:
#               - opts
#               - maxdepts
#               - root
#
# Returns: The column specification scalar
sub drill_columnlinks {
  my ( $self, $rep, $user, $org ) = @_;

  my ( %RP, @extras );
  my $LOSSEL = _get_los_selection( $rep, $org->{ 'opts' } );

  if ( $org->{ 'maxdepts' } > 1 ) {
    @extras = ( [ 'dept', 'Department', 1, 1 ], [ 'ward', 'Area', 1, 1 ], );
  }

  my $repcols = _get_report_parameters( $org->{ 'root' }, $user, \%RP );
  my @link_columns;
  foreach ( @defaults, @extras ) {
    $_->[0] = $LOSSEL if $_->[0] eq 'losmins';

    if ( ( $repcols eq '' && $_->[3] ) || $RP{ $_->[0] } == 1 ) {
      push( @link_columns, $_->[0] . 'rp=on' );
    }
  }
  return '&' . join( '&', @link_columns );
}

# Method:  drill_selects
#
# Purpose: Generate and print the web page selection list
#
# Params:  0: Report name (eg, rep06)
#          1: User number
#          2: Reference to a hash of org table information containing the
#             following:
#               - opts
#               - maxdepts
#               - root
#
# Returns: None.  This routine prints directly.
sub drill_selects {
  my ( $self, $rep, $user, $org ) = @_;

# These 2 variables must stay in front of the sub definition for it to work
  my %RP;
  my $LOSSEL = _get_los_selection( $rep, $org->{ 'opts' } );

  # Add a row consisting of the provided list of fields
  my $sel = sub {
    my ( $id, $list ) = @_;
    print '<TR><TD VALIGN=TOP ALIGN=RIGHT>', $id, ' : </TD><TD>', "\n";

    foreach ( @$list ) {
      my ( $VAL, $NAM ) = ( $_->[0], $_->[1] );

      next if substr( $VAL, 0, 1 ) eq '#';
      $NAM =~ s/ /&nbsp;/g;
      $VAL = $LOSSEL if ( $VAL eq 'losmins' );

      print ' <INPUT TYPE=CHECKBOX NAME="', $VAL, 'rp"';
      print ' CHECKED' if exists $RP{ $VAL };
      print '>', $NAM;
    }

    print "</TD>\n";
  };

  if ($org->{'maxdepts'} > 1) {
    push @defaults, ['dept', 'Department', 1, 1], ['ward', 'Area', 1, 1];
  }
  if (substr($org->{'opts'}, 2, 1) eq 'Y') {
    push @defaults, [ 'carebridge', 'CareBridge Status',  3, 0 ];
  }
  
  unless ($self->{'indicator_db'}) {
    $self->{'indicator_db'} = IBEX::DB->allocate(IBEX::DB->opendb_DBI());
  }
  
  my $ci_obj = IBEX::CustomIndicators->new($self->{'indicator_db'}, $org->{'site'});
  $self->{'ci_vals'} = $ci_obj->get_all_active_ci();
  
  foreach my $type (keys %{$self->{'ci_vals'}}) {
    push @defaults, ['ci_' . $type, $self->{'ci_vals'}->{$type}->{'description'}];
  }

  if ($rep eq 'rep02' || $rep eq 'rep06') { # management & usage & whatever else is under these
    push @defaults, [ 'gender_identity', 'Gender Identity', 1, 0 ], [ 'sexual_orientation', 'Sexual Orientation', 1, 0 ];
  }
  
  # Generate the selection displays
  my ( @patinfo, @patstat, @actinfo, @drsinfo, @indicatorinfo );

  my $repcols = _get_report_parameters( $org->{ 'root' }, $user, \%RP );

  foreach ( @defaults ) {

    if ( $repcols eq '' && $_->[3] ) {
      $RP{ $_->[0] } = 1;
    }

    if ( $_->[0] eq 'ssn' ) {
      $_->[1] = $org->{ 'ssnlabel' };
    }
    elsif ( $_->[0] eq 'zip' ) {
      $_->[1] = $org->{ 'ziplabel' };
    }
    elsif ( $_->[0] eq 'feun' ) {
      $_->[1] = 'First ' . $org->{ 'urglabel' };
    }
    elsif ( $_->[0] eq 'eun' ) {
      $_->[1] = 'Last ' . $org->{ 'urglabel' };
    }
	
	elsif ( $_->[0] eq 'custom_insurance_id' ) {
      next if $org->{ 'custom_insurance_id_label' } !~ /\S/;
      $_->[1] = $org->{ 'custom_insurance_id_label' };
    }

    if ( $_->[2] == 1 ) {
      push @patinfo, $_;
    }
    elsif ( $_->[2] == 2 ) {
      push @patstat, $_;
    }
    elsif ( $_->[2] == 3 ) {
      push @actinfo, $_;
    }
    elsif ( $_->[2] == 4 ) {
      push @drsinfo, $_;
    }
  }

  foreach my $type (keys %{$self->{'ci_vals'}}) {
    push( @indicatorinfo, ['ci_' . $type, $self->{'ci_vals'}->{$type}->{'description'}]);
  }

  print '<TABLE BORDER=0 WIDTH=80%>';
  &$sel( 'Info',    \@patinfo ) if ( @patinfo > 0 );
  &$sel( 'Status',  \@patstat ) if ( @patstat > 0 );
  &$sel( 'Account', \@actinfo ) if ( @actinfo > 0 );
  &$sel( 'Staff',   \@drsinfo ) if ( @drsinfo > 0 );
  &$sel( 'Indicators',   \@indicatorinfo ) if ( @indicatorinfo > 0 );
  print "</TABLE>\n";
}

# TODO: Make these all attributes of the object
{
  our ( %sites, $this_site, $LOSSEL, %CDES, $los_cell_col, %DRSNAM ) = ();

# Method:  drill_header
#
# Purpose: Generate the header row of the report table
#          Calls set_header in IBEX::Report to set the header
#
# Params:  0: IBEX::DB object
#          1: Selected columns hashref
#          2: Site
#          3: Legend scalar ref
#          4: 'Y' or 'N' used to force 'ibex' column
#          5: Custom columns arrayref
#          6: Report name (eg, rep06)
#          7: Required columns hashref
#
# Returns: None.
  sub drill_header {
    my ( $self, $DB, $RP, $SITE, $LEGEND, $do_ibex, $CUSTOM, $reportname, $REQUIRED ) = @_;
    
    $SITE = abs($SITE);

    $this_site = $SITE;

    my $gender_system = IBEX::SitePreferences->new($DB, $SITE)->get(IBEX::SitePreferences::ORG_PREFERENCES)->{'gender_system'};
    my $gender_system_label = IBEX::SitePreferences::GENDER_SYSTEM_TABLE()->{$gender_system};

    # Get site descriptions and other information from the org table
    my $sql =
      "SELECT site,name,root,opts,staylong,staymed,admdoc,attdoc,
                      refdoc,urglabel,ssnlabel,ziplabel,custom_insurance_id_label,paycs,langcs,
                      racecs,urgcs,admitcs,ttrancs,exitcs,callbackcs,dtrancs,
                      concs,bilstatcs,ethnicitycs
               FROM org";

    while ( my $href = $DB->select_rows( $sql ) ) {
      $sites{ $href->{ 'site' } } = $href;
    }

    # New code sets code sharing don't use org table so get them separately
    # They will only include code share data for current site - not all, like above
    my $cs_site = IBEX::CodeShare->new($DB, abs($SITE));
	foreach my $code_set (IBEX::CodeShare::GENDER_IDENTITY(),IBEX::CodeShare::SEXUAL_ORIENTATION()) {
      $sites{ abs($SITE) }->{$code_set} = $cs_site->get_cs_site($code_set);
    }

    $LOSSEL = _get_los_selection( $reportname, $sites{ $SITE }->{ 'opts' } );

    # Save the latest 'column' display list based on what is in $RP
    $self->_set_report_parameters($sites{$SITE}->{'root'}, $IBEX::AUTH::USER, $RP, $REQUIRED);

    # Build the header and the needed 'cde' table information
    my @HD;

    if ( $self->_get_column_setting( 'dept' ) || $self->_get_column_setting( 'ward' ) ) {
      require IBEX::Department;
      my $info = IBEX::Department::get_dept({'site' => $SITE});
      foreach(keys %{$info}) {
        $CDES{'bed'}->{$info->{$_}->{'dept'}} = $info->{$_}->{'name'}; 
      }
    }

    # Add fields to the header and retrieve idx code information from
    # the database
    my $edc = sub {
      my ( $FLD, $LBL, $TYP, $SET ) = @_;
      return if $self->_get_column_setting( $FLD ) !~ /\S/;
      push @HD, $LBL;
      if ( $FLD eq 'bilstatus' ) {
        $self->{'columns'}->{'selected'}->{'bilstatusnotes'} = 1;
        push @HD, 'Facility Billing Status Notes';
      }
      elsif ( $FLD eq 'bilstatus2' ) {
        $self->{'columns'}->{'selected'}->{'bilstatusnotes2'} = 1;
        push @HD, 'Profee Billing Status Notes';
      } 
	  
      return if $TYP !~ /\S/ || $CDES{ $TYP };

      # Patient could be inactivated and hence need to change site to positive 
      my $site = $sites{ abs($SITE) }->{ $SET };
      $sql = "SELECT type,id,name,status FROM idx WHERE type='$TYP' AND site=$site";
      while ( my $href = $DB->select_rows( $sql ) ) {
      	if ( $FLD ne 'race' && $FLD ne 'ethnicity' && $FLD ne 'sexual_orientation' && $FLD ne 'gender_identity') {
          $CDES{ $href->{ 'type' } }->{ $href->{ 'id' } } = $href->{ 'name' };
        } else {
          $CDES{ $href->{ 'type' } }->{ ($href->{ 'status' } ne 'I' ? '' : '*') . $href->{ 'id' } } = $href->{ 'name' };
        }
      }
    };
    push @HD, 'Patient';

    # Custom columns  (i.e. Auto and Manual Timer columns)
    foreach ( @{ $CUSTOM } ) {
      push @HD, $_ if /\S/;
    }

    &$edc( 'gender',   $gender_system_label );
    &$edc( 'age',      'Age' );
    &$edc( 'dob',      'DOB' );
    &$edc( 'paycode',  'Payment', 'F', 'paycs' );
    &$edc( 'language', 'Preferred Language', 'L', 'langcs' );
    &$edc( 'race',     'Race', 'R', 'racecs' );
    &$edc( 'ethnicity','Ethnicity', 'EC', 'ethnicitycs' );
	&$edc( 'gender_identity','Gender Identity','GI',IBEX::CodeShare::GENDER_IDENTITY() );
	&$edc( 'sexual_orientation','Sexual Orientation','SX',IBEX::CodeShare::SEXUAL_ORIENTATION() );
    &$edc( 'height',   'Height' );
    &$edc( 'weight',   'Weight' );
    &$edc( 'bmi',      'BMI' );
    &$edc( 'feun', 'First ' . $sites{ $SITE }->{ 'urglabel' },
           'Z',    'urgcs' );
    &$edc( 'eun', 'Last ' . $sites{ $SITE }->{ 'urglabel' },
           'Z',   'urgcs' );
    &$edc( 'acuity',       'Acuity' );
    &$edc( 'complaint',    'Complaint' );
    &$edc( 'present_prob', 'Presenting Problem' );
    &$edc( 'diagnosis',    'Diagnosis' );
    &$edc( 'medrec',       'Medical Record' );
    &$edc( 'person',       'Person ID' );
    &$edc( 'custom_insurance_id',    $sites{ $SITE }->{ 'custom_insurance_id_label' } );
    &$edc( 'acctnum',      'Account' );
    &$edc( 'ectasid',      'eCTAS ID' );
    &$edc( 'ssn',          $sites{ $SITE }->{ 'ssnlabel' } );
    &$edc( 'zip',          $sites{ $SITE }->{ 'ziplabel' } );
    &$edc( 'phone',        'Phone' );
    &$edc( 'site',         'Site' );

    my @legend = (
                   {
                     'col'   => 'user',
                     'label' => 'EN',
                     'desc'  => 'Entry by'
                   },
                   {
                     'col'   => 'doctor',
                     'label' => 'MD',
                     'desc'  => 'Attending'
                   },
                   {
                     'col'   => 'resident',
                     'label' => 'RS',
                     'desc'  => 'Resident'
                   },
                   {
                     'col'   => 'drextender',
                     'label' => 'DE',
                     'desc'  => 'Doctor Extender'
                   },
                   {
                     'col'   => 'primarynurse',
                     'label' => 'RN',
                     'desc'  => 'Primary Nurse'
                   },
                   {
                     'col'   => 'extender',
                     'label' => 'NE',
                     'desc'  => 'Nurse Extender'
                   },
                   {
                     'col'   => 'chargenurse',
                     'label' => 'CN',
                     'desc'  => 'Charge Nurse'
                   },
                   {
                     'col'   => 'triagenurse',
                     'label' => 'TN',
                     'desc'  => 'Triage Nurse'
                   },
                   {
                     'col'   => 'regperson',
                     'label' => 'Reg',
                     'desc'  => 'Registered by'
                   },
                   {
                     'col'   => 'admdoc',
                     'label' => 'PC1',
                     'desc'  => IBEX::Escape::html_escape($sites{$SITE}->{'admdoc'})
                   },
                   {
                     'col'   => 'attdoc',
                     'label' => 'PC2',
                     'desc'  => IBEX::Escape::html_escape($sites{$SITE}->{'attdoc'})
                   },
                   {
                     'col'   => 'refdoc',
                     'label' => 'PC3',
                     'desc'  => IBEX::Escape::html_escape($sites{$SITE}->{'refdoc'})
                   },
                   {
                     'col'   => 'firstdoctor',
                     'label' => 'FD',
                     'desc'  => 'First Doctor'
                   },
                   {
                     'col'   => 'scribe',
                     'desc'  => 'Scribe'	
                   },
                   {
                     'col'   => 'care_coordinator',
                     'desc'  => 'Care Coordinator'	
                   },
                   {
                     'col'   => 'facilitycoder',
                     'label' => 'FC',
                     'desc'  => 'Facility Coder'
                   },
                   {
                     'col'   => 'profeecoder',
                     'label' => 'PC',
                     'desc'  => 'Profee Coder'
                   },
                 );

    my $caregiver_count;
    foreach ( @legend ) {
      if ( $self->_get_column_setting( $_->{ 'col' } ) ) {
      	my $col_name = $_->{'label'} || $_->{'desc'};
        push( @HD, $col_name );
        $caregiver_count++;
        ${ $LEGEND } .= $_->{ 'label' } . '=' . $_->{ 'desc' } . ' ' if($_->{'label'});
      }
    }

    if ( $caregiver_count > 0 ) {
      $sql = "SELECT num,init FROM drs WHERE site=$SITE";
      while ( my $href = $DB->select_rows( $sql ) ) {
        $DRSNAM{ $href->{ 'num' } } = $href->{ 'init' };
      }
    }

    push @HD, 'Triage' if ( $self->_get_column_setting( 'admitday' ) || $self->_get_column_setting( 'ibex' ) );

    &$edc( 'exitdate',   'Discharge Date' );
    &$edc( 'admitcode',  'Source', 'A', 'admitcs' );
    &$edc( 'ttranscode', 'Triage Transport', 6, 'ttrancs' );
    &$edc( 'exittype',   'Disposition Type', 'ET', 'exitcs' );
    &$edc( 'exitcode',   'Disposition', 'E', 'exitcs' );
    &$edc( 'follow',     'CallBack Status', 'AQ', 'callbackcs' );
    &$edc( 'cbreason',   'CallBack Reason', 'AP', 'callbackcs' );
    &$edc( 'dtranscode', 'Disposition Transport', 5, 'dtrancs' );
    &$edc( 'concode',    'Condition', 'D', 'concs' );

    my %ci_data;
    foreach my $key (keys %{$RP}) {
      if ($key =~ /^ci_(.+)$/) {
        $ci_data{$1} = 1;
      }
    }
    if (keys %ci_data) {
      my $ci_sort = $self->_get_ci_order($DB, $SITE);
      $self->{'ci_sort'} = $ci_sort if @{$ci_sort};
      foreach my $ci_code ( @{$ci_sort} ) {
        next unless $ci_data{$ci_code};
        my $key = 'ci_' . $ci_code;
        &$edc($key, $RP->{$key});
      }
    }

    &$edc( 'carebridge', 'CareBridge Status', 'ET', 'exitcs' );
    &$edc( 'admitarea',  'Admit Floor' );
    &$edc( 'admitroom',  'Admit Room' );
    &$edc( 'bilstatus',  'Facility Billing Status', 'AI', 'bilstatcs' );
    &$edc( 'bilstatus2', 'Profee Billing Status', 'BD', 'bilstatcs' );
    &$edc( 'dept',       'Department' );
    &$edc( 'ward',       'Area' );

    # Custom column for 'Usage' reports
    &$edc( 'timertime', 'Timer Time' );

    if ( $self->_get_column_setting( $LOSSEL ) or $self->_get_column_setting( 'los' ) ) {
      my $GRT = 'LOS';
      $GRT .= '+greet' if $LOSSEL eq 'gtime';
      push @HD, $GRT;
    }

    if ( $self->_get_column_setting( 'los' ) ) {
      delete $self->{'columns'}->{'selected'}->{'los'};
      $self->{'columns'}->{'selected'}->{$LOSSEL} = 1;
    }

    # Custom column for 'rules' report
    &$edc( 'attview', 'Mins to attending<BR>acknowledgement' );

    # Custom column for 'rules' report
    &$edc( 'rnview', 'Mins to primary nurse<BR>acknowledgement' );

    # Custom columns for Allergy/Drug interaction Override reports
    &$edc( 'dname',    'Drug Name' );
    &$edc( 'severity', 'SEVERITY' );
#    &$edc( 'combo_med_component', 'Combo Med Component' );

    if ( $self->_get_column_setting( 'fname' ) and $self->_get_column_setting( 'lname' ) ) {
      $self->{'columns'}->{'selected'}->{'mname'}  = 1;
      $self->{'columns'}->{'selected'}->{'suffix'} = 1;
    }

    $self->{'columns'}->{'selected'}->{'ageunits'} = 1 if $self->_get_column_setting( 'age' );

    push @HD, 'ibex' if $do_ibex eq 'Y';

    $self->set_header( \@HD );
    $self->set_column_type('Account', IBEX::Report::CHAR)        if ($self->_get_column_setting('acctnum'));
    $self->set_column_type('Medical Record', IBEX::Report::CHAR) if ($self->_get_column_setting('medrec'));
   	$self->set_column_type('Person ID', IBEX::Report::CHAR)      if ($self->_get_column_setting('person'));
   	$self->set_column_type('Race', IBEX::Report::AND_OR_SELECT)  if ($self->_get_column_setting('race'));
   	$self->set_column_type('Ethnicity', IBEX::Report::AND_OR_SELECT)  if ($self->_get_column_setting('ethnicity'));
   	$self->set_column_type('Gender Identity', IBEX::Report::AND_OR_SELECT)  if ($self->_get_column_setting('gender_identity'));
  }

# Method:  drill_output
#
# Purpose: Create a single row of the report table from a hash of data
#
# Params:  0: Data read from the 'hst' table + data (if any) from extras
#          1: Deprecated - Reference to a hash identifying which data items to display
#          2: Reference to a hash of drs table information containing the
#             following for the user:
#               - autoscroll
#          3: 'Y' or 'N' used to force 'ibex' column
#          4: Output class (1: 'data_row0', 0: 'data_row1')
#          5: Report name (eg, rep06)
#
# Returns: None.  Calls add_row in IBEX::Report to add the row
#
# TODO: Change 'Y' or 'N' on force ibex, make data_row code internal so the
#       calling program does not need to keep track of it
  sub drill_output {
    my ( $self, $DD, $unused, $DRS, $do_ibex, $ROW, $CUSTOM, $reportname ) = @_;
    my @ARR;

    # Add a caregiver name to the row
    my $doc = sub {
      my $FLD = shift;

      return if $self->_get_column_setting( $FLD ) !~ /\S/;

      push( @ARR, $DRSNAM{ $DD->{ $FLD } } );
    };

    # Add a provided field's data element if it is set to display
    my $trp = sub {
      my ( $FLD, $TYP ) = @_;

      return if $self->_get_column_setting( $FLD ) !~ /\S/;
      my $VAL = $DD->{ $FLD };
      push( @ARR, $VAL );
    };

    # Add a provided data element if it is set to display
    my $prt = sub {
      my ( $FLD, $VAL ) = @_;

      return if $self->_get_column_setting( $FLD ) !~ /\S/;
      push( @ARR, $VAL );
    };

    # Add custom codes
    my $rdc = sub {
      my ( $FLD, $TYP ) = @_;

      return if $self->_get_column_setting( $FLD ) !~ /\S/;

      push( @ARR, (($FLD eq 'carebridge' && $CDES{ $TYP }->{ $DD->{ $FLD } } && ($DD->{ $FLD } eq 'INPT' || $DD->{ $FLD } eq 'OBS')) ? 'Documentation supports ' : '') . $CDES{ $TYP }->{ $DD->{ $FLD } } );

      if ( $FLD eq 'bilstatus' ) {
        &$prt( 'bilstatusnotes', $DD->{ 'bilstatusnotes' } );
      }
      elsif ( $FLD eq 'bilstatus2' ) {
        &$prt( 'bilstatusnotes2', $DD->{ 'bilstatusnotes2' } );
      }
    };

    # Add demographics
    my $dem = sub {
      my ( $FLD, $TYP ) = @_;

      return if $self->_get_column_setting( $FLD ) !~ /\S/;

      my $code_data = IBEX::Demographics::get_demographics_by_type({'ibex'    => $DD->{ 'ibex' },
                                                                    'site'    => $DRS->{ 'site' },
                                                                    'type'    => $TYP,
                                                                    'triaged' => 'Y'});

      # sort the translated codes based upon the following sequence:
      # actives first, inactives next, and unmappables/descriptions last
      my (@acts, @inacts, @others, @all);
      foreach my $code ( @{$code_data} ) {
        if ( $CDES{ $TYP }->{ $code } =~ /\S/ ) {
          push @acts, $CDES{ $TYP }->{ $code };
        } elsif ( $CDES{ $TYP }->{'*' . $code} =~ /\S/ ) {
          push @inacts, $CDES{ $TYP }->{'*' . $code};
        } else {
          push @others, $code;
        }
      }
      @all = ((sort {lc $a cmp lc $b} @acts), (sort {lc $a cmp lc $b} @inacts), (sort {lc $a cmp lc $b} @others));
      if ( $TYP ne 'SX' ) {
        push @ARR, \@all;
      } else {
        push @ARR, $all[0];  
      }
    };
	
   # Full name display if requesting both first and last name as display
   # options, otherwise selectively build name if one or the other is
   # chosen.
    my $name_val = '';
    if ( $self->_get_column_setting( 'lname' ) and $self->_get_column_setting( 'fname' ) ) {
      $name_val = IBEX::HEADER::patname( $DD );
    }
    else {
      if ( $self->_get_column_setting( 'lname' ) ) {
        $name_val .= $DD->{ 'lname' };
      }
      if ( $self->_get_column_setting( 'fname' ) ) {
        $name_val .=
            $DD->{ 'fname' } . ' '
          . $DD->{ 'mname' } . ' '
          . $DD->{ 'suffix' };
      }
      $name_val =~ s/\s+$//;
    }
    push @ARR, $name_val;

    # Custom columns  (i.e. Auto and Manual Timer columns)
    $CUSTOM = [] unless ref( $CUSTOM ) eq ref [];
    foreach ( @{ $CUSTOM } ) {
      push @ARR, $DD->{ $_ } if /\S/;
    }

    if ( $self->_get_column_setting( 'gender' ) ) {
      &$prt( 'gender', IBEX::Patient::get_gender_map($DD->{ 'gender' }, $DD->{ 'gender_system' })->{'label'} );
    }

    $name_val = $DD->{ 'age' };
    if ( $name_val > 0 ) {
      $name_val .= $DD->{ 'ageunits' };
    }
    else {
      $name_val = '';
    }

    &$prt( 'age', $name_val, 'RIGHT' );
    &$prt( 'dob', $DD->{ 'dob' } );
    &$rdc( 'paycode',  'F' );
    &$rdc( 'language', 'L' );
    &$dem( 'race',     'R' );
    &$dem( 'ethnicity','EC' );
    &$dem( 'gender_identity',   'GI' );
	&$dem( 'sexual_orientation','SX' );
    &$prt( 'height', $DD->{ 'height' } );
    &$prt( 'weight', $DD->{ 'weight' } );
    &$prt( 'bmi',    $DD->{ 'bmi' } );
    &$rdc( 'feun',     'Z' );
    &$rdc( 'eun',      'Z' );
    &$prt( 'acuity', $DD->{ 'acuity' }, 'CENTER' );
    &$prt( 'complaint',    $DD->{ 'complaint' } );
    &$prt( 'present_prob', $DD->{ 'present_prob' } );
    &$prt( 'diagnosis', $DD->{ 'diagnosis' } );
    &$trp( 'medrec',  1 );
    &$trp( 'person',  1 );
    &$trp( 'custom_insurance_id',  1);
    &$trp( 'acctnum', 1 );
    &$trp( 'ectasid', 1 );
    &$trp( 'ssn',     1 );
    &$trp( 'zip',     1 );
    &$trp( 'phone',   1 );
    &$prt( 'site', $sites{ $DD->{ 'site' } }->{ 'name' } );
    &$doc( 'user' );
    &$doc( 'doctor' );
    &$doc( 'resident' );
    &$doc( 'drextender' );
    &$doc( 'primarynurse' );
    &$doc( 'extender' );
    &$doc( 'chargenurse' );
    &$doc( 'triagenurse' );
    &$doc( 'regperson' );
    &$trp( 'admdoc' );
    &$trp( 'attdoc' );
    &$trp( 'refdoc' );
    &$doc( 'firstdoctor' );
    &$doc( 'scribe' );
    &$doc( 'care_coordinator' );
    &$doc( 'facilitycoder' );
    &$doc( 'profeecoder' );

    if ( $self->_get_column_setting( 'admitday' ) || $self->_get_column_setting( 'ibex' ) ) {
      push( @ARR, $DD->{ 'ibex' } );
    }

    if ( $self->_get_column_setting( 'exitdate' ) ) {
      push( @ARR, $DD->{ 'exitdate' } );
    }

    &$rdc( 'admitcode',  'A' );
    &$rdc( 'ttranscode', 6 );
    &$rdc( 'exittype',   'ET' );
    &$rdc( 'exitcode',   'E' );
    &$rdc( 'follow',     'AQ' );
    &$rdc( 'cbreason',   'AP' );
    &$rdc( 'dtranscode', 5 );
    &$rdc( 'concode',    'D' );

    foreach my $ci_code ( @{$self->{'ci_sort'}} ) {
      my $key = 'ci_' . $ci_code;
      next unless exists $DD->{$key} ;
      &$prt($key, $DD->{$key});
    }

    if ( $self->_get_column_setting( 'carebridge' ) ) {
      $CDES{ 'ET' }->{ 'NONE' } = 'Documentation does not support selected Disposition type';
      $CDES{ 'ET' }->{ 'ERR' }  = 'Error encountered while running CareBridge';
      &$rdc( 'carebridge', 'ET' );
    }

    &$prt( 'admitarea', $DD->{ 'admitarea' } );
    &$prt( 'admitroom', $DD->{ 'admitroom' } );
    &$rdc( 'bilstatus',  'AI' );
    &$rdc( 'bilstatus2', 'BD' );
    &$rdc( 'dept',       'bed' );
    &$trp( 'ward' );

    # Custom column for 'Usage' reports
    &$prt( 'timertime', $DD->{ 'timertime' }, 1 );

    my $los_offset;
    if ( $self->_get_column_setting( $LOSSEL ) ) {
      push( @ARR, IBEX::Time::minutes_to_los( $DD->{ $LOSSEL } ) );
      $los_offset = $#ARR;
    }

    # Process custom column(s)
    &$prt( 'attview', $DD->{ 'attview' } );
    &$prt( 'rnview',  $DD->{ 'rnview' } );
    &$prt( 'dname',   $DD->{ 'dname' } );

    my %sev_name = (
      270 => 'MINOR',
      275 => 'UNDETERMINED',
      280 => 'MODERATE',
      290 => 'SEVERE',
      295 => 'CONTRAINDICATED',
    );
    if ( $self->_get_column_setting( 'severity' ) ) {
      &$prt( 'severity', $sev_name{$DD->{'severity'}} );
    }
    if ( $self->_get_column_setting( 'combo_med_component' ) ) {
      &$prt( 'combo_med_component', $DD->{'combo_med_component'} );
    }

    push( @ARR, $DD->{ 'ibex' } ) if ( $do_ibex eq 'Y' );
    
    foreach(@ARR) {
      my $new_val = IBEX::Escape::html_escape($_);
      if ($_ ne $new_val) {
        $new_val =~ s/&lt;(\/?(?:div|span|br))&gt;/<$1>/gim; # Keep certain supported HTML tags
        $_ = $new_val;
      }
    }

    my $new_row   = $self->add_row( @ARR );
    my $ibex_cell = $new_row->get_cell( 0 );

    # TODO: Change call to header or new so that autoscroll is set once instead of
    # recreated each time we make a row.
    my $autoscroll;
    if ( $DRS->{ 'autoscroll' } eq 'Y' ) {
      $autoscroll = ' onClick="location.replace(' . "'\#end'" . ')"';
    }

    if ( $los_offset ) {
      my $los_cell = $new_row->get_cell( $los_offset );
      if ( $los_cell ) {
        my $losval = $los_cell->get_eval_value();
        my $class  = 'grid_num';

        if ( $losval >= $sites{ $this_site }->{ 'staylong' } ) {
          $class = 'grid_staylong';
        }
        elsif ( $losval >= $sites{ $this_site }->{ 'staymed' } ) {
          $class = 'grid_staymed';
        }

        $los_cell->set_html_class( $class );
      }
    }

    if ( my $bookmark = $self->_get_column_setting('bookmark') ) {
      $ibex_cell->set_html_href('javascript:sendRequest(\'ibex3g.ibx?p=' . $DD->{'ibex'} .'\',bookmarkReturn)');
      my $style = ( index( $bookmark, $DD->{'ibex'} ) >= 0 ) ? '' : 'display:none';
      $ibex_cell->set_suffix('<span id="bookmark_' . $DD->{'ibex'} . '" class="bookmark" style="' . $style . '">&#223;</span>');
    }
    $ibex_cell->set_html_prefix(
      '<INPUT TYPE=RADIO NAME="ibex" VALUE="' . $DD->{ 'ibex' } . '"' . $autoscroll . ' >'
    );
  }
}

# Method:  _get_ci_order
#
# Purpose: Return the ordered custom indicator list
#
# Params:  0: db
#          1: site
#
# Returns: arrayref of ordered custom indicator list
sub _get_ci_order {
    my $self = shift;
    my $db   = shift;
    my $site = shift;

    require IBEX::CustomIndicators;
    my @ordered_list;
    my $ci_obj = IBEX::CustomIndicators->new($db, $site);
    my $ci_vals = $ci_obj->get_all_ci();
    foreach my $ind (sort {$ci_vals->{$a}->{'description'} cmp $ci_vals->{$b}->{'description'}} keys %{$ci_vals}) {
      push @ordered_list, $ind;
    }

    return \@ordered_list;
}

# Method:  _get_column_setting
#
# Purpose: Return the column setting
#
# Params:  0: column name
#          1: boolean to check only user selected fields
#
# Returns: column setting
sub _get_column_setting {
    my $self = shift;
    my $field = shift;
    my $selected = shift;

    if ($self->{'columns'}->{'selected'}->{$field}) {
        return $self->{'columns'}->{'selected'}->{$field};
    }
    if (!$selected) {
        return $self->{'columns'}->{'required'}->{$field};
    }
    return;
}

# Method:  _get_los_selection
#
# Purpose: Return the appropriate hst table column (gtime or losmins) to use
#          for retrieving a patient's LOS.
#
# Params:  0: Report name (eg, rep06)
#          1: org.opts scalar for the site
#
# Returns: The hst table column to use for LOS
sub _get_los_selection {
  my ( $rep, $opts ) = @_;

  # rep28 needs to automatically use greet time, regardless of setting
  return ( substr( $opts, 147, 1 ) eq 'Y' || $rep eq 'rep28' )
    ? 'gtime'
    : 'losmins';
}

# Method:  _get_report_parameters
#
# Purpose: Populate a given hash, passed by reference, with the information
#          specifying which columns should appear in a report
#
# Params:  0: Site root
#          1: User number
#          2: Reference to a hash identifying which data items to display
#
# Returns: A scalar representation of the column display criteria, if available
sub _get_report_parameters {
  my ( $root, $user, $RP ) = @_;

  my $repcols = $root . 'temp' . $IBEX::DIR . 'repcols$' . $user . '.txt';
  if ( open my $TX, $repcols ) {
    $repcols = <$TX>;
    close $TX;
  }
  else {
    $repcols = '';
  }

  foreach ( split( /&/, $repcols ) ) {
    my $NAM = ( split( /=/, $_, 2 ) )[0];

    if ( substr( $NAM, -2 ) eq 'rp' ) {
      $RP->{ substr( $NAM, 0, -2 ) } = 1;
    }
  }

  return $repcols;
}

# Method:  _set_report_parameters
#
# Purpose: Store the selected and required display columns for in the object
#          Save the selected display columns
#
# Params:  0: Site root
#          1: User number
#          2: Hashref of selected columns
#          3: Hashref of required columns
#
# Returns: none
sub _set_report_parameters {
    my $self = shift;
    my $root = shift;
    my $user = shift;
    $self->{'columns'}->{'selected'} = shift;
    $self->{'columns'}->{'required'} = shift;

    my $repcols = $root . 'temp' . $IBEX::DIR . 'repcols$' . $user . '.txt';
    if ( open my $TX, '>', $repcols ) {
        my @cols;
        foreach my $column ( @defaults ) {
            push( @cols, $column->[0] . 'rp=1' ) if $self->_get_column_setting($column->[0],1);
        }
        push( @cols, 'losrp=1' ) if $self->_get_column_setting('gtime',1) || $self->_get_column_setting('losmins',1);
        print $TX join( '&', @cols );
        close $TX;
    }
    return;
}

return 1;
