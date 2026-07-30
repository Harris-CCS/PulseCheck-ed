package TBuilder::Utils::Pepid::DataMatcher;
use strict;

sub new {
  my $class = shift;
  my $self = {
      'MATCH' => {
        'age'    => ['age'],
        'gender' => [ 'gender', 'sex' ],
        'weight' => [ 'weight', 'wt', 'pt wt', 'lwb', 'actual weight' ],
        'height' => [ 'height', 'ht', 'pt ht' ]
      },
      'MAP'    => { 'auc1.a' => 'gender' },
      'FOUND'  => {},
      'WIDGET' => undef
  };
  bless( $self, $class );
  return $self;
}

# Check if there is a mapping entry for the value,
# if there is none try to match using the keyswords
sub check {
  my ( $self, $widget ) = @_;
  $self->{ WIDGET } = $widget;
  my $label = $widget->label;
  $widget->name =~ /pepid::(.+?)::(\w)/;

  if ( exists $self->{ MAP }->{ $1 . '.' . $2 } ) {
    $self->{ FOUND }->{ $widget->name } =
      $self->{ MAP }->{ $1 . '.' . $2 };
  }
  else {
  OUTER: while ( my ( $k, $v ) = each %{ $self->{ MATCH } } ) {
    INNER: foreach my $token ( @$v ) {
        if ( $token =~ /^\Q$label\E/i ) {
          $self->{ FOUND }->{ $widget->name } = $k;
          next OUTER;
        }
      }
    }
  }
}

sub result {
  my ( $self, $var ) = @_;
  my $js;
  die "JavaScript variable name missing" unless ( $var );

  while ( my ( $k, $v ) = each %{ $self->{ FOUND } } ) {
    $js .=
        "${var}['" 
      . $k . "']=['" 
      . $v . "','"
      . $self->{ WIDGET }->type . "'];\n";
    $js .= "Patient['" . $v . "']='%%" . $v . "%%';\n";

    if ( $v eq 'age' ) {
      $js .= "Patient['" . $v . "units']='%%" . $v . "units%%';\n";
    }
  }
  return $js;
}

1;
