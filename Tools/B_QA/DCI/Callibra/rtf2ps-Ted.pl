#!/usr/bin/perl

# Requires the text editor 'Ted' to be installed.
# I currently run this in Cygwin, as it has a Ted port.


use strict;
use warnings;

unless (-d 'PS') {
  mkdir 'PS', 0777 or die "Cannot create PS dir: $!";
}
use constant LANGUAGES => qw/ English Spanish /;
for my $dir ( LANGUAGES ) {
  unless (-d "PS/$dir") {
    mkdir "PS/$dir", 0777 or die "Cannot create PS/$dir dir: $!";
  }
}

# Ted --printToFilePaper 82,512176es.rtf 82,512176es.ps letter
my $opts = "--embedFonts=0 --preferBase35Fonts=1";
my @dirs = ("ExitOEM_RTF/DI", "ExitOEM_RTF/DIS");
foreach my $dir (@dirs) {
	print "Doing dir '$dir'...\n";
	opendir (my $dh, $dir) or die "Can't open directory '$dir': $!";
	while (my $lang = readdir($dh)) {
		next if $lang =~ /^\.+$/; # skip . and ..
		print "  Lang is '$lang'\n";
		if (-d "$dir/$lang") {
			# This is a subdirectory
			print "  subprocessing dir '$dir/$lang'...\n";
			opendir (my $sdh, "$dir/$lang") or die "Can't open subdirectory '$dir/$lang': $!";
FILE:	while (my $rtf_file = readdir($sdh)) {
				next if $rtf_file =~ /^\.+$/; # skip . and ..
				next if $rtf_file !~ /rtf$/i;
				$rtf_file =~ /^(.*)\.rtf$/i;
				my $ps_file = "$1.ps";
				#print "    File: $rtf_file, $ps_file\n";
				my $language = lc($lang); # lowercase dirs for writing
				if (! -e "PS/$language/$ps_file") {
					print "    Converting $rtf_file to $ps_file...\n";
					my $cmd = "Ted $opts --printToFilePaper \"$dir/$lang/$rtf_file\" PS/$language/$ps_file letter";
					#print "    Command: $cmd\n";
					system($cmd . ' 2>/dev/null');
					if (! -e "PS/$language/$ps_file") {
						die "Could not verify that 'PS/$language/$ps_file' exists!";
					}
				} else {
					#print "    'K/$language/$ps_file' already exists.\n";
				}
			}
		}
	}
	closedir($dh);
}


print "Done.\n";
