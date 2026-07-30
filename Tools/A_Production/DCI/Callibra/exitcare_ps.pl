#!/usr/bin/perl
use strict;
use warnings;
use Data::Dumper; $Data::Dumper::Sortkeys = 1;
use DBI;
use File::Copy;
use Devmsg;

use constant DOCDIRROOT    => 'ExitOEM';
use constant TO_DIR        => 'D';
use constant DISCHARGE_DIR => 'DI';
use constant DRUG_DIR      => 'DIS';
use constant {
  INSTRUCTION  => 'I',
  INST_PREFIX  => 'i',
  PHARMACY     => 'P',
  PHARM_PREFIX => 'm',
};

usage() unless @ARGV;
my $version = shift @ARGV;

open(my $debug, '>:utf8', "exitcare.$$.debug") or die "Cannot open debug file: $!";
print $debug "version = |$version|\n";

mkdir TO_DIR, 0777 unless -e TO_DIR and -d TO_DIR;

my $dbh = DBI->connect('dbi:ODBC:exitcare')      or die DBI::errstr;
my $pbh = DBI->connect('dbi:ODBC:exitcare_meds') or die DBI::errstr;
$dbh->{'LongReadLen'} = 255; # 'Long Text' fields in MS Access are unruly.
$pbh->{'LongReadLen'} = 255; # 'Long Text' fields in MS Access are unruly.
my @languages;               # Array of which languages we've seen

## Retrieve DCI Information
my $sql = '
SELECT d.Document_GUID, d.DocumentName, l.LanguageName, t.DocumentFileName
FROM   MQ_Documents AS d, MQ_DocumentTranslations AS t, MQ_Languages AS l
WHERE  d.Document_GUID = t.Document_GUID AND
       t.Language_GUID = l.Language_GUID
';
my $sth = $dbh->prepare($sql) or die "Could not prepare initial sql statement: " . $dbh->errstr();
$sth->execute();
my %doc_map;
my $id = 0;
while (my $r = $sth->fetchrow_hashref()) {
  #print Dumper $r; exit;
  #$VAR1 = {
  #  'DocumentFileName' => 'DI\\Spanish\\{6c687b82-2a24-4538-9a18-7e6405ae60cf}.pdf',
  #  'DocumentName' => 'Smoke Inhalation, Mild',
  #  'Document_GUID' => '{641AA4FA-02F7-4B0F-BE7E-1A0EAD02BA63}',
  #  'LanguageName' => 'Spanish'
  #};
  my $guid = $r->{'Document_GUID'};
  my $Lang = $r->{'LanguageName'};
  push(@languages, $Lang) unless $Lang ~~ @languages; # Record which languages we've seen
  my $lang = lc $Lang;
  if (exists $doc_map{$guid}) {
    $doc_map{$guid}{ $lang } = $r->{'DocumentFileName'};
  } else {
    $doc_map{$guid}{'title'} = $r->{'DocumentName'};
    $doc_map{$guid}{'type' } = INSTRUCTION;
    $doc_map{$guid}{ $lang } = $r->{'DocumentFileName'};
    $doc_map{$guid}{'ID'   } = ++$id;
  }
  #print Dumper \%doc_map; exit;
  #$VAR1 = {
  #'6c687b82-2a24-4538-9a18-7e6405ae60cf' => {
  #  'ID' => 1,
  #  'spanish' => 'DI\\Spanish\\{6c687b82-2a24-4538-9a18-7e6405ae60cf}.pdf',
  #  'title' => 'Smoke Inhalation, Mild',
  #  'type' => 'I'
  #}
}
$sth->finish();

## Retrieve Pharmacy Information


# Retrieve language information
#$sql = 'select distinct Language_GUID, LanguageName from MQ_Languages';
#$sth = $dbh->prepare( $sql );
#$sth->execute();
#my %lang_map;
#while (my $href = $sth->fetchrow_hashref()) {
#  $lang_map{ $href->{'Language_GUID'} } = $href->{'LanguageName'};
#}

#my %lang_by_type;
#for my $lang (values %lang_map) {
#  $lang_by_type{'ps' }{$lang} = lc $lang;
#  $lang_by_type{'txt'}{$lang} = lc $lang; # if $lang eq 'English' or $lang eq 'Spanish';
#}

#print "Language Map: " . Dumper(\%lang_map);
#print "Language by Type: " . Dumper(\%lang_by_type);

