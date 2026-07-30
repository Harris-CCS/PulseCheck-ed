## Creates simple object to use for data access
##
## public method
##  new - creates class instance with properties
##
## private methods
##  none
##
package TPED::Parse::Map::Rule;

use strict;
use base 'TPED::Parse::Map';

## new() - create class instance
## 
## parameters 1
##   1. class ( TPED::Parse::Map::Rule )
##
sub new {
  my ( $class, %args ) = @_;
  my $self =   bless( {}, $class );

 $self->set( %args );

 return $self;

}

1;

__END__

