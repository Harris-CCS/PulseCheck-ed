## TPED::Exception - error handling for TPED classes
##
package TPED::Exception;

use strict;
use TPED;
use base 'TPED';
use base 'Exporter';

our @EXPORT = qw( error_message );
 
## new() - constructor creates instance of class and assigns property key/values
##
## parameters 2
##   1. object
##   2. hash
##     a. error_message - error message from caller()
##
## returns object
##
sub new {
  my ( $class, %args ) = @_;
  my $self = bless( {}, $class );

 $self->_set( %args );

  return $self;
}

## error_message() - returns error message object property value
##
## parameters 1
##   1. object
##
## returns 'error_message' property value 
##
sub error_message {
  my ( $self ) = @_;

  return ( exists $self->{ 'error_message' } ? $self->{ 'error_message' } : undef ); 
}

## _set() - sets object property values
##
## parameters 2
##   1. object
##   2. hash ( key/value pairs to be set )
##     error_message - value
##
## no return 
##
sub _set {
  my ( $self, %args ) = @_;

  ## assign args hash key/values to object properties
  ##
  for my $key ( %args ) {
     $self->{ $key } = $args{ $key };
  }
}

1;
