## Switch pulsecheck versions to a different environment (ie point from Copper to Durango)
use strict;
use warnings;
use File::HomeDir;


my $root = get_input("Path to ibex (Defaults to C:/ibex/", "C:/ibex/");

unless ($root =~ /\/$/) {
    $root .= '/';
}

$root =~ s/\//\\/g;

print "\n\tUsing root: $root\n\n";

my $repository = get_input("Version name (~/Perforce/User_{version})");

my $username = getlogin;

$username =~ s/\d+$//; # Switch to master login name not MS

$repository = File::HomeDir->my_home . '/Perforce/' .$username . '_' . $repository . '/';


unless ($repository =~ /\/$/) {
    $repository .= '/';
}
$repository =~ s/\//\\/g;;

print "\n\tUsing repo at: $repository\n\n";

my @symlinks = qw/dev idx link migrations modules pcng pulsecheckScanner root sass sql utils/;


for my $symlink (@symlinks) {
    my $link = $root . $symlink;
    my $target = $repository . $symlink;

    if (-e $link) {
        rmdir $link;
        if (-e $link) {
            print "[FAIL]\t";
        } else {
            print "[OK]\t";
        }

        print "Deleting existing symlink:\t$symlink\n";
    }

    `mklink /J $link $target`;

    if (-e $link) {
        print "[OK]\t$link <<===>> $target\n";
    }
    else {
        print "[FAIL]\t$link <<===>> $target\n";
    }

    print "\n";
}

print "\nDone.\n\n";




sub get_input {
    my ($message, $default) = @_;

    print $message, "\n> ";

    my $input = <STDIN>;

    chomp $input;

    unless ($input =~ /\S/) {
        $input = $default || undef;
    }

    return $input;
}