#!/usr/bin/perl
use strict;
use warnings;
use Cwd;
use File::Basename;
use constant LANGUAGES => qw/English Spanish Portuguese Russian Vietnamese/;

my $cwd = cwd;
print "What directory are the language folders in?: ";
chomp( my $srcdir = <STDIN> );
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
  for my $file (grep /.rtf$/, readdir DIR) {
    my $base = basename( $file, '.rtf' );
    my $cmd = qq(c:/docprint/doc2pdf -i "$file" -o "$cwd/PS/$dir/${base}.ps");
    print "$cmd\n";
    system( $cmd );
  }
  chdir '..';
}
