package TBuilder::Utils::AutoLoader;
use strict;
use vars qw($AUTOLOAD);
use Scalar::Util qw(weaken);

# by convention use upper case letters for var names
sub AUTOLOAD {
  my $self = shift;

  my $deb = $AUTOLOAD;
  return if $AUTOLOAD =~ /::DESTROY$/;
  $AUTOLOAD =~ s/^.*::(.*)$/$1/;

  # make sure the instance variable was defined in _init
  # in order to avoid typos and invalid stuff
  unless ( exists $self->{ uc( $AUTOLOAD ) } ) {
    die 'Instance variable undefined:'
      . $AUTOLOAD . ' for '
      . $deb . '; '
      . ( join ',', caller );
  }

  if ( @_ ) {
    if ( ref( $self->{ uc( $AUTOLOAD ) } ) eq 'ARRAY' ) {
      push @{ $self->{ uc( $AUTOLOAD ) } }, @_;
    }
    elsif ( uc( $AUTOLOAD ) eq '_PARENT' ) {
      weaken( $self->{ uc( $AUTOLOAD ) } = shift );
    }
    else {
      $self->{ uc( $AUTOLOAD ) } = shift;
    }
  }
  return $self->{ uc( $AUTOLOAD ) };
}

1;