# Retrieve instruction ID and name for all instructions
#$sql = 'select Document_GUID, DocumentName from MQ_Documents';
#$sth = $dbh->prepare( $sql );
#$sth->execute();
#my $id = 0;
#while (my $href = $sth->fetchrow_hashref()) {
#  $doc_map{ $href->{'Document_GUID'} }{'title'} = $href->{'DocumentName'};
#  $doc_map{ $href->{'Document_GUID'} }{'type'}  = INSTRUCTION;
#  $doc_map{ $href->{'Document_GUID'} }{'ID'}    = ++$id;
#}

# Retrieve instruction ID and name for all pharmacy instructions
#$sql = 'select DrugInfoSheet_GUID, DrugInfoSheetName from MQ_DrugInfoSheets';
#$sth = $pbh->prepare( $sql );
#$sth->execute();
#$id = 0;
#while (my $href = $sth->fetchrow_hashref()) {
#  $doc_map{ $href->{'DrugInfoSheet_GUID'} }{'title'} = $href->{'DrugInfoSheetName'};
#  $doc_map{ $href->{'DrugInfoSheet_GUID'} }{'type'}  = PHARMACY;
#  $doc_map{ $href->{'DrugInfoSheet_GUID'} }{'ID'}    = ++$id;
#}

# Retrieve file IDs for all instructions
#$sql = 'select DocumentTranslation_GUID, Document_GUID, Language_GUID from MQ_DocumentTranslations';
#$sth = $dbh->prepare( $sql );
#$sth->execute();
#my %bad_langs;
#while (my $href = $sth->fetchrow_hashref()) {
#  my ($t_guid, $guid, $lang_id) = @{ $href }{'DocumentTranslation_GUID', 'Document_GUID', 'Language_GUID'};
#  if (exists $doc_map{ $guid }) {
#    if (exists $lang_map{ $lang_id }) {
#      my $lang = $lang_map{ $lang_id };
#      unless (exists $doc_map{ $guid }{ $lang }) {
#        $doc_map{ $guid }{ $lang }{'file'} = $t_guid;
#      } else {
#        print "Language $lang already exists for GUID $guid!\n";
#      }
#    } else {
#      print "Language ID $lang_id does not exist in language file!\n" unless $bad_langs{ $lang_id }++;
#    }
#  } else {
#    print "Non-existent Instruction GUID: $guid!\n";
#  }
#}

# Retrieve file IDs for all pharmacy instructions
#$sql = 'select DrugInfoSheetTranslation_GUID, DrugInfoSheet_GUID, Language_GUID from MQ_DrugInfoSheetTranslations';
#$sth = $pbh->prepare($sql);
#$sth->execute();
#while (my $href = $sth->fetchrow_hashref()) {
#  my ($t_guid, $guid, $lang_id) = @{ $href }{'DrugInfoSheetTranslation_GUID', 'DrugInfoSheet_GUID', 'Language_GUID'};
#  if (exists $doc_map{ $guid }) {
#    if (exists $lang_map{ $lang_id }) {
#      my $lang = $lang_map{ $lang_id };
#      unless (exists $doc_map{ $guid }{ $lang }) {
#        $doc_map{ $guid }{ $lang }{'file'} = $t_guid;
#      } else {
#        devmsg( "Language $lang already exists for GUID $guid!\n");
#      }
#    } else {
#      devmsg( "Language ID $lang_id does not exist in language file!\n") unless $bad_langs{ $lang_id }++;
#    }
#  } else {
#    devmsg( "Non-existent Pharmacy GUID: $guid!\n");
#  }
#}

## Retrieve Drug Sheet Information
$sql = '
SELECT d.DrugInfoSheet_GUID, d.DrugInfoSheetName, l.LanguageName, t.FileName
FROM   MQ_DrugInfoSheets AS d, MQ_DrugInfoSheetTranslations AS t, MQ_Languages AS l
WHERE  d.DrugInfoSheet_GUID = t.DrugInfoSheet_GUID AND
       t.Language_GUID = l.Language_GUID
';
$sth = $pbh->prepare($sql) or die "Could not prepare initial sql statement: " . $pbh->errstr();
$sth->execute();
$id = 0;
while (my $r = $sth->fetchrow_hashref()) {
  #print Dumper $r; exit;
  my $guid = $r->{'DrugInfoSheet_GUID'};
  my $Lang = $r->{'LanguageName'};
  push(@languages, $Lang) unless $Lang ~~ @languages; # Record which languages we've seen
  my $lang = lc $Lang;
  if (exists $doc_map{$guid}) {
    $doc_map{$guid}{ $lang } = $r->{'FileName'};
  } else {
    $doc_map{$guid}{'title'} = $r->{'DrugInfoSheetName'};
    $doc_map{$guid}{'type' } = PHARMACY;
    $doc_map{$guid}{ $lang } = $r->{'FileName'};
    $doc_map{$guid}{'ID'   } = ++$id;
  }
}

