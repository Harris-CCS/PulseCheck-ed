use strict;

## Package: IBEX::WS::ERx::epcs_get_prescriber_status
##
## Purpose: Process and store the response data in the database
##
## Methods: new
##          store
##
package IBEX::WS::ERx::epcs_get_prescriber_status;

use base 'IBEX::WS::ERx';

## Method - new
##
## Purpose - base object creator
##
## Parameters - 1: database handle
##              2: org object for erx/epcs info
##              3: array of rcopia_usernames to check
##             
## Returns - object ref
##
sub new {
  my $class = shift;
  my $db = shift;
  my $params = shift;
  

  my $self = bless {'db' => $db, 'params' => $params}, $class;
  $self->_init( $params );
  
  return $self; 
}

  
## Method - status_description
##
## Purpose - get the description of the status for a status code
##
## Parameters - 0 - package specification
##              1 - code for a epcs status message
##             
## Returns - a reference an array of hashes containing the historical drug information
##
my %status = (
  # PulseCheck status codes
  'PC_BADUSERNAME' => 'Username is not valid for e-Prescribing of Controlled Substances',
  'PC_DEAMISMATCH' => 'No matching DEA Number in EPCS Grant Status list',
  
  # Dr. First status codes.
  'NOTENROLLED'   => 'Prescriber is not enrolled in EPCS',
  'INVITED'       => 'Prescriber is in the invited state in EPCS',
  'INVITEFAILED'  => 'Prescriber could not be invited because of some error',
  'INVITEPENDING' => 'Temporary state between NOTENROLLED and INVITED',
  'IDPFAILED'     => 'Prescriber failed the Identity proofing step in the registration process',
  'IDPVERIFIED'   => 'Prescriber’s identity has been verified however has not yet activated a TFA device.',
  'TOKENBOUND'    => 'Prescriber has completed Identity Proofing and is waiting to receive their IDP confirmation letter in the mail from Experian. ',
  'ENROLLED'      => 'Prescriber has entered their IDP confirmation ID and is enrolled in EPCS.' . "\n" . 
                     'The prescriber may send controlled substance prescriptions if they have an active Grant associated to an organization.' . "\n" .
                     'Prescriber grant management is handled via the LAC process.',
  'NPINOTFOUND'   => 'Prescriber does not exist in EPCS Gold',
  'DISABLED'      => 'Prescriber has been disabled and can no longer send CS prescriptions',
);
sub status_description {
  my ( $self, $code ) = @_;
  return $status{$code} || "Unknown EPCS status code '$code'";
}


## Method - store
##
## Purpose - get the display values of schedules from the idx table
##
## Parameters - 0 - package specification
##              1 - a reference to an 'response' hash
##             
## Returns - a reference an array of hashes containing the historical drug information
##
sub store {
  my ( $self, $resp ) = @_;
  
  $self->{'errors'} = [];
  my $site = $self->{'org'}->{'site'};
  if ( $resp->{'Status'} eq 'ok' ) {
    for my $status ( @{$resp->{'EPCSPrescriberStatusList'}->{'EPCSPrescriberStatus'}} ) {
      my $valid_dea;
      my $epcs_status = 'I';
      my $username = $status->{'Provider'}->{'Username'};
      
      if ( $status->{'Error'} ) {
        push @{$self->{'errors'}}, 'Username: ' . $username . ' -- Error: ' .  $status->{'Error'}->{'Text'};
        $self->{'db'}->execute(
          'UPDATE drs SET epcs_status=?, epcs_enrollment=? WHERE site = ? AND rcopia_username = ?',
          'I', 'PC_BADUSERNAME', $site, $username
        );
      }
      elsif ( $status->{'EPCSEnrollmentStatus'} ne 'ENROLLED' ) {
        $self->{'db'}->execute(
          'UPDATE drs SET epcs_status=?, epcs_enrollment=? WHERE site = ? AND rcopia_username = ?',
          'I', $status->{'EPCSEnrollmentStatus'}, $site, $username
        );
      }
      else {
        $self->{'db'}->execute(
          'UPDATE drs SET epcs_status=?, epcs_enrollment=? WHERE site = ? AND rcopia_username = ?',
          'I', 'PC_DEAMISMATCH', $site, $username
        );
        for my $grant ( @{$status->{'EPCSGrantList'}->{'EPCSGrant'}} ) {
          $self->{'db'}->execute(
            'UPDATE drs SET epcs_status=?, epcs_enrollment=? ' . 
            'WHERE site = ? AND rcopia_username = ? and dea = ?',
            substr( $grant->{'Status'}, 0, 1 ), $status->{'EPCSEnrollmentStatus'},
            $site, $username, $grant->{'DEANumber'}
          );
        }
      }
    }
    
  } elsif ( $resp->{'Status'} eq 'error' ) {
    push @{$self->{'errors'}}, 'Error response: ' . $resp->{'Error'}->{'Text'};
    
  } else {
    push @{$self->{'errors'}}, 'Bad/no response';
  }
}

1;
