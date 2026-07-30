## Package: IBEX::Timers
##
## Purpose: Handle timers in PulseCheck
##
## Methods: new
##          create_auto_timer
##          load_all_auto_timers
##          load_all_manual_timers
##          medication_timers
##          _check_params
##          _check_timer_existence
##          _load_all_timers
##
## Tests: IBEX_Timers.t
package IBEX::Timers;
use strict;

use IBEX::Time;
use IBEX::Transaction;


use constant {
               ## List the available timers with the following:
               ##   desc - timer description/trx.name
               ##   service - trx.service number
               ##   before_triage - timer starts before triage (trxdate required)
               ##   can_have_many - timer can occur multiple times
               AMBULANCE         => { 'desc'    => 'Time of Ambulance',
                                      'service' => 2,
                                      'before_triage' => 1 },
               ADT_MATCH         => { 'desc'    => 'Time to ADT Match',
                                      'service' => 3 },
               BED               => { 'desc'    => 'Time to Bed',
                                      'service' => 10 },
               CALL_IN           => { 'desc'    => 'Time of Call In',
                                      'service' => 6,
                                      'before_triage' => 1 },
               CARE_COORD_DONE   => { 'desc'    => 'Time to Care Coordinator Done',
                                      'service' => 27 },
               CARE_COORD_REQ    => { 'desc'    => 'Time to Care Coordinator Requested',
                                      'service' => 26 },
               CARE_COORDINATOR  => { 'desc'    => 'Time to Care Coordinator Assigned',
                                      'service' => 25 },
               DISPO             => { 'desc'    => 'Time to Disposition',
                                      'service' => 30 },
               DOCTOR            => { 'desc'    => 'Time to Doctor',
                                      'service' => 20 },
               DR_EXTENDER       => { 'desc'    => 'Time to Doctor Extender',
                                      'service' => 21 },
               EXTENDER          => { 'desc'    => 'Time to Extender',
                                      'service' => 23 },
               FULL_TRIAGE       => { 'desc'    => 'Time to Full Triage',
                                      'service' => 4 },
               GREET             => { 'desc'    => 'Time of Greet',
                                      'service' => 1,
                                      'before_triage' => 1 },
               NAME_INDICATOR    => { 'desc'    => 'Name Indicator',
                                      'service' => 41,
                                      'can_have_many' => 1 },
               NURSE             => { 'desc'    => 'Time to Nurse',
                                      'service' => 24 },
               PATIENT_INDICATOR => { 'desc'    => 'Patient Indicator',
                                      'service' => 40,
                                      'can_have_many' => 1 },
               PATIENT_REG       => { 'desc'    => 'Patient being registered',
                                      'service' => 7 },
               REGISTRATION      => { 'desc'    => 'Time to Registration',
                                      'service' => 0 },
               RESIDENT          => { 'desc'    => 'Time to Resident',
                                      'service' => 22 },
               SECOND_DOCTOR     => { 'desc'    => 'Time to Second Doctor',
                                      'service' => 16614 },
               STEP_2_TRIAGE     => { 'desc'    => 'Time to Step 2 Triage',
                                      'service' => 5 },

               ## Now list the service types
               AUTO_TIMER_TYPE => 'S',
               MANUAL_TIMER_TYPE => 'T',
             };

use constant AUTO_TIMER_LIST => [AMBULANCE,
                                 ADT_MATCH,
                                 BED,
                                 CALL_IN,
                                 CARE_COORD_DONE,
                                 CARE_COORD_REQ,
                                 CARE_COORDINATOR,
                                 DISPO,
                                 DOCTOR,
                                 DR_EXTENDER,
                                 EXTENDER,
                                 FULL_TRIAGE,
                                 GREET,
                                 NAME_INDICATOR,
                                 NURSE,
                                 PATIENT_INDICATOR,
                                 PATIENT_REG,
                                 REGISTRATION,
                                 RESIDENT,
                                 SECOND_DOCTOR,
                                 STEP_2_TRIAGE,
                                ];

use constant TIMER_TYPE_LIST => [AUTO_TIMER_TYPE,
                                 MANUAL_TIMER_TYPE,
                                ];

