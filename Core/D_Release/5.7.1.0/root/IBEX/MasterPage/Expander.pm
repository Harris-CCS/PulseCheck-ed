use strict;

# Package: IBEX::MasterPage::Expander
#
# Purpose: Base object for expanding a MasterPage object
#
# Methods: contract
#          expand
#
# Test: IBEX_MasterPage.t

package IBEX::MasterPage::Expander;

# Method:  contract
# Purpose: Reverts the package's parent class list
# Params:  none
# Returns: none
sub contract {
    my $self = shift;
    my $class = ref $self ? ref $self : $self;

    no strict 'refs';
    @{$class.'::ISA'} = (__PACKAGE__);
    return;
}

# Method:  expand
# Purpose: Extends the package's parent class list
# Params:  0: class name or object to inherit from
# Returns: none
sub expand {
    my $self = shift;
    my $add = shift;

    my $self_class = ref $self ? ref $self : $self;
    my $add_class = ref $add ? ref $add : $add;

    no strict 'refs';
    @{$self_class.'::ISA'} = (__PACKAGE__, $add_class);
    return;
}

1;
