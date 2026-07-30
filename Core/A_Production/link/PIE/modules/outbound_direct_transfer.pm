use strict;

## Package: outbound_direct_transfer
##
## Purpose: POE component to monitor PulseCheck outbound direct queue for trigger files
##          and convert them to XML.
##
## Methods: doctor
##          get_doctor
##          load_doctor
##          process_trigger
##          validate
##          _call_convert
##
## Test: TransferTool_outbound_direct_transfer.t

package outbound_direct_transfer;

use POE;
use File::Basename;
use Scalar::Util qw(blessed);
use XML::Simple;

use IBEX::Drs;
use TransferTool::Constants qw(:all);
use TransferTool::Util qw(is_blank);

use base 'generic_transfer';

# Settings in the interface options page determine is these fields are
# required or not. Key is the option, value is the patient field that is
# required. e.g. key: require_medrec, value: medrec
use constant { REQUIRED_FIELDS => {} };

# Default arguments
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->TransferTool::POE::Queue::DEFAULT_ARGUMENTS() } };

# Error messages
use constant {
  ERROR_MISSING_FILENAME => 'PulseCheck trigger file is empty or not defined.',
  ERROR_FILE_DOES_NOT_EXIST  => 'PulseCheck trigger file (%s) does not exist.',
  ERROR_UNABLE_DETERMINE_DOCTOR =>
      'Unable to determine doctor from file %s',
  ERROR_DOCTOR_ID_NOT_INTEGER => 'Doctor id is not an integer (%s).',
  ERROR_INVALID_DOCTOR_ID => 'Invalid doctor id (%s).',
  ERROR_INVALID_XML => 'PulseCheck trigger file (%s) is not a valid XML file (%s).',
};

## Method: doctor (read only)
## Purpose: IBEX::Drs object to retrieve patient
##          data use to populate trigger XML.
##
## Params:  none
## Returns: IBEX::Drs
sub doctor {
    my ( $self ) = @_;
    
    return $self->{'doctor'};
}

## Method:  get_doctor
## Purpose: Parses trigger file for IBEX.drs.num
##
## Params:  trigger filename
## Returns: IBEX.drs.num
sub get_doctor {
    my ( $self, $filename ) = @_;

    # Check for valid filename
    if ( is_blank($filename) ) {
        $self->log( ERROR_MISSING_FILENAME() );
        return;
    }
    elsif ( !-e $filename ) {
        $self->log( sprintf( ERROR_FILE_DOES_NOT_EXIST(), $filename ) );
        return;
    }

    # Create parser
    my $parser = new XML::Simple(
        'KeyAttr'       => '',
        'KeepRoot'      => TRUE(),
        'SuppressEmpty' => TRUE()
    );

    # Parse XML and return hashref
    my $raw;
    eval { $raw = $parser->XMLin($filename); };
    if ($@) {
        $self->log( sprintf( ERROR_INVALID_XML(), $filename, $@ ) );
        return;
    }
    
    # Verify doctor id is defined
    my $doctorid = $raw->{'message'}->{'senderUserId'};
    if ( !defined($doctorid) || $doctorid !~  /^\d+$/) {
        $self->log( sprintf( ERROR_DOCTOR_ID_NOT_INTEGER(), defined($doctorid) ? $doctorid : "UNDEFINED" ) );
        return;    
    }
   
    return $doctorid;
}

## Method:  patient
## Purpose: Overrides parent patient method and throws
##          an error.  This class does not implement.
##
## Parameters: None
##
## Returns:    error message
sub patient {
    my $self = shift;

    die "outbound_direct_transfer does not have a patient method.";
}

## Method:  process_trigger
## Purpose: Responsible for preliminary processing of the trigger
##         (setup message id, check initial values, etc ...)
##         If successful, it returns null.  In the event of a
##         an error, an error message is returned.
##
## Parameters: 1: PulseCheck trigger hashref
##
## Returns:    error message
sub process_trigger {
    my ( $self, $heap, $trigger ) = @_;

    # Get doctor number from trigger XML file
    my $doctor = $self->get_doctor( $trigger->{filename} );
    if ( !defined $doctor ) {
        return sprintf(
            ERROR_UNABLE_DETERMINE_DOCTOR(),
            is_blank($trigger->{filename}) ? "UNDEFINED" : basename( $trigger->{filename} )
        );
    }

    # Load doctor object using doctor number
    if ( $self->load_doctor($doctor) == FAILURE() ) {
        return sprintf( ERROR_INVALID_DOCTOR_ID(), $doctor );
    }

  # Add initial entry to touchpoint.pie_hl7_log
  # Use absolute value for site in case of negative value (indicating an inactive patient)
  # create a new message id unless this is a staging file being reprocessed
  #
  # NOTE: $trigger->{ stage_file } has not yet been set when process_trigger()
  #   is called. However, the value of $trigger->{ filename } 
  #   IS EQUIVALENT TO $trigger->{ stage_file } if we are reprocessing
  #   a staging file; this is why $heap->{ $trigger->{ filename } } can
  #   be used to see if there is an existing message id under which
  #   we should log messages related to the reprocessing of a staging file.
  #
  $trigger->{ message_id } = defined $heap->{ message_ids }->{ $trigger->{ filename } }  ?  $heap->{ message_ids }->{ $trigger->{ filename } }  :  $self->logger()->create_message_id(
        {   'site'        => $self->doctor()->get_field('site'),
            'path'        => $self->alias(),
            'instance_id' => $self->instance(),
        }
    );

    return;
}

## Method:  load_doctor
## Purpose: Loads the IBEX::Drs object for the given drs.num
##
## Params:  drs.num
## Returns: boolean
sub load_doctor {
    my ( $self, $num ) = @_;
    
    eval{ $self->{doctor} = IBEX::Drs->new($num) };
    
    # If error occurs, return failure 
    # and reset doctor object
    if ($@) {
        $self->{doctor} = undef;
        return FAILURE();
    }
    
    return SUCCESS();
}

## Method:  update_staging_file_pie_hl7_log_entry
## Purpose: update pie_hl7_log with newly-entered
##          patient account number & medical record
##          number
##
## Parameters: none
##
## Returns:    nothing
sub update_staging_file_pie_hl7_log_entry {
  my $self = shift;

  # override parent method:
  # outbound direct is not tied to a patient
  # so don't try to update the pie_hl7_log
  # with patient account number & medical
  # record number

  return;
}

## Method:  validate
## Purpose: Verifies interface has all required values defined
##          and correctly configured.  If any value is not defined,
##          correctly, an error message will be added to the
##          generic_transfer::errors() array
## Params:  None
## Returns: boolean
sub validate {
    my ($self) = shift;

    return $self->TransferTool::POE::Queue::validate();
}

## Method:  _call_convert
## Purpose: Overrides parent _call_convert and populates doctor
##          instead of patient
## Params:  1: module
##          2: trigger hashref
##
## Returns: xml trigger hashref
sub _call_convert {
  my ($self, $module, $trigger) = @_;
  
  # Convert PulseCheck trigger to XML
  return $module->convert(
    doctor             => $self->doctor(),
    pulsecheck_trigger => $trigger->{ stage_file },
    message_id         => $trigger->{ message_id },
  );
  
}

1;

