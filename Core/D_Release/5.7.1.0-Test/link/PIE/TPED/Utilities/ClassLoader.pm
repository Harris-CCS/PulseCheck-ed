############################################################################
## PACKAGE Utilities::ClassLoader
############################################################################
package Utilities::ClassLoader;

use strict;
use Win32;

##**************************************************************************
## SUBROUTINES
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD load
##--------------------------------------------------------------------------
sub load {
    my ($this, $class) = @_;
     
    $class =~ s/::/\\/g;
    foreach my $inc (@INC) {
        my $path = Win32::GetFullPathName($inc.'\\'.$class.'.pm');
        if (-f $path) {
            if (not exists $INC{$path}) {
                require $path;
            }
            last;
        }
    }
}

##--------------------------------------------------------------------------
## METHOD not_loaded
##--------------------------------------------------------------------------
sub not_loaded {
    my ($this, $type) = @_;
    
    my $class;
    my $namespace = \%::;
    foreach my $symbol (split (/::/, $type)) {
        $class .= $symbol;
        if (not defined($namespace->{$symbol.'::'})) {
            return $class;
        }
        $class .= '::';
        $namespace = *{$namespace->{$symbol.'::'}}{'HASH'};
    }
    return undef;
}

1;

__END__

=head1 NAME

Utilities::ClassLoader

=head1 DESCRIPTION

Utilities::ClassLoader load Perl modules dynamically at runtime.

=head1 METHODS

=over

=item Utilities::ClassLoader->load($class)

To load a class by its namespace, e.g., Utilities::ClassLoader->load("HL7::DataType::ADXP")

=item Utilities::ClassLoader->not_loaded($type)

This method is designed for CDA::PartFactory in the its specific usecase,
certain file contains multiple packages under the same namespace, the method will
return the container namespace instead of the full package name.

e.g., HL7::DataType::ADXP::Delimiter is defined in "HL7\DataType\ADXP.pm",
therefore the method will return HL7::DataType::ADXP instead of
HL7::DataType::ADXP::Delimiter.

=back

