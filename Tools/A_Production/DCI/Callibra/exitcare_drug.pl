#!/usr/bin/perl
use strict;
use warnings;
use Data::Dumper;
use DBI;

use constant DOCDIRROOT   => 'ExitOEM';
use constant TO_DIRROOT   => 'All Vendors CD/';
use constant TO_DIR       => TO_DIRROOT . 'D/';
use constant DRUGINFO_DIR => 'DIS';

die "Argument required - [pdf, text]" unless @ARGV;

mkdir TO_DIRROOT, 0777 unless -d TO_DIRROOT;

my ($doctype, $vendor, $docdirsub, $odbc, $docdirroot);
if ($ARGV[0] eq 'pdf') {
  $docdirroot = DOCDIRROOT . '_PDF';
  $doctype    = 'pdf';
  $docdirsub  = $docdirroot . '/PDF';
  $vendor     = 'D';
  $odbc       = 'exitmeds_pdf';
  mkdir TO_DIR, 0777 unless -e TO_DIR and -d TO_DIR;
} elsif ($ARGV[0] eq 'text') {
  $docdirroot = DOCDIRROOT . '_text';
  $doctype    = 'txt';
  $docdirsub  = $docdirroot . '/' . DRUGINFO_DIR;
  $vendor     = 'F';
  $odbc       = 'exitmeds_text';
} else {
  die "Argument not recognized - @ARGV: $!";
}

my $dbh = DBI->connect( "dbi:ODBC:$odbc" ) or die DBI::errstr;
my $sql = 'select distinct Language_GUID, LanguageName from MQ_Languages';
my $sth = $dbh->prepare( $sql );
$sth->execute();
my %lang_map;
while (my $href = $sth->fetchrow_hashref()) {
  $lang_map{ $href->{'Language_GUID'} } = $href->{'LanguageName'};
}

# Note: PEC is an unsupported field and may be removed by ExitCare at any time
$sql = 'select DrugInfoSheet_GUID, DrugInfoSheetName from MQ_DrugInfoSheets';
$sth = $dbh->prepare( $sql );
$sth->execute();
my %doc_map;
my $id = 0;
while (my $href = $sth->fetchrow_hashref()) {
  $href->{'DrugInfoSheetName'} =~ tr/\'//d;
  $href->{'DrugInfoSheetName'} = substr $href->{'DrugInfoSheetName'}, 0, 80 if length $href->{'DrugInfoSheetName'} > 80;
  $doc_map{ $href->{'DrugInfoSheet_GUID'} }{'title'} = $href->{'DrugInfoSheetName'};
  $doc_map{ $href->{'DrugInfoSheet_GUID'} }{'ID'}    = ++$id;
}

$sql = 'select DrugInfoSheetTranslation_GUID, DrugInfoSheet_GUID, Language_GUID from MQ_DrugInfoSheetTranslations';
$sth = $dbh->prepare( $sql );
$sth->execute();
my %bad_langs;
while (my $href = $sth->fetchrow_hashref()) {
  my ($t_guid, $guid, $lang_id) = @{ $href }{'DrugInfoSheetTranslation_GUID', 'DrugInfoSheet_GUID', 'Language_GUID'};
  if (exists $doc_map{$guid}) {
    if (exists $lang_map{$lang_id}) {
      my $lang = $lang_map{$lang_id};
      unless (exists $doc_map{$guid}{$lang}) {
        $doc_map{$guid}{$lang} = $t_guid;
      } else {
        print "Language $lang already exists for GUID $guid!\n";
      }
    } else {
      print "Language ID $lang_id does not exist in language file!\n" unless $bad_langs{$lang_id}++;
    }
  } else {
    print "Non-existent GUID: $guid!\n";
  }
}

$dbh->disconnect();

my $sqlfile = 'ExitMeds-' . $doctype . '.sql';
open my $sqlfh, '>', TO_DIRROOT . $sqlfile or die "Cannot open SQL file: $!";

my ($day, $mth, $yr) = (localtime)[3 .. 5];
my $timestamp = sprintf '%04d%02d%02d0000', $yr + 1900, $mth + 1, $day;

no warnings 'uninitialized';

for my $guid (keys %doc_map) {
  my $id    = $doc_map{$guid}{'ID'};
  my $title = $doc_map{$guid}{'title'};
  delete @{ $doc_map{$guid} }{ 'ID', 'title' };
  unless (keys %{ $doc_map{$guid} }) {
    print "No languages found for GUID $guid!\n";
    next;
  }
  my %lang_files;
  for my $lang (keys %{ $doc_map{$guid} }) {
    my $fromfile = $docdirsub . '/' . $lang . '/' . $doc_map{$guid}{$lang} . '.' . $doctype;
print "FROMFILE: $fromfile\n";
    my ($ifh, $ofh);
    unless (open $ifh, '<', $fromfile) {
      print "--ERROR: failed opening source $fromfile: $!\n";
      next;
    }
    my $file;
    if ($doctype eq 'pdf') {
      mkdir TO_DIR . $lang, 0777 unless -e TO_DIR . $lang and -d TO_DIR . $lang;
      $file = 'm' . $id . '.' . $doctype;
      my $tofile = TO_DIR . $lang . '/' . $file;
print "TOFILE: $tofile\n";
      unless (open $ofh, '>', $tofile) {
        print "--ERROR: failed opening target $tofile: $!\n";
        next;
      }
      while (<$ifh>) {
        if (/\\\(f:.*\\\)/) {
          s/\\\(f:aaaaaaaaaaaaaa\\\)//g;
          s/\\\(f:aaaaaaaaaaaaaa\\\)//g;
          s/\\\(f:.*\\\)/\\\(____________\\\)/g;
        }
        print $ofh $_;
      }
      close $ofh;
    } else {
      while (<$ifh>) {
        tr/\'//d;
        s/\\\(f\:[^\)]+\)/_____/g;
        $file .= $_;
      }
    }
    close $ifh;
    $lang_files{$lang} = $file;
  }
  next unless keys %lang_files;
  my $update = join ', ', map { $_ . qq/ = '$lang_files{$_}'/ } keys %lang_files;
  print $sqlfh <<"EOSQL";
 INSERT INTO dis (type,title,english,portuguese,russian,spanish,vietnamese,
  chgdate,chgusr,vendor,status,alienkey,usg, site)
 VALUES ('P','$title','$lang_files{'English'}','','','$lang_files{'Spanish'}','',
  '$timestamp',1,'$vendor','A','$id','$id', 0)
GO
EOSQL
}
close $sqlfh;
