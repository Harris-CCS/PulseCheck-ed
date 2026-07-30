#!/usr/bin/perl
use strict;
use warnings;

use DBI;

my $multum_build = 'multum';
my $brand = 'brand';
for ( @ARGV ) {
  if ( $_ =~ /odbc=(.+)/i ) {
    $multum_build = $1;
  } elsif ( $_ eq 'brand_full' ) {
    $brand = 'brand_full as brand';
  } else {
  	print "Parm='$_'\n";
    die( "Command: $0 [odbc=<multum_build>]\n" );
  }
}

my $dbh = DBI->connect( 'dbi:ODBC:'.$multum_build ) or die $DBI::errstr;
$dbh->{'ChopBlanks'} = 1;

my $sql = "SELECT ndc, $brand, multum, route, dose, strength, drug, active, drugcat FROM multum_denorm";
my $sth = $dbh->prepare( $sql ) or die $dbh->errstr;
$sth->execute or die $sth->errstr;
while (my $h = $sth->fetchrow_hashref) {
  print join '|', @{ $h }{ qw/ ndc brand multum route dose strength drug active drugcat / };
  print "\n";
}