# This constant is used by the rules engine
use constant system_timer_service => { map { $_->{'desc'} => $_->{'service'} } @{AUTO_TIMER_LIST()} };

## Method: new
##
## Purpose: Create a new IBEX::Timers object
##
## Parameters: 0 - a hash reference which should contain:
##             db      - an IBEX::DB object,
##             patient - a hash reference with patient information,
##             user    - a hash reference with user num or a scalar that's a user number
##
## Returns: an IBEX::Timers object
sub new {
  my ($class, $params) = @_;

  _check_params($params);

  my $self = {};
  %{$self} = %{$params};

  if (ref($self->{'user'}) && ($self->{'user'} =~ /HASH/)) {
    $self->{'user'} = $self->{'user'}->{'num'};
  }

  bless $self, $class;

  ## Set the stored timers to blank
  $self->{'timers'} = {map { $_ => {} } @{TIMER_TYPE_LIST()}};
  $self->{'loaded_timers'} = {};

  return $self;
}

## Method: create_auto_timer
##
## Purpose: Create an auto timer trx entry for a patient
##
## Parameters: 0 - a hash reference with the following:
##               timer   - the IBEX::Timers constant used to represent a timer
##               trxdate - timestamp for the start of the auto timer (required when doing "Time of" timers)
##
##               The following values are not needed if called in an OO manner
##               db      - an IBEX::DB handle
##               patient - a hash reference with patient info, including site and IBEX
##               user    - user number or reference to user hash with num set
##
## Returns: losecs of the trx entry, undef when no entry is made
sub create_auto_timer {
  my $self;

  if (ref $_[0] eq __PACKAGE__) {
    $self = shift;
  }

  my $params = shift;

  die 'Missing timer' unless exists $params->{'timer'};

  ## if we don't have $self, we'll make one
  if (! defined $self) {
    $self = __PACKAGE__->new($params);
  }


  ## Most of the auto timers should only have one entry, so check trx for them
  ## and don't try to insert if we find one.
  return if !exists $params->{'timer'}->{'can_have_many'} &&
            $self->_check_timer_existence(AUTO_TIMER_TYPE, $params->{'timer'}->{'service'});

  ## Create the hash with info for the transaction
  my %trx_info = ('name' => $params->{'timer'}->{'desc'},
                  'type' => AUTO_TIMER_TYPE,
                  'service' => $params->{'timer'}->{'service'},
                 );

  ## The "Time of" timers occur before triage, so we need to know when they happened
  if (exists $params->{'timer'}->{'before_triage'}) {
    die "Missing trxdate for '$params->{'timer'}->{'desc'}'" unless exists $params->{'trxdate'};
    $trx_info{'trxdate'} = $params->{'trxdate'};
    $trx_info{'thrudate'} = substr $self->{'patient'}->{'ibex'}, 0, 12;
  }
  else {
    $trx_info{'trxdate'} = substr $self->{'patient'}->{'ibex'}, 0, 12;
    $trx_info{'thrudate'} = IBEX::Time::timestamp_no_seconds();
  }

  ##The mins for an auto timer should never be zero, so set it to one if it actually is zero.
  $trx_info{'mins'} = IBEX::Time::diff_minutes($self->{'patient'}->{'ibex'}, $trx_info{'thrudate'}) || 1;

  ## Create the timer and cache it
  my $losecs = IBEX::Transaction::add_transaction($self->{'db'}, $self->{'patient'}->{'site'}, $self->{'patient'}->{'ibex'},
                                                  $self->{'user'}, $self->{'patient'}, \%trx_info);

  $self->{'timers'}->{AUTO_TIMER_TYPE()}->{$params->{'timer'}->{'service'}} = $losecs;
  return $losecs;
}

## Method: load_all_auto_timers
##
## Purpose: Get and store the auto timers a patient has
##
## Parameters: None
##
## Returns: Nothing, but sets $self->{'timers'}->{AUTO_TIMER_TYPE} with
##            the auto timers found
sub load_all_auto_timers {
  my $self = shift;

  $self->_load_all_timers(AUTO_TIMER_TYPE);

  return;
}

