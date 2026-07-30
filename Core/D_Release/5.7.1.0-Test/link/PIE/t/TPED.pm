############################################################################
## PACKAGE TPED
## TouchPoint Environment Configuration Package
############################################################################
package TPED;

use Win32;
use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );

my ($root, $ibexroot, $pieroot);

my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
for my $key (keys %$regkey) {
    if ($key =~ /ibex pie/i) {
        ($root)     = $regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
        $ibexroot   = Win32::GetFullPathName($root."\\root");
        $pieroot    = Win32::GetFullPathName($root."\\link\\pie");
        last;
    }
}

if (not defined($root)) {
    print STDERR __PACKAGE__.": can't find TPED installation\n";
}
else {
    foreach my $path ($ibexroot, $pieroot, $pieroot."\\modules", $pieroot."\\lib") {
        my $secceeded;
        eval {
            $secceeded = add_inc ($path);
        };
        print STDERR __PACKAGE__.": ".$@."\n" if $@;
        print STDERR __PACKAGE__.": duplicated path '$path'\n" if not $secceeded;
    }
}

sub add_inc {
    my ($path) = @_;
    -d $path || die "path $path does not exist";
    foreach my $inc (@INC) {
        return 0 if ($inc eq $path);
    }
    unshift @INC, $path;
    return 1;
}

1;

__END__