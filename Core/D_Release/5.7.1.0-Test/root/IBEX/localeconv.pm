use strict;

# Package: IBEX::localeconv
#
# Purpose: Ibex package to supply International floatcurrency output
#
# Methods: new
#          currency_from_value
#          currency_symbol
#          decimal_point
#          float_value
#          _currency_from_parts
#          _currency_from_value
#
# Tests: IBEX_localeconv.t
package IBEX::localeconv;

use vars qw(
  $locale_values
  $currency_symbol
  $decimal_point
  $int_curr_symbol
  $mon_decimal_point
  $mon_thousands_sep
  $mon_grouping
  $negative_sign
  $int_frac_digits
  $frac_digits
  $p_cs_precedes
  $p_sep_by_space
  $n_cs_precedes
  $n_sep_by_space
  $p_sign_posn
  $n_sign_posn
);

use POSIX qw(locale_h);
$locale_values     = localeconv();
$currency_symbol   = $locale_values->{ 'currency_symbol' };
$decimal_point     = $locale_values->{ 'decimal_point' };
$int_curr_symbol   = $locale_values->{ 'int_curr_symbol' };
$currency_symbol   = $locale_values->{ 'currency_symbol' };
$mon_decimal_point = $locale_values->{ 'mon_decimal_point' };
$mon_thousands_sep = $locale_values->{ 'mon_thousands_sep' };
$mon_grouping      = $locale_values->{ 'mon_grouping' };
$negative_sign     = $locale_values->{ 'negative_sign' };
$int_frac_digits   = $locale_values->{ 'int_frac_digits' };
$frac_digits       = $locale_values->{ 'frac_digits' };
$p_cs_precedes     = $locale_values->{ 'p_cs_precedes' };
$p_sep_by_space    = $locale_values->{ 'p_sep_by_space' };
$n_cs_precedes     = $locale_values->{ 'n_cs_precedes' };
$n_sep_by_space    = $locale_values->{ 'n_sep_by_space' };
$p_sign_posn       = $locale_values->{ 'p_sign_posn' };
$n_sign_posn       = $locale_values->{ 'n_sign_posn' };

sub new {
  my $class = shift;
  my $self;
  $self = {};
  for ( sort keys %{$locale_values} ) {
    $self->{ $_ } = $locale_values->{ $_ };
  }
  $self = bless $self, $class;
  return $self;
}

sub currency_from_value {
  my $self = shift if ref $_[0] eq __PACKAGE__;
  my $val = shift;
  
  if ($val !~ /\./) { $val .= '.'; }
  my ($main, $part) = split(/\./, $val . ('0' x $frac_digits));
  return _currency_from_parts($main, substr($part, 0, $frac_digits));
}

sub currency_symbol {
  my $self = shift if ref $_[0] eq __PACKAGE__;
  return $currency_symbol;
}

sub decimal_point {
  my $self = shift if ref $_[0] eq __PACKAGE__;
  return $decimal_point;
}

sub float_value {
  my $self  = shift if ref $_[0] eq __PACKAGE__;
  my $value = shift;
  $value = sprintf( '%01.01f', $value );
  $value =~ s/\./$decimal_point/;
  return $value;
}

sub _currency_from_parts {
  my $self = shift if ref $_[0] eq __PACKAGE__;
  my ( $main, $part ) = @_;
  return (
    ($main < 0 ? $negative_sign : '') .
    ($p_cs_precedes ? $currency_symbol : '') .
    abs($main) .
    $mon_decimal_point .
    substr(('0' x $frac_digits) . $part, ($frac_digits * -1)) .
    ($p_sep_by_space ? ' ' : '') .
    ($p_cs_precedes  ? ''  : $currency_symbol)
  );
}

## calls to this should be replaced in lib19 and IBEX::Report at some point.
sub _currency_from_value {
  return currency_from_value(@_); 
}
return 1;