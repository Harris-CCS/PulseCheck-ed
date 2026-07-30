#######################################################################
##                                                                   ##
##                        use_require_ok.t                           ##
##                                                                   ##
##     Tests the libraries being called can be used or required.     ##
##                                                                   ##
#######################################################################
use strict;
use Test::More 'no_plan';

# Get the 'ROOT' information from the database
use_ok('TestMethods');
my $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my @files;

if (@ARGV) {
  check_files(@ARGV);
}
else {
	check_files(get_file_list($ROOT));
}

##sub routine to check the uses and requires for a list of files
sub check_files {
  foreach my $file (@_) {
    my $filename = (split /\\/, $file)[-1];
    next unless $file =~ /\.(?:ibx|mpex|pm)$/ && $filename !~ /^(?:apache|ctr|site|asu|t)/;
    my (@uses, @requires);
    open my $f, $file;
    while (<$f>) {
      next if $_ =~ /^\s*\#/; # skip comment lines
      last if $_ =~ /^__END__/;
      while (/use\s+((\w+(::)?)+);/g) {
        push @uses, $1;
      }
      while (/require\s+["']((?:\w+\/?)+\.(?:ibx|pm))['"];/g) {
        push @requires, $1 unless $1 eq 'ibex00.ibx'; ##ibex00 is kind of different, so we'll skip it for now
      }
    }
    close $f;
    foreach (@uses) {
      unless(use_ok($_)) {
        diag($file . vss_last_modified($file, 1));
      }
    }
    foreach (@requires) {
      unless(require_ok($_)) {
        diag($file . vss_last_modified($file, 1));
      }
    }
  }
}
