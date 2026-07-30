use strict;

## Package: IBEX::LynxAPI
##
## Purpose: Create an object to call the Lynx web service and return a CPT code for the patient's visit,
##          or an error if calculation is not possible for one reason
##
## Methods: new             - creates a new IBEX::LynxAPI object
##          calculate_level - calculates the visit level for a patient by connecting to the Lynx web service
##          get_errors      - get a list of the errors for the object
##          get_status      - returns the status of the last calculation the object made
##          get_timeout_cpt - returns the cpt
##          lynx_error      - routine used to log errors
##          _add_error      - adds an error the the error array
##          _parse_datetime - parse the date/time stamp returned from Lynx
package IBEX::LynxAPI;

use DBI;
use HTTP::Request;
use LWP;
use Time::HiRes;
use XML::Simple;
use IBEX::OrgOptions;
use IBEX::Patient;
use IBEX::SOAP;
use IBEX::Time;

use constant HTTP_OK => 200;    ##HTTP returned an ok status

##Define the different types of errors
use constant TRANSPORT_ERROR_TYPE => 'transport';
use constant CALC_ERROR_TYPE      => 'calculation';

##This constant is used in SQL, which is why it is 1
##position higher than what you would see when using the typical
##Perl substr.
##Position of unknown/other gender mapping
use constant GENDER_MAP_ORG_OPTS => 94;
use constant EPOINT_DEBUG_MAP_ORG_OPTS => IBEX::OrgOptions::EPOINT_DEBUG() + 1;

our @errors = ();
## Method: new
##
## Purpose: creates a new IBEX::LynxAPI object
##
## Params: 0 - the current site
##         1 - the ibex number of the current patient
##
## Return: an IBEX::LynxAPI object
##
## Note: Nothing is returned if site and ibex are not sent.
##       If the patient does not have age, gender, and a presenting problem, errors are created
##         and get_errors should be checked before doing anything.
sub new {
  my $class = shift;
  my ( $site, $ibex ) = @_;

  return
    if !$site
      || !$ibex
      || $site =~ /\D/
      || $ibex =~ /\D/
      || length( $ibex ) != 14;

  require 'lib20.ibx';

  @errors = ();    ##reset errors
  my $self = {};
  $class = ref( $class ) || $class;
  bless $self, $class;

  my $db = DBI->connect( 'dbi:ODBC:ibex' );
  return unless $db;
  $db->{'ChopBlanks'} = 1;

  my $sql = 'select gender, gender_system, age, ageunits, ibex from %s where ibex=? and site=?';
  my $pat = $db->selectrow_hashref(sprintf($sql, 'pat'), undef, $ibex, $site);
  $pat = $db->selectrow_hashref(sprintf($sql, 'hst'), undef, $ibex, $site) unless $pat;

  return unless $pat;

  push @errors, 'To calculate a visit level, patient gender is required.' unless $pat->{ 'gender' };
  push @errors, 'To calculate a visit level, patient age is required.' unless $pat->{ 'age' };

  return if @errors;

  my $org = $db->selectrow_hashref(
    "select lynxaddr, lynxtimeout, lynxtries, lynx_uri, sitelic, svccs, visitsvc, root,
     substring(opts," . GENDER_MAP_ORG_OPTS . ",1) as gender_map,
     substring(opts, ". EPOINT_DEBUG_MAP_ORG_OPTS . ",1) as epoint_debug from org where site = $site" 
  );

  $self->{ 'nms' }        = $org->{ 'lynx_uri' };
  $self->{ 'ibex' }       = $pat->{ 'ibex' };
  $self->{ 'site' }       = $site;
  $self->{ 'retries' }    = $org->{ 'lynxtries' };
  $self->{ 'timeout' }    = $org->{ 'lynxtimeout' };
  $self->{ 'address' }    = $org->{ 'lynxaddr' };
  $self->{ 'sitelic' }    = $org->{ 'sitelic' };
  $self->{ 'root' }       = $org->{ 'root' };
  $self->{ 'root' } =~ s/\s+$//;

  my $pat_gender_code = IBEX::Patient::get_gender_code($pat->{'gender'}, $pat->{'gender_system'});
  if (IBEX::Patient::is_other($pat_gender_code) || IBEX::Patient::is_unknown($pat_gender_code)) {
    $self->{'gender'} = $org->{'gender_map'};
  } elsif (IBEX::Patient::is_female($pat_gender_code)) {
    $self->{'gender'} = IBEX::OrgOptions::LYNX_FEMALE;
  } elsif (IBEX::Patient::is_male($pat_gender_code)) {
    $self->{'gender'} = IBEX::OrgOptions::LYNX_MALE;
  } else {
    $self->{'gender'} = ''; # If this happens something is seriously wrong with gender setup in the database.
  }

  $self->{ 'age' } = IBEX::Age::daysold( $pat->{ 'age' }, $pat->{ 'ageunits' } );
  $self->{ 'epoint_debug' } = $org->{ 'epoint_debug' };
  return $self;
}

