#!/usr/bin/perl

# Requires the text editor 'Ted' to be installed.
# I currently run this in Cygwin, as it has a Ted port.

use strict;
use warnings;

unless (-d 'PS') {
  mkdir 'PS', 0777 or die "Cannot create PS dir: $!";
}
use constant LANGUAGES => qw/ English Portuguese Russian Spanish Vietnamese /;
for my $dir ( LANGUAGES ) {
  unless (-d "PS/$dir") {
    mkdir "PS/$dir", 0777 or die "Cannot create PS/$dir dir: $!";
  }
}

# C:\git\tools\DCI\bin\gswin32 -dNOPAUSE -dBATCH -P- -dSAFER -sDEVICE=ps2write -q \
#     -sOutputFile=C:\DCI\ExitCare\PS\English\{00cdd0af-33e4-445d-b940-c9de9a71538d}.ps \
#     C:\DCI\ExitCare\ExitOEM_PDF\DI\English\{00cdd0af-33e4-445d-b940-c9de9a71538d}.pdf
#my $opts = "-dNOPAUSE -dBATCH -P- -dSAFER -sDEVICE=ps2write -q";
my $opts = "-dNOPAUSE -dBATCH -P- -dSAFER -sDEVICE=ps2write -q";
my @dirs = ("ExitOEM_PDF/DI", "ExitOEM_PDF/DIS");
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
FILE:	while (my $pdf_file = readdir($sdh)) {
				next if $pdf_file =~ /^\.+$/; # skip . and ..
				next if $pdf_file !~ /pdf$/i;
				$pdf_file =~ /^(.*)\.pdf$/i;
				my $ps_file = "$1.ps";
				#print "    File: $pdf_file, $ps_file\n";
				if (! -e "PS/$lang/$ps_file") {
					print "    Converting $pdf_file to $ps_file...\n";
					#my $cmd = "C:/Program\ Files\ (x86)/gs/gs9.23/bin/gswin32.exe $opts -sOutputFile=PS/$lang/$ps_file $dir/$lang/$pdf_file 2> nul";
					my $cmd = "C:/git/tools/DCI/bin/gswin32c.exe $opts -sOutputFile=PS/$lang/$ps_file $dir/$lang/$pdf_file 2> nul";
					#print "    Command: $cmd\n";
					system($cmd);# or die "Error with command:\n  $cmd\n  \"$!\"";
					#system($cmd . ' 2> nul') or die "Error with command:\n  $cmd\n  \"$!\"";
					if (! -e "PS/$lang/$ps_file") {
						die "Could not verify that 'PS/$lang/$ps_file' exists!";
					}
				} else {
					#print "    'PS/$lang/$ps_file' already exists.\n";
				}
			}
		}
	}
	closedir($dh);
}


print "Done.\n";
