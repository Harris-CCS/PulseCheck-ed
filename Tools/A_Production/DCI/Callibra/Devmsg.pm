# Debug package
package Devmsg;

use strict;
use warnings;

use Exporter;
use Time::HiRes qw/gettimeofday/;

our $DEVCHAN = *STDERR; # Default output.

BEGIN {
	require Exporter;
	# set the version for version checking
	our $VERSION     = 1.00;
	# Inherit from Exporter to export functions and variables
	our @ISA         = qw(Exporter);
	# Functions and variables which are exported by default
	our @EXPORT      = qw(devfile devmsg);
	# Functions and variables which can be optionally exported
	our @EXPORT_OK   = qw(ts);
}

sub devfile {
	# Redirection to a file instead of the default STDERR
	my $file = shift;
	open($DEVCHAN, ">> $file");
	# I know there's no close for it. Sorry.
}

sub ts {
	# timestamp
	my @ts = localtime(time());
	my ($s, $ms) = gettimeofday();
	$ms = sprintf("%06s", $ms);
	$ms = substr($ms, 0, 3); # milliseconds to 3 decimal points
	# Seconds
	#return sprintf("[%02d/%02d/%02d %02d:%02d:%02d] ",      $ts[4] + 1, $ts[3], $ts[5] % 100, $ts[2], $ts[1], $ts[0]);
	# Milliseconds
	return sprintf("[%02d/%02d/%02d %02d:%02d:%02d.%s] ", $ts[4] + 1, $ts[3], $ts[5] % 100, $ts[2], $ts[1], $ts[0], $ms);
}

sub devmsg { # v1.4 bastardized
	# Drop messages into STDERR
	my $sanity = 0;
	my $c = 0;
	my $lastfn = '';
	my $msg = join('', @_);
	chomp($msg);
	print $DEVCHAN "\nSTART TRACE\n" if $msg eq 'trace';
	$c-- if $msg eq 'trace';
	while ($sanity < 50) {
		$c++;
		my ($pkg, $fn, $ln, $sub, $hasargs, $wantarray, $evaltext,
			$is_require, $hints, $bitmask, $hinthash
		) = caller($c);
		if ($msg eq 'trace') {
			print $DEVCHAN '-' x $c . " ";
			print $DEVCHAN "$fn: $sub: line $ln" if defined $sub;
			print $DEVCHAN $lastfn if !defined $sub;
			print $DEVCHAN "\n";
		}
		last if (!defined $sub || $sub eq 'main::__ANON__' || $sub eq 'main');
		$lastfn = $fn;
		$sanity++;
	}
	print $DEVCHAN "ENDED TRACE\n\n" if $msg eq 'trace';
	my $indent = '| ' x ($c - 1);
	my ($cpackage, $cfilename, $cline) = caller;
	my $sub = (caller(1))[3] || $0;
	$sub = (caller(2))[3] . '(eval)' if ($sub eq '(eval)');
	if ($msg eq 'caller') {
		$msg = 'Caller: ' . (caller(2))[3] . '(' . (caller(1))[2] . ')';
	}
	print $DEVCHAN ts() . $indent . $sub . '(' . $cline . "): $msg\n";
}

1;

__END__
