use strict;

package IBEX::Print_settings::Admin;
use base 'IBEX::Print_settings';

use constant VALID => IBEX::Print_settings::YES() . IBEX::Print_settings::NO();

sub new {
  my ( $class, $current_perm_grid ) = @_;
  return $class->SUPER::new(
                            $current_perm_grid
                              or IBEX::Print_settings::DEFAULT_PRT_SET_GRID
                           );
}

##should think about modifiying this routine so it will only allow valid entries for each setting
sub set_setting {
  my $self  = shift;
  my $idx   = shift;
  my $value = shift;
  $self->set_index( $idx, $value ) if _check_valid_opt( $value );
}

sub save_print_settings {
  my $self = shift;
  my $db   = shift;
  my $site = shift;

  $db->execute( "update org set prtset = ? where site = ?",
                $self->get_string, $site );
}

sub _check_valid_opt {
  my $value = shift;
  return ( index( VALID, $value ) > -1 );
}

1;
