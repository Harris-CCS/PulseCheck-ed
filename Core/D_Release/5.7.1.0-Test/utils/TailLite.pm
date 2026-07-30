use strict;

#
# TailLite - stripped down version of the venerable UNIX tail program
#						 print the last n lines of a file
#
# 8/21/2015 - program created by jbw
#

package TailLite;

use Exporter;
use vars qw($VERSION @ISA @EXPORT @EXPORT_OK %EXPORT_TAGS);

$VERSION		= '1.00';
@ISA				= qw(Exporter);
@EXPORT			= ();
@EXPORT_OK	= qw(tail);
%EXPORT_TAGS	= ( DEFAULT => [qw(&tail)]);

use constant NO => 0;
use constant YES => 1;
use constant LINES_REQD_DEFAULT => 10;
use constant INCREMENT_DEFAULT => 1000;

# GLOBALS DEFINITION START

	#$fname = "c:\\temp\\iplistings.txt";
	#$fname = "Z:\\ibex\\ServiceBroker\\XferPulseCheckTriggersToHSF\\logs\\XferPulseCheckTriggersToHSFLog.txt";
	#my $filename = "c:\\temp\\input_file_containing_three_lines_for_testing_tail_pgm.txt";
	my $caption;
	my $filename;
	my $ifh;							# input filehandle
	my $encoding;
	my $filesize;
	my $num_chars = 0;
	my $increment;
	my $lines_reqd;
	my @lines;
#!c:\perl\bin\perl.exe -w

# GLOBALS DEFINITION END
	
sub tail {
	
	my $done = NO;
	my $chars;
	my $rslt;
	
	init_vars(@_);

	# have to specify UTF-16LE encoding when
	# reading EATrace.log (External Activator log file)
	open(my $ifh, "<${encoding}", $filename)
	or die "Can't open $filename; aborting";
	
	my $filesize = -s $filename;

	if ($increment > $filesize) {
		$increment = $filesize;
	}

	# add one to the lines required
	# so that we're grabbing
	#
	# 	last_line - (lines_reqd + 1)
	#			through
	# 	last_line;
	#
	# then we'll decrement lines required
	# back to its original value and output
	#
	# 	last_line - lines_reqd
	#			through
	# 	last_line;
	#
	# this is the easiest way to ensure
	# that the first line output
	# is a full line (not a partial line)
	++$lines_reqd;

	$done = NO;
	while (! $done && seek($ifh, -$num_chars, 2)) {

		$rslt = read $ifh, $chars, $num_chars;

		@lines = ();
		$chars =~ tr /\r//;
		@lines = split /\n/, $chars;

		if ($#lines >= $lines_reqd) {
			$done = YES;
		}
		else {
			$num_chars += $increment;
		}	
	}

	# get back to the original
	# number of lines required
	--$lines_reqd;
	
	if ($lines_reqd > $#lines+1) {
		$lines_reqd = $#lines+1;
	}

	if (defined $caption) {
		print "\n ******* $caption tail start *******\n\n";
	}
	foreach (splice @lines, -$lines_reqd, $lines_reqd) {
			print "$_\n";
	}
	if (defined $caption) {
		print "\n ******* $caption tail end   *******\n\n";
	}
	
	close $ifh;
}

sub init_vars {
	
	my %args = %{shift()};
	
	$filename = $encoding = $increment = $lines_reqd = "";
	
	if (defined $args{filename}) {
		$filename = $args{filename};
		chomp($filename);
	}
	else {
		die "Argument 'filename' must be defined; aborting";
	}
	if (defined $args{encoding}) {
		$encoding = $args{encoding};
		chomp($encoding);
	}
	if (defined $args{increment}) {
		$increment = $args{increment};
		chomp($increment);
	}
	if (defined $args{lines_reqd}) {
		$lines_reqd = $args{lines_reqd};
		chomp($lines_reqd);
	}	
	if (defined $args{caption}) {
		$caption = $args{caption};
		chomp($caption);
	}

	# set defaults if not defined in arguments to tail()
	$encoding = ($encoding) ? ":encoding(${encoding})" : "";
	$increment = ($increment && $increment > 0) ? $increment : INCREMENT_DEFAULT;
	$lines_reqd = ($lines_reqd && $lines_reqd > 0) ? $lines_reqd : LINES_REQD_DEFAULT;

}

1;