## Method: calculate_level
##
## Purpose: calculates the visit level for a patient by connecting to the Lynx web service
##
## Params: 0 - a reference to an array of presenting problems
##         1 - a reference to an array of calculator items (Nursing Assessment count, Order Management, etc.)
##         2 - a reference to a hash of hashes of medication information, keyed off of losecs
##         3 - the critical care time in minutes
##
## Return: A reference to a list of CPTs, or a scalar if an error was encountered.
##         If an error was encountered, scalar return is '0'.
##         If no errors were encountered, the first value in the list is the
##         Visit Level CPT and the CPTs that follow are infusion/injection CPTs
##
## Note: the best way to call this would be: if($apiobject->calculate_level(\@probs, \@items)) {...} else{ $errs = $apiobject->get_errors(); ...}
sub calculate_level {
  my( $self, $pres_probs, $calc_items, $meds, $critical_care_time ) = @_;

  return unless $self->{'ibex'};

  unless ( @{$pres_probs} ) {
    $self->_add_error( "To calculate a visit level, at least one presenting problem is required." );
    return 0;
  }

  ##the web service needs a string of comma-delimited problems and calculator items
  my $calc_list = join ',', @{$calc_items};

  my $trans_id = $self->{'ibex'} . Time::HiRes::time();## Append the time to make sure we don't get the same ID  
  my $start_date_time = IBEX::Time::injection_infusion_date_times($self->{'ibex'});

  my $s = IBEX::SOAP->new(
                           uri     => $self->{'nms'},
                           service => $self->{'address'},
                           timeout => $self->{'timeout'},
                           retries => $self->{'retries'},
                         );

  my $data = {
               'Message' => {
                              'TransactionID' => $trans_id,
                              'Facility'      => { 'ExternalCode' => $self->{'sitelic'} . '.' . $self->{'site'} },
                              'Patient'       => {
                                             'UID'       => $self->{'ibex'},
                                             'Sex'       => $self->{'gender'},
                                             'AgeInDays' => $self->{'age'},
                                           },
                              'Visit' => {
                                           'Type'            => 'ED',
                                           'CodeSet'         => 'TypeA',
                                           'CalculatorItems' => $calc_list,
                                           'StartDateTime'   => $start_date_time,
                                           'CrCareMinutes'   => $critical_care_time =~ /^\d+$/ ? $critical_care_time : '',
                                         },
                            }
             };

  foreach ( @{$pres_probs} ) {
    push @{ $data->{'Message'}->{'Visit'}->{'Problem'} }, { 'LynxID' => $_ };
  }

  foreach ( values( %{$meds} ) ) {
    my $med_data = {
      'IVType'        => $_->{'iv_type'},
      'IVSite'        => $_->{'iv_site'},
      'StartDateTime' => $_->{'start_time'},
    };

    # TODO: When more types are supported, they will be put into a lookup table
    # that defines how these elements are added/removed
    if ($_->{'iv_type'} ne 'Injection') {
      $med_data->{'StopDateTime'} = $_->{'stop_time'};
    }
    if ($_->{'iv_type'} ne 'Hydration') {
      $med_data->{'Medication'} = { 'Name' => $_->{'med_name'} };
    }
    push(@{$data->{'Message'}->{'IV'}}, $med_data);
  }

  my $xml = $s->create_xml_string($data);
  my $result = $s->call('Calculate' => {'request' => $xml});
  if ($self->{ 'epoint_debug' } eq IBEX::OrgOptions::YES() ) {
    my $debug_file = $self->{'root'} . 'Temp\\' . $self->{'ibex'} . '_EPT_request_response.xml';
    open (my $output, ">", $debug_file) or die "Cannot open $debug_file: $!";
    print $output "<EPTRequestResponseXML>\n";
    print $output "$xml\n\n";
    print $output "$s->{'last_response'}\n";
    print $output "</EPTRequestResponseXML>";
    close $output;
  }
  my @errors = @{$s->get_errors()};
  foreach(@errors) {
    lynx_error($self->{'root'}, $self->{'site'}, $_, TRANSPORT_ERROR_TYPE);
  }

  # If we timed out, we want to send the hidden svc back
  return [ {'cpt'=>$self->get_timeout_cpt()} ] if $s->timed_out();

  if ( !$result->{'Procedure'} ) {
    if ( !$result->{'Edits'}->{'Edit'} ) {
      $self->_add_error('Invalid XML returned from web service.');
    }
    else {
      $self->_add_error( $result->{'Edits'}->{'Edit'}->{'Message'} );
    }
    return 0;
  } elsif ( $result->{'Edits'}->{'Severity'} ) {
    $self->_add_error( $result->{'Edits'}->{'Edit'}->{'Message'} );
    return 0;
  } else {
    if ( $result->{'TransactionID'} ne $trans_id ) {
      $self->_add_error( 'Calculation Error: [Invalid TransactionID returned]. Please try again.' );
      return 0;
    }

    # Return a reference to a list of CPTs.  Visit Level CPTs are in the
    # 992xx range, and infusion/injection CPTs are in the 963xx and 907xx
    # range.  Sort them in descending order so that the single Visit Level
    # CPT is first.
    $result->{'Procedure'} = [ $result->{'Procedure'} ] if ( ref $result->{'Procedure'} ne ref [] );
    
    my @cpts;
    foreach my $procedure (sort { $b->{'CPT'} <=> $a->{'CPT'} } @{$result->{'Procedure'}}) {
      push @cpts, {
        'charge_date' => _parse_datetime($procedure->{'StartDateTime'}), 
        'cpt'         => $procedure->{'CPT'},
        'modifier'    => $procedure->{'Modifiers'},
        'units'       => $procedure->{'Units'},
      };
    }
    
    return \@cpts;
  }
}

