###################################################
# Class that calls the .NET web service with the
# correct parameters. It stores the retrieved SOM
# object, which can be fetched using the public
# som() method.
###################################################

package TBuilder::Utils::Pepid::WS;
use strict;
use SOAP::Lite;
use IBEX::DB;

sub new {
  my $class = shift;
  my $site  = shift;
  $SOAP::Constants::DO_NOT_USE_CHARSET = 1;
  $SOAP::Constants::PREFIX_ENV         = 'soap';

  my $self = {
      'site'  => $site,
      'URI'   => undef,
      'PROXY' => undef,
      'ID'    => undef,
      'SOM'   => undef
  };

  bless( $self, $class );
  $self->_set_args;
  return $self;
}

sub _set_args {
  my $self = shift;


  my $org = IBEX::DB->allocate()->select_row('SELECT pepiduri,pepidaddr,pepidid FROM org WHERE site=?',$self->{'site'});

  $self->uri($org->{'pepiduri'});
  $self->addr($org->{'pepidaddr'});
  $self->id($org->{'pepidid'});
}

sub uri {
  my $self = shift;
  my $uri = shift;
  if ($uri) {
      $self->{'URI'} = $uri;
  }
  return $self->{'URI'};
}

sub addr {
  my $self = shift;
  my $addr = shift;
  if ($addr) {
      $self->{'PROXY'} = $addr;
  }
  return $self->{'PROXY'};
}

sub id {
  my $self = shift;
  my $id = shift;
  if ($id) {
      $self->{'ID'} = $id;
  }
  return $self->{'ID'};
}

sub error {
  my $self = shift;
  my $error = shift;
  if ($error) {
      $self->{'ERROR'} = $error;
  }
  return $self->{'ERROR'};
}

sub som {
  my $self = shift;
  my $som = shift;
  if ($som) {
      $self->{'SOM'} = $som;
  }
  return $self->{'SOM'};
}

sub call {
  my ( $self, $meth, $param ) = @_;
  my $s;
  eval {
    $s =
      SOAP::Lite->on_action( sub { join '', @_ } )
      ->proxy( $self->addr )->uri( $self->uri )
  };

  my @attrs;
  while ( my ( $k, $v ) = each %$param ) {
    push @attrs, SOAP::Data->name( $k => $v );
  }

  my $som = eval {
    $s->call( SOAP::Data->name( $meth )
              ->attr( { xmlns => $self->uri } ) => @attrs )
  };

  if ( $@ ) {

    #localize this
    $self->error('Pepid web service unavailable.');
    return;
  }

  if ( $som->fault ) {
    $self->error($som->faultstring);
    return;
  }
  $self->som($som);
  $self->error($som->valueof( '//Error' ));
}

1;
