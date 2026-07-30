package TBuilder::Utils::RiskMapping;
use strict;
use TBuilder::Utils::AutoLoader;
use IBEX::DB;

sub new {
  my $class = shift;
  my $self  = {};
  bless( $self, $class );

  if ( $_[0] ) {
    $self->{ MARKUP } = $_[0];
  }
  else {
    die 'need markup object!';
  }
  return $self;
}

sub get_info {
  my $self = shift;
  my $vd   = shift;
  return if !$vd;
  my $rf   = $self->{ MARKUP }->risk_alert;
  return if !$rf;

  my $risk_data = IBEX::DB->allocate()->select_row('SELECT * FROM tpl_risk_mapping WHERE vendor=? AND id IN ('.$rf.')', $vd);
  if ($risk_data->{'id'}) {
      return $risk_data;
  }
  return;
}

1;
