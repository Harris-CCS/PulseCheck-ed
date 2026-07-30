use strict;

# Package: TBuilder_TestMethods;
#
# Purpose: Helper functions for TBuilder testing
#
# Methods: make_object
#          check_html
#          _get_package
#          _get_params
#          _get_child_type

package TBuilder_TestMethods;
use TestMethods;
use Exporter 'import';
our @EXPORT = qw(make_object);
use Test::More;

use lib '..';

# Method:  make_object
# Purpose: make an object and test that it is ok
# Params:  0: TBuilder object type or hashref containing parameters
#          1: TBuilder parent object
# Returns: object
sub make_object {
    my $data = (ref $_[0]) ? shift : {'type'=>shift};
    my $parent = shift;
    my $package = _get_package($data->{'type'});
    my @params = (exists $data->{'params'}) ? @{$data->{'params'}} : _get_params($package);
    test_object($package);

    ok( my $obj = $package->new(@params), 'can create object '.$package );
    isa_ok( $obj, $package, 'object $obj' );
    if (ref $parent) {
        my $child = _get_child_type(ref $parent);
        ok( $parent->$child($obj), ref($parent).'::'.$child );
    }
    my $children = _get_child_type($package);
    foreach my $c (@{$data->{$children}}) {
        make_object($c,$obj);
    }
    foreach my $run (@{$data->{'run'}}) {
        my $sub = $run->{'sub'};
        my @params = (exists $run->{'params'}) ? @{$run->{'params'}} : ();
        my $com = $package.'::'.$sub.'('.join(',',@params).')';
        if (exists $run->{'match'}) {
            my $expected = ($run->{'match'} eq 'package') ? $package : $run->{'match'};
            is( $obj->$sub(@params), $expected, $com.' returned '.$expected );
        }
        else {
            ok( $obj->$sub(@params), $com.' passed' );
        }
    }
    return $obj;
}

# Method:  _get_package
# Purpose: make the package name
# Params:  0: TBuilder object type
# Returns: package name
sub _get_package {
    my $type = shift;
    my @name = ('TBuilder');
    if ($type eq 'Markup') {
        push @name, 'Meta';
    }
    elsif ($type eq 'Part' || $type eq 'Group') {
        push @name, 'Element';
    }
    else {
        push @name, 'Widget';
    }
    push @name, $type if $type;
    return join '::', @name;
}

# Method:  _get_params
# Purpose: get default params
# Params:  0: TBuilder package name
# Returns: default parameters for new
sub _get_params {
    my $package = shift;
    my @params;
    if ($package =~ /Part/) {
        push @params, 'Unit Test Part';
    }
    elsif ($package =~ /Widget/) {
        push @params, 'Default name', 'This is a '.$package;
    }
    return @params;
}

# Method:  _get_child_type
# Purpose: map the child type
# Params:  0: TBuilder package name
# Returns: TBuilder child type
sub _get_child_type {
    my $package = shift;
    my $type;
    if ($package =~ /::Part$/) {
        $type = 'groups';
    }
    elsif ($package =~ /::Group$/) {
        $type = 'widgets';
    }
    elsif ($package =~ /::Widget::/) {
        $type = 'markups';
    }
    elsif ($package =~ /::Markup$/) {
        $type = 'layer';
    }
    return $type;
}

1;