## Method: load_all_manual_timers
##
## Purpose: Get and store the manual timers a patient has
##
## Parameters: None
##
## Returns: Nothing, but sets $self->{'timers'}->{MANUAL_TIMER_TYPE} with
##            the manual timers found
sub load_all_manual_timers {
  my $self = shift;

  $self->_load_all_timers(MANUAL_TIMER_TYPE);

  return;
}

## Method: medication_timers
##
## Purpose: Gather the 'Time to <name>' for entries in Medication Services groups.
##          These will have service codes that  are in the range 1000..1999.
##
## Parameters: 0 - $ROOT
##
## Returns: a hash reference with $timer_name => $timer_service
##
## Note: If this is ever made site dependent, the Rules Engine will require update.
sub medication_timers {
  if (ref $_[0] eq __PACKAGE__) {
    shift;
  }

  my $root = shift;
  my %timer;

  if (open my $med_timers_file, '<', $root . $IBEX::DIR . 'inc' . $IBEX::DIR . '1' . $IBEX::DIR . 'medsvc.grps') {
    while (<$med_timers_file>) {
      my ( $service, $status, $name ) = split /\|/;
      if ( $status eq 'A' ) {
        $timer{ $name } = $service;
      }
    }
    close $med_timers_file;
  }

  return \%timer;
}

## Method: _check_params
##
## Purpose: Check to make sure the passed-in parameters have the required values
##
## Parameters: 0 - a hash reference which should contain:
##             db      - an IBEX::DB object,
##             patient - a hash with patient information, including site and ibex
##             user    - a hash with user information or a scalar that's a user number
##
## Returns: Nothing
##
## Note: If any of the required parameters don't exist in the hash, it will die
sub _check_params {
  my $params = shift;

  unless (ref $params eq ref{} &&
          exists $params->{'db'} &&
          exists $params->{'patient'} &&
          exists $params->{'patient'}->{'ibex'} &&
          exists $params->{'patient'}->{'site'} &&
          exists $params->{'user'}) {
    die "Missing parameters: db - [$params->{'db'}], " .
        "ibex - [$params->{'patient'}->{'ibex'}], " .
        "site - [$params->{'patient'}->{'site'}], " .
        "user - [$params->{'user'}]";
  }

  return;
}

## Method: _check_timer_existence
##
## Purpose: Check to see if a particular timer already exists for a patient
##
## Parameters: 0 - a timer type (auto or manual)
##             1 - a timer service
##
## Returns: 1 if the particular type and service timer already exists, undef otherwise
sub _check_timer_existence {
  my ( $self, $timer_type, $timer_service) = @_;

  ## Check our cache first
  return $self->{'timers'}->{$timer_type}->{$timer_service} if exists $self->{'timers'}->{$timer_type}->{$timer_service};
  # No additional Sql check is needed if a load all operation was done.
  return 0 if $self->{'loaded_timers'}->{$timer_type};

  my $losecs = $self->{'db'}->select_row('SELECT losecs FROM trx WHERE ibex = ? AND site = ? AND type = ? AND service = ?',
                                          $self->{'patient'}->{'ibex'}, $self->{'patient'}->{'site'},
                                          $timer_type, $timer_service
                                         )->{'losecs'};

  ## Store the timer losecs in the cache
  $self->{'timers'}->{$timer_type}->{$timer_service} = $losecs;

  return $self->{'timers'}->{$timer_type}->{$timer_service};
}

## Method: _load_all_timers
##
## Purpose: Get and store the timers a patient has
##
## Parameters: 0 - the type of timer (auto or manual)
##
## Returns: Nothing, but sets $self->{'timers'}->{$timer_type} with
##            the timers found
sub _load_all_timers {
  my $self = shift;
  my $timer_type = shift;

  $self->{'timers'}->{$timer_type} = {}; ##clear the timers in the list

  my $sql = "select service from trx where status = 'A' and ibex = ? and site = ? and type = ?";
  while (my $res = $self->{'db'}->select_rows($sql, $self->{'patient'}->{'ibex'}, $self->{'patient'}->{'site'}, $timer_type)) {
    $self->{'timers'}->{$timer_type}->{$res->{'service'}} = 1;
  }

  $self->{'loaded_timers'}->{$timer_type} = 1; ## keep a flag that we've already loaded the timers

  return;
}

1;