$dbh->disconnect();
$pbh->disconnect();

print $debug Dumper( \%doc_map );

my ($vendor, $docdirsub, $drugdirsub);
$docdirsub  = 'PS/DI';
$drugdirsub = 'PS/DIS';
$vendor     = 'D';
mkdir TO_DIR, 0777 unless -e TO_DIR and -d TO_DIR;

my $sqlfile = 'exitcare-ps.sql';
open(my $sqlfh, '>:utf8', $sqlfile) or die "Cannot open SQL file: $!";
print $sqlfh <<EOSQL;
IF (NOT EXISTS (SELECT * FROM syscolumns WHERE id=object_id('dis') AND name='site'))
  BEGIN
    ALTER TABLE dis ADD site TINYINT
    UPDATE dis SET site=0
  END
GO
IF (NOT EXISTS (SELECT * FROM sysobjects WHERE id=object_id('dci_version') AND OBJECTPROPERTY(id, 'IsUserTable') = 1))
  BEGIN
    CREATE TABLE [dbo].[dci_version] (
      [vendor] [char](1),
      [date_loaded] [datetime] not null default current_timestamp,
      [date_created] [char](12),
      [version] [varchar](255)
    ) ON [PRIMARY]
  END
GO
IF (OBJECT_ID('dbo.dis_languages','U') IS NULL)
  BEGIN
    CREATE TABLE [dbo].[dis_languages] (
      [vendor] [char](1) NOT NULL,
      [type] [varchar](25) NOT NULL,
      [description] [varchar](35) NOT NULL
    ) ON [PRIMARY]
  END
GO
DELETE from dis_languages where vendor = '$vendor'
GO
delete from dis where vendor = '$vendor'
GO
EOSQL

#devmsg('Languages: ' . Dumper(\@languages));

foreach my $Lang (@languages) {
  my $lang = lc($Lang);
  print $sqlfh <<EOSQL;
INSERT into dis_languages (vendor, type, description) VALUES ('$vendor', '$lang', '$Lang')
GO
EOSQL
}
my ($min, $hr, $day, $mth, $yr) = (localtime)[1 .. 5];
my $timestamp = sprintf '%04d%02d%02d0000', $yr + 1900, $mth + 1, $day;
my $curdate   = sprintf '%04d%02d%02d%02d%02d', $yr + 1900, $mth + 1, $day, $hr, $min;

#no warnings 'uninitialized';
#devmsg('doc map: ' . Dumper \%doc_map); exit;
#$VAR1 = {
#  'ID' => 1,
#  'english' => 'DI\\English\\{e0b0386c-668a-4163-8b35-38061df339e6}.pdf',
#  'portuguese' => 'DI\\Portuguese\\{dce23e3f-2da0-485f-88c9-a498517eec98}.pdf',
#  'russian' => 'DI\\Russian\\{b01ab32f-eca7-48f0-9980-6a33f279884c}.pdf',
#  'spanish' => 'DI\\Spanish\\{6c687b82-2a24-4538-9a18-7e6405ae60cf}.pdf',
#  'title' => 'Smoke Inhalation, Mild',
#  'type' => 'I'
#};
my $count = 0;
for my $guid (sort guid_sort keys %doc_map) {
	my %d = %{$doc_map{$guid}};
  my $id    = $d{'ID'};
  my $title = $d{'title'};
  my $type  = $d{'type'};
  #devmsg('this: ' . Dumper( \%d ) ); #exit;
  my ($ifh, $ofh, $file);
  for my $Lang (@languages) {
    my $lang = lc($Lang);
    my $subdir = $type eq INSTRUCTION ? $docdirsub : $drugdirsub;
    #devmsg("this $lang: " . Dumper $doc_map{$guid}{$lang});
    if (!exists $d{$lang}) { # skip this language, and make as null for the DB
      $d{$lang} = 'NULL';
      next;
    }
    $d{$lang} =~ /(\{.*\})/;
    my $file_guid = $1;
    my $fromfile = 'PS/' . $Lang . '/' . $file_guid . '.ps';
    my $ldir = TO_DIR . '/' . $Lang;
    mkdir($ldir, 0777) unless -e ($ldir) and -d ($ldir);
    my $prefix = $type eq PHARMACY ? PHARM_PREFIX : INST_PREFIX;
    $file = $prefix . $id . '.ps';
    #devmsg("file($file)");
    my $tofile = "$ldir/$file";
    if (! (-e $tofile)) { # copy only if it doesn't already exist
      copy($fromfile, $tofile) or die "Copy of '$fromfile' to '$tofile' failed: $!";
    }
    $d{$lang} = "'$file'"; # set filename for the db, with quotes
  }
  $title = remove_diacritics( $title );
  $title = substr $title, 0, 80 if length $title > 80;
  $title = $dbh->quote( $title );
  $title =~ s/^\'//;
  $title =~ s/\'$//;
  #local $SIG{ __WARN__ } = sub { print $debug "title = |$title|\nid = |$id|\n"; };
  foreach my $Lang (@languages) {
    
  }
  print $sqlfh <<"EOSQL";
INSERT INTO dis (type,title,english,portuguese,russian,spanish,vietnamese,chgdate,chgusr,vendor,status,alienkey,usg,site)
VALUES ('$type','$title',$d{'english'},$d{'portuguese'},$d{'russian'},$d{'spanish'},$d{'vietnamese'},
        '$timestamp',1,'$vendor','A','$id','$id',0)
GO
EOSQL

  $count++;
}
print $sqlfh <<"EOSQL";
IF (EXISTS (SELECT vendor FROM dci_version WHERE vendor='$vendor'))
  UPDATE dci_version
     SET date_created='$curdate', version = '$version', date_loaded = current_timestamp
   WHERE vendor='$vendor'