## Method: get_errors
##
## Purpose: get a list of the errors for the object
##
## Params: none
##
## Return: list of errors
##
## Note: This method can be called with an IBEX::LynxAPI object to return the object's errors or
##         statically to return the errors that came up when failing to create the object
sub get_errors {
  my $self = shift;

  return $self ? @{ $self->{ 'errors' } || [] } : @errors;
}

## Method: get_status
##
## Purpose: returns the status of the last calculation the object made
##
## Params: none
##
## Return: the status of the last calculation (OK or ERR as of 12/17/07)
sub get_status {
  my $self = shift;
  return $self->{ 'status' };
}

## Method: get_timeout_cpt
##
## Purpose: returns the timeout cpt
##
## Params: none
##
## Return: the cpt for the hidden timeout nursing level
sub get_timeout_cpt {
  my $self = shift;
  
  require 'lib57.ibx';
  
  return IBEX::Coding::TIMEOUT_CPT();
}

## Method: lynx_error
##
## Purpose: routine used to log errors
##
## Params: 0 - $root
##         1 - current site
##         2 - Error string
##         3 - type of error (currently, should be either 'transport' or 'calculation')
##
## Return: None
sub lynx_error {
  my ( $root, $site, $error, $type ) = @_;

  if ( open my $LOG, ">>$root\\inc\\$site\\lynxerror.log" ) {
    my $currtime = time();
    my $errorxml = <<XML;
<lynxerror>
  <timestamp>
    $currtime
  </timestamp>
  <error type="$type">
    $error
  </error>
</lynxerror>
XML

    print $LOG "$errorxml\n";
    close $LOG;
  }
}

## Method: _add_error
##
## Purpose: adds an error the the error array
##
## Params: 0 - error string to be added
##
## Return: none
sub _add_error {
  my $self  = shift;
  my $error = shift;

  push @{ $self->{ 'errors' } }, $error;
}

## Method: _parse_datetime 
##
## Purpose: Parse the date/time stamp returned from Lynx
##
## Params: 0 - The date/time in the form MM/DD/YYYY HH:MM
##
## Return: an ibex number-formatted timestamp
##
## Note: This routine is NOT object-oriented
sub _parse_datetime {
  my $date_time = shift;
  
  my ($mon, $day, $year, $hour, $min) = split /\D/, $date_time;
  
  ## Just in case they send us 7/4/2012 instead of 07/04/2012, sprintf!
  return sprintf('%4d%02d%02d%02d%02d', $year, $mon, $day, $hour, $min);
}

1;
