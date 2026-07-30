## TPED::Patient - creates patient object 
##
package TPED::Patient;

use strict;
use base 'TPED';
use TPED::Exception;
use Scalar::Util qw(blessed);

## new() - object constructer
## 
## parameters - 2 
##   1. class "TPED::Patient" 
##   2. hash
##     a. ibex    - patient ibex number
##     b. acctnum - patient account number
##
## return
##  1. success -  TPED::Patient instance "object" if successful 
##  2. failure -  dies and sends TPED::Exception "object" 
##    * TPED::Exception will have one public access method error_message()
## 
sub new {
  my ( $class, %args ) = @_;

  unless( ( exists $args{ 'ibex' } && $args{ 'ibex' } =~ /\S/ ) || 
          ( exists $args{ 'acctnum' } && $args{ 'acctnum' } =~ /\S/ ) ) {
             die TPED::Exception->new( 'message' => __PACKAGE__.'::new() - missing parameter acctnum or ibex' );
  }
  
  return bless( \%args, $class );
}

## DESTROY() - destroys object
##
## parameters 1
##   1. object
##
## no return
##
sub DESTROY {
  my ( $self ) = @_;
  $self = undef;
}

1;
