#!/usr/bin/perl

# Requires the text editor 'Ted' to be installed.
# I currently run this in Cygwin, as it has a Ted port.


use strict;
use warnings;

# Ted --printToFilePaper 82,512176es.rtf 82,512176es.ps letter
my $opts = "--pdfOutline=0 --traceEdits=0 --useKerning=1 --embedFonts=1 --preferBase35Fonts=1 --avoidFontconfig=1 --usePostScriptFilters=1 --usePostScriptIndexedImages=1";

opendir (my $dh, 'RTF') or die "Can't open directory 'RTF': $!";
while (my $rtf_file = readdir($dh)) {
	next if $rtf_file =~ /^\.+$/; # skip . and ..
	next if $rtf_file !~ /rtf$/;
	$rtf_file =~ /^(.*)\.rtf$/;
	my $ps_file = "$1.ps";
	#print "file: $rtf_file, $ps_file\n";
	if (! -e "PS/$ps_file") {
		print "Converting $rtf_file to $ps_file...\n";
		system("Ted $opts --printToFilePaper RTF/$rtf_file PS/$ps_file letter");
	}
}
closedir($dh);


print "Done.\n";