ELSE
  INSERT into dci_version (vendor, date_created, version)
  VALUES ('$vendor', '$curdate', '$version')
GO
EOSQL
close $sqlfh;

devmsg( "$count instruction records exported\n");

open my $ini, '>:utf8', 'exitcare-ps.ini' or die "Cannot open INI file: $!";
print $ini "title=MedQuest/ExitCare PS\n";
print $ini "keyword=GO\n";
print $ini "file=$sqlfile\n";
print $ini "dir=$vendor\n";
print $ini "record_count=$count\n";
close $ini;


sub usage {
  print <<"  EOUSAGE";
  
  Usage: $0 version
  
  where:
    version: ExitCare version number
  
  EOUSAGE
  exit 1;
}

sub remove_diacritics {
  my $text = shift;
  my %diacritic_map = (
    '93' => '"', '94' => '"', 'c0' => 'A', 'c1' => 'A', 'c2' => 'A', 'c3' => 'A', 'c4' => 'A', 'c5' => 'A',
    'c6' => 'A', 'c7' => 'C', 'c8' => 'E', 'c9' => 'E', 'ca' => 'E', 'cb' => 'E', 'cc' => 'I', 'cd' => 'I',
    'ce' => 'I', 'cf' => 'I', 'd0' => 'D', 'd1' => 'N', 'd2' => 'O', 'd3' => 'O', 'd4' => 'O', 'd5' => 'O',
    'd6' => 'O', 'd8' => 'O', 'd9' => 'U', 'da' => 'U', 'db' => 'U', 'dc' => 'U', 'dd' => 'Y', 'de' => 's',
    'df' => 's', 'e0' => 'a', 'e1' => 'a', 'e2' => 'a', 'e3' => 'a', 'e4' => 'a', 'e5' => 'a', 'e6' => 'a',
    'e7' => 'c', 'e8' => 'e', 'e9' => 'e', 'ea' => 'e', 'eb' => 'e', 'ec' => 'i', 'ed' => 'i', 'ee' => 'i',
    'ef' => 'i', 'f1' => 'n', 'f2' => 'o', 'f3' => 'o', 'f4' => 'o', 'f5' => 'o', 'f6' => 'o', 'f8' => 'o',
    'f9' => 'u', 'fa' => 'u', 'fb' => 'u', 'fc' => 'u', 'fd' => 'y', 'ff' => 'y',
  );
  
  $text = join '', map { my $key = sprintf '%2x', ord $_; exists $diacritic_map{ $key } ? $diacritic_map{ $key } : $_; } split '', $text;
  $text =~ s/\x{2013}/\-/g; # Change unicode 'en dash' to hyphen
  $text =~ s/\x{2019}/\'/g; # Change unicode 'right single quotation mark' to single quote
  return $text;
}

sub guid_sort {
  $doc_map{$a}{'ID'} <=> $doc_map{$b}{'ID'}
}