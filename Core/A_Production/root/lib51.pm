use strict;

# Broken apart for Copper development.  All packages originally contained in
# this library have been moved to separate IBEX:: package files, merged
# with existing routines, or eliminated.  Exports remain for backwards
# compatibility.

BEGIN {
  no strict 'refs';

  my @packages = (
    {'old' => 'DISPLAY', 'new' => 'Display'},
    {'old' => 'SEARCH',  'new' => 'Search'},
  );

  foreach my $pkg (@packages) {
    require 'IBEX/Drug/' . $pkg->{'new'} . '.pm'; ## Here for backwards compatibility

    my @new_subs = list_module('IBEX::Drug::' . $pkg->{'new'});
    foreach(@new_subs) {
      *{"IBEX::DRUG::" . $pkg->{'old'} . "\::$_"} = *{"IBEX::Drug::" . $pkg->{'new'} . "\::$_"};
    }
  }

  sub list_module {
    my $module = shift;
    return grep { defined &{"$module\::$_"} } keys %{"$module\::"}
  }
}

1;