############################################################################
## PACKAGE TPED::Utilities::MockType
############################################################################
package TPED::Utilities::MockType;

use strict;
use Win32;

our $MOCKTYPE_PATH = 'MockType\\';

############################################################################
## SUBROUTINES
############################################################################
sub import {
    my $caller = (caller(1))[0];
    {
        no strict 'refs';
        *{"${caller}::mocktype"} = *mocktype;
    }
}

sub mocktype (*;@) {
    my ($package) = @_;    
    
    $MOCKTYPE_PATH = Win32::GetFullPathName("$MOCKTYPE_PATH\\");  
    $package =~ s/::/\\/g;
    
    my $path = $MOCKTYPE_PATH.$package.'.pm';
    -e $path || die "failed to load $path";
    require $path;
}

1;

__END__
