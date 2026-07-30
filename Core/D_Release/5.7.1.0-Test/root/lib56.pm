use strict;

# This library has been replaced by the IBEX::Results module, and remains only
# for backwards-compatibility. Please use the IBEX::Results module instead.
package IBEX::RESULTS;
use IBEX::Results;

sub results_file {
  my $results = IBEX::Results->new();
  return $results->results_file(@_);
}

sub pchart {
  my $results = IBEX::Results->new();
  return $results->pchart(@_);
}

1;
