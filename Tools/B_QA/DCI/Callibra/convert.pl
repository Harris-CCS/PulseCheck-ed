#!/usr/bin/perl
use strict;
use warnings;
use Cwd;
use File::Basename;
use constant LANGUAGES => qw/English Spanish Portuguese Russian Vietnamese/;

my $cwd = cwd;
#print "What directory are the language folders in?: ";
#chomp( my $srcdir = <STDIN> );
my $srcdir = 'ExitOEM_PDF/DIS';
unless (-d 'PS') {
  mkdir 'PS', 0777 or die "Cannot create PS dir: $!";
}
for my $dir ( LANGUAGES ) {
  unless (-d "PS/$dir") {
    mkdir "PS/$dir", 0777 or die "Cannot create PS/$dir dir: $!";
  }
}

chdir $srcdir;
for my $dir ( LANGUAGES ) {
  chdir $dir;
  opendir DIR, '.';
  for my $file (grep /.pdf$/, readdir DIR) {
    my $base = basename( $file, '.pdf' );
    my $outfile = "$cwd/PS/$dir/${base}.ps";
    next if (-e $outfile);
    my $cmd = qq($cwd/gswin64c.exe -q -dSAFER -sDEVICE=ps2write -o "$outfile" "$file");
    print "$cmd\n";
    system( $cmd );
  }
  chdir '..';
}

#  #tmp.ps "{00cdd0af-33e4-445d-b940-c9de9a71538d}.pdf"