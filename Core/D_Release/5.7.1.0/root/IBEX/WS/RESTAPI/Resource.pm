## Package: IBEX::WS::RESTAPI::Resource;
##
## Purpose: Base class for IBEX::WS::RESTAPI::Resource objects
##
## Methods: handler
##
## Tests: IBEX_WS_RESTAPI_Patient.t

package IBEX::WS::RESTAPI::Resource;

use strict;

use Apache2::Const -compile => qw(:methods HTTP_METHOD_NOT_ALLOWED);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use IBEX::DB;
use IBEX::Patient;
use IBEX::WS::RESTAPI::Constants qw(:all);

# Default arguments load by $self->_init method
use constant DEFAULT_ARGUMENTS => { 'db' => undef };

## Method: new
##
## Purpose: Constructor
## Parameters:
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  return $self;

}

# Method:  db
# Purpose: IBEX:DB object used for database queries
#          
# Params:  0: IBEX::DB (optional)
# Returns: IBEX::DB
sub db {
  my ( $self, $db ) = @_;
  
  $self->{ 'db' } = $db if defined $db;
  
  # If DB handler is defined, verify it is still connected.
  if (defined $self->{ 'db' } && !$self->{ 'db'}->{ 'db' }->ping() ) {
    $self->{ 'db' } = IBEX::DB->create();  
  }
  
  return $self->{ 'db' };
}

sub body {
  my ($self, $r) = @_;
  
  my $content;
  while($r->read(my $buffer, 1024)) {
    $content .= $buffer;
  }
  
  return $content;
}

## Method:  errors
## Purpose: List of errors that occured during the
##          the last call to IBEX::WS::RESTAPI::Resource.
##
## Params:  None
## Returns: arrayref
sub errors {
  my ($self) = @_;

  return defined $self->{ errors } ? $self->{ errors } : [];
}


## Method: get_format
##
## Purpose: Determine the format to return the response as from the 
##          request's 'Accept' header value.
##          
## Params:  0: Apache2::RequestRec
## Returns: string
sub get_format {
  my ( $self, $r ) = @_;
  
  if (defined $r->headers_in->{ Accept }) {
    return $r->headers_in->{ Accept };
  }
  
  # No 'Accept' header is defined.
  return;
}

## Method: get_patient
##
## Purpose: Retrieve the IBEX::Patient object using the
##          patient's IBEX number
##          
## Params:  0: Patient's IBEX
## Returns: string
sub get_patient {
  my ( $self, $ibex ) = @_;
  
  my $pat = IBEX::Patient->new({ ibex => $ibex, idb => $self->db() });
  if (ref $pat eq 'IBEX::Patient' && $pat->ibex() ) {
    return $pat;  
  }
  
  # No match
  return;

}

## Method: has_errors
##
## Purpose: Returns true if object has errors
##          
## Params:  none
## Returns: boolean
sub has_errors {
   my $self = shift;
   
   if (@{ $self->errors() }) {
    return TRUE;
   }
   
   return FALSE;
}

## Method:  sections
## Purpose: Returns populated sections
##
## Params:  None
## Returns: arrayref
sub sections {
  my ($self) = @_;

  return defined $self->{ sections } ? $self->{ sections} : [];
}

## Method: _init
##
## Purpose: Intialize object with values from DEFAULT_ARGUMENTS constant.  If
#           no IBEX::DB is han
## Parameters: none
sub _init {
  my $self = shift;

  my $args_ref = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Unpack optional arguments and set defaults ...
  %{ $self } = ( %{ $self->DEFAULT_ARGUMENTS() }, %{ $args_ref } );
  
  # Set IBEX::DB value if not passed as argument
  unless (defined $self->db()) {
    $self->db( IBEX::DB->create() );
  }
  
  return;
}

# Method:  _add_error
# Purpose: Adds error message to Configuration::errors
# Params:  string
# Returns: Nothing
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ errors } ) {
    $self->{ errors } = [];
  }
  
  if (ref($error) eq 'ARRAY') {
    push @{ $self->{ errors } }, @{ $error };  
  } else {
    push @{ $self->{ errors } }, $error;  
  }

}

# Method:  _add_section
# Purpose: Adds section
# Params:  object
# Returns: Nothing
sub _add_section {
  my ( $self, $section ) = @_;
  
  if ( !defined $self->{ sections } ) {
    $self->{ sections  } = [];
  }
  
  push @{ $self->{ sections } }, $section;
  
}

# Method:  _reset_errors
# Purpose: Reset errors
# Params:  None
# Returns: Nothing
sub _reset {
  my $self = shift;
  
  $self->{ errors } = [];
  $self->{ sections } = [];
  
}

1;




