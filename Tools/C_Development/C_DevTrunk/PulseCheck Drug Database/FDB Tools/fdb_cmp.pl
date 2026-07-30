use strict;
use DBI;
my $db = DBI->connect('dbi:ODBC:multum');

my $total_medid;
my %active_medid;
open my $fp, 'Rmiid1_med.txt';
while ( <$fp> ) {
  chomp;
  my ( $medid, $status ) = (split /\|/, $_)[0,18];
  $total_medid++;
  next if $status eq '1' || $status eq '2' || $status eq '3';
  $active_medid{$medid} = 1;
}
print $total_medid, " total medids\n";
print '', ( scalar keys %active_medid ), " active medids\n";

my $unused_medid;
my $total_ndc;
my %active_ndc;
my %medid_ndc;
open $fp, 'Rmindc1_ndc_medid.txt';
while ( <$fp> ) {
  chomp;
  $total_ndc++;
  my ( $ndc, $medid ) = split /\|/, $_;
  next unless $active_medid{$medid};
  $active_ndc{$ndc} = $medid;
  $medid_ndc{$medid}{$ndc} = 1;
}
print $total_ndc, " total ndc_medid NDCs\n";
print '', ( scalar keys %active_ndc ), " active ndc_medid NDCs\n";
print '', ( (scalar keys %active_medid) - (scalar keys %medid_ndc) ), " active medids with no NDC\n"; 
print '', ( scalar keys %medid_ndc ),  " medid from active ndc_medid NDCs\n\n";

my %active_mstr;
my $total_ndc_mstr;
my $inactive_mstr;
my %prevndc_mstr;
my $active_prevndc_mstr = 0;
my %repndc_mstr;
my $active_repndc_mstr = 0;
open my $fp, 'Rndc14_ndc_mstr.txt';
while ( <$fp> ) {
  chomp;
  $total_ndc_mstr++;
  my ( $ndc, $prevndc, $repndc ) = (split /\|/, $_)[0,8,9];
  if ( $prevndc && $active_ndc{$prevndc} ) {
    $active_prevndc_mstr++ unless $prevndc_mstr{$prevndc};
    $prevndc_mstr{$prevndc} = 1;
  }
   if ( $repndc && $active_ndc{$repndc} ) {
    $active_repndc_mstr++ unless $repndc_mstr{$repndc};
    $repndc_mstr{$repndc} = 1;
  }
  unless ( $active_ndc{$ndc} ) {
    $inactive_mstr++;
    next;
  }
  $active_mstr{$ndc} = 1;
}
print $total_ndc_mstr, " total ndc_mstr NDCs\n";
print $inactive_mstr,  " inactive ndc_mstr NDCs\n";
print '', ( scalar keys %active_mstr ), " active ndc_mstr NDCs\n";
print '', ( scalar keys %prevndc_mstr ), " previous ndc_mstr NDCs\n";
print $active_prevndc_mstr, " active previous ndc_mstr NDCs\n";
print '', ( scalar keys %repndc_mstr ), " replacement ndc_mstr NDCs\n";
print $active_repndc_mstr, " active replacement ndc_mstr NDCs\n\n";

my %paragon;
my %active_paragon;
my $total_paragon;
my $inactive_paragon;
my $repndc_paragon = 0;
open my $fp, 'NDC_From Paragon_Active_Only.txt';
while ( <$fp> ) {
  chomp;
  $total_paragon++;
  my $ndc = (split /\|/, $_)[0];
  $paragon{$_} = 1;
  $repndc_paragon++ if $repndc_mstr{$ndc};
  unless ( $active_ndc{$ndc} ) {
    $inactive_paragon++;
    next;
  }
  $active_paragon{$ndc} = 1;
}
print $total_paragon, " total Paragon NDCs\n";
print '', ( scalar keys %active_paragon ), " Paragon NDCs that FDB considers active\n";
print $inactive_paragon,  " Paragon NDCs that FDB does not consider active\n";
print $repndc_paragon,  " Paragon NDCs in ndc_mstr as replacement NDC\n\n";

my $common;
my $mstr_cnt = keys %active_mstr;
my $paragon_cnt = keys %paragon;
for ( keys %active_mstr ) {
  if ( $paragon{$_} ) {
    $common++;
    $paragon_cnt--;
    $mstr_cnt--;
  }
}
print $common, " common ndc_mstr/paragon NDCs\n";
print $paragon_cnt, " Paragon NDCs not in the ndc_mstr table\n";
print $mstr_cnt, " active ndc_mstr NDCs not in the Paragon table\n\n";

my $denorm_ndcs;
my %denorm_base;
my $sth = $db->prepare( 'SELECT ndc FROM multum_denorm' );
$sth->{ChopBlanks} = 1;
$sth->execute();
while ( my $res = $sth->fetchrow_hashref() ) {
  next unless $paragon{$res->{'ndc'}};
  $denorm_base{$res->{'ndc'}} = 1;
  $paragon{$res->{'ndc'}} = 0;
  $denorm_ndcs++;
}
$sth->finish();
print "$denorm_ndcs Paragon denorm NDCs\n";
my $skips_ndcs;
my $sth = $db->prepare( 'SELECT ndc_skip,ndc_code FROM multum_ndc_codes' );
$sth->{ChopBlanks} = 1;
$sth->execute();
while ( my $res = $sth->fetchrow_hashref() ) {
  next unless $paragon{$res->{'ndc_skip'}};
  $denorm_base{$res->{'ndc_code'}} = 1;
  $paragon{$res->{'ndc_skip'}} = 0;
  $skips_ndcs++;
}
$sth->finish();
print "$skips_ndcs Paragon ndc_codes (skips) NDCs\n";
print '', ( $denorm_ndcs + $skips_ndcs ), " Total\n";
print '', ( scalar keys %denorm_base ), " medids supported\n";
print "unsupported Paragon NDC's\n";
for ( keys %paragon ) {
  next unless $paragon{$_} > 0;
  print "$_\n";
}