#!/usr/bin/perl
use strict;
use warnings;
use Data::Dumper; $Data::Dumper::Sortkeys = 1;
use DBI;
use File::Copy;

use constant DOCDIRROOT    => 'ExitOEM';
use constant TO_DIRROOT    => 'All Vendors CD/';
use constant TO_DIR        => TO_DIRROOT . 'D/';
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

mkdir TO_DIRROOT, 0777 unless -e TO_DIRROOT and -d TO_DIRROOT;

my $dbh = DBI->connect('dbi:ODBC:exitcare')      or die DBI::errstr;
my $pbh = DBI->connect('dbi:ODBC:exitcare_meds') or die DBI::errstr;
$pbh->{'LongReadLen'} = 255; # 'Long Text' fields in MS Access are unruly.

# Retrieve language information
my $sql = 'select distinct Language_GUID, LanguageName from MQ_Languages';
my $sth = $dbh->prepare( $sql );
$sth->execute();
my %lang_map;
while (my $href = $sth->fetchrow_hashref()) {
  $lang_map{ $href->{'Language_GUID'} } = $href->{'LanguageName'};
}

my %lang_by_type;
for my $lang (values %lang_map) {
  $lang_by_type{'pdf'}{$lang} = lc $lang;
  $lang_by_type{'txt'}{$lang} = lc $lang; # if $lang eq 'English' or $lang eq 'Spanish';
}

#print "Language Map: " . Dumper(\%lang_map);
#print "Language by Type: " . Dumper(\%lang_by_type);

# Retrieve instruction ID and name for all instructions
$sql = 'select Document_GUID, DocumentName from MQ_Documents';
$sth = $dbh->prepare( $sql );
$sth->execute();
my %doc_map;
my $id = 0;
while (my $href = $sth->fetchrow_hashref()) {
  $doc_map{ $href->{'Document_GUID'} }{'title'} = $href->{'DocumentName'};
  $doc_map{ $href->{'Document_GUID'} }{'type'}  = INSTRUCTION;
  $doc_map{ $href->{'Document_GUID'} }{'ID'}    = ++$id;
}

# Retrieve instruction ID and name for all pharmacy instructions
$sql = 'select DrugInfoSheet_GUID, DrugInfoSheetName from MQ_DrugInfoSheets';
$sth = $pbh->prepare( $sql );
$sth->execute();
$id = 0;
while (my $href = $sth->fetchrow_hashref()) {
  $doc_map{ $href->{'DrugInfoSheet_GUID'} }{'title'} = $href->{'DrugInfoSheetName'};
  $doc_map{ $href->{'DrugInfoSheet_GUID'} }{'type'}  = PHARMACY;
  $doc_map{ $href->{'DrugInfoSheet_GUID'} }{'ID'}    = ++$id;
}

# Retrieve file IDs for all instructions
$sql = 'select DocumentTranslation_GUID, Document_GUID, Language_GUID from MQ_DocumentTranslations';
$sth = $dbh->prepare( $sql );
$sth->execute();
my %bad_langs;
while (my $href = $sth->fetchrow_hashref()) {
  my ($t_guid, $guid, $lang_id) = @{ $href }{'DocumentTranslation_GUID', 'Document_GUID', 'Language_GUID'};
  if (exists $doc_map{ $guid }) {
    if (exists $lang_map{ $lang_id }) {
      my $lang = $lang_map{ $lang_id };
      unless (exists $doc_map{ $guid }{ $lang }) {
        $doc_map{ $guid }{ $lang }{'file'} = $t_guid;
      } else {
        print "Language $lang already exists for GUID $guid!\n";
      }
    } else {
      print "Language ID $lang_id does not exist in language file!\n" unless $bad_langs{ $lang_id }++;
    }
  } else {
    print "Non-existent GUID: $guid!\n";
  }
}

# Retrieve file IDs for all pharmacy instructions
$sql = 'select DrugInfoSheetTranslation_GUID, DrugInfoSheet_GUID, Language_GUID from MQ_DrugInfoSheetTranslations';
$sth = $pbh->prepare($sql);
$sth->execute();
while (my $href = $sth->fetchrow_hashref()) {
  my ($t_guid, $guid, $lang_id) = @{ $href }{'DrugInfoSheetTranslation_GUID', 'DrugInfoSheet_GUID', 'Language_GUID'};
  if (exists $doc_map{ $guid }) {
    if (exists $lang_map{ $lang_id }) {
      my $lang = $lang_map{ $lang_id };
      unless (exists $doc_map{ $guid }{ $lang }) {
        $doc_map{ $guid }{ $lang }{'file'} = $t_guid;
      } else {
        print "Language $lang already exists for GUID $guid!\n";
      }
    } else {
      print "Language ID $lang_id does not exist in language file!\n" unless $bad_langs{ $lang_id }++;
    }
  } else {
    print "Non-existent GUID: $guid!\n";
  }
}

$dbh->disconnect();
$pbh->disconnect();

print $debug Dumper( \%doc_map );

for my $doctype ('pdf', 'txt') {
  my ($vendor, $docdirsub, $drugdirsub);
  if ($doctype eq 'pdf') {
    $docdirsub  = 'PDF/DI';
    $drugdirsub = 'PDF/DIS';
    $vendor     = 'D';
    mkdir TO_DIR, 0777 unless -e TO_DIR and -d TO_DIR;
  } else {
    my $docdirroot = 'TXT';
    $docdirsub  = $docdirroot . '/' . DISCHARGE_DIR;
    $drugdirsub = $docdirroot . '/' . DRUG_DIR;
    $vendor     = 'F';
  }
  
  my $sqlfile = 'ExitCare-' . $doctype . '.sql';
  open(my $sqlfh, '>:utf8', TO_DIRROOT . $sqlfile) or die "Cannot open SQL file: $!";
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

  for my $lang (keys %{ $lang_by_type{ $doctype } }) {
    print $sqlfh <<EOSQL;
INSERT into dis_languages (vendor, type, description) VALUES ('$vendor', '$lang_by_type{$doctype}{$lang}', '$lang')
GO
EOSQL
}
  my ($min, $hr, $day, $mth, $yr) = (localtime)[1 .. 5];
  my $timestamp = sprintf '%04d%02d%02d0000', $yr + 1900, $mth + 1, $day;
  my $curdate   = sprintf '%04d%02d%02d%02d%02d', $yr + 1900, $mth + 1, $day, $hr, $min;
  
  no warnings 'uninitialized';
  
  my $count = 0;
  for my $guid (keys %doc_map) {
    my $id    = $doc_map{$guid}{'ID'};
    my $title = $doc_map{$guid}{'title'};
    my $type  = $doc_map{$guid}{'type'};
    #delete @{ $doc_map{$guid} }{ 'title', 'type', 'ID' };     # Remove unwanted key/value pairs
    my %lang_files;
    for my $lang (keys %{ $doc_map{$guid} }) {
      next unless grep { $lang eq $_ } values %lang_map;
      my $subdir = $type eq INSTRUCTION ? $docdirsub : $drugdirsub;
      my $fromfile = DOCDIRROOT . '_' . $subdir . '/' . $lang . '/' . $doc_map{$guid}{$lang}{'file'} . '.' . $doctype;
      my ($ifh, $ofh, $file);
      if ($doctype eq 'pdf') {
        #unless (open($ifh, '<', $fromfile)) {
        #  #print "--ERROR: failed opening source $fromfile: $!\n\t$^E\n";
        #  #print "----GUID: |$guid|\n";
        #  #print "----type: |$type|\n";
        #  #print "----subdir: |$subdir|\n";
        #  next;
        #}
        mkdir TO_DIR . $lang, 0777 unless -e TO_DIR . $lang and -d TO_DIR . $lang;
        my $prefix = $type eq PHARMACY ? PHARM_PREFIX : INST_PREFIX;
        $file = $prefix . $id . '.' . $doctype;
        my $tofile = TO_DIR . $lang . '/' . $file;
        copy($fromfile, $tofile) or die "Copy of '$fromfile' to '$tofile' failed: $!";
        #if (-e $tofile) {
        #  warn "$tofile exists";
        #  #print $debug "$tofile exists\n";
        #  #print $debug "GUID: $guid\n";
        #  #print $debug Dumper( \$doc_map{$guid} );
        #  #next;
        #  my $sub_id = 0;
        #  do {
        #    $file = $prefix . $id . '.' . $sub_id++ . '.' . $doctype;
        #    $tofile = TO_DIR . $lang . '/' . $file;
        #  } while (-e $tofile);
        #}
        #unless (open($ofh, '>', $tofile)) {
        #  print "--ERROR: failed opening target $tofile: $!\n";
        #  next;
        #}
        #while (<$ifh>) {
        #  if (/\\\(f:.*\\\)/) {
        #    s/\\\(f:aaaaaaaaaaaaaa\\\)//g;
        #    s/\\\(f:aaaaaaaaaaaaaa\\\)//g;
        #    s/\\\(f:.*\\\)/\\\(____________\\\)/g;
        #  }
        #  print $ofh $_;
        #}
        #close $ofh;
        #close $ifh;
      } else {
        unless (open($ifh, '<:utf8', $fromfile)) {
          #print "--ERROR: failed opening source $fromfile: $!\n\t$^E\n";
          #print "----GUID: |$guid|\n";
          #print "----type: |$type|\n";
          #print "----subdir: |$subdir|\n";
          next;
        }
        {
          local $/;
          $file = <$ifh>;
        }
        $file =~ s/^\x{feff}//; # Remove UTF8 BOM which should only occur in a file, not in a unicode string
        $file =~ s/\\\(f\:[^\)]+\)/_____/g;
        $file = remove_diacritics( $file );
        $file = $dbh->quote( $file );
        $file =~ s/^\'//;
        $file =~ s/\'$//;
        close $ifh;
      }
      $lang_files{$lang} = $file;
    }
    unless (keys %lang_files) {
      print "No languages found for GUID $guid!\n";
      next;
    }
    $title = remove_diacritics( $title );
    $title = substr $title, 0, 80 if length $title > 80;
    $title = $dbh->quote( $title );
    $title =~ s/^\'//;
    $title =~ s/\'$//;
    local $SIG{ __WARN__ } = sub { print $debug "title = |$title|\nid = |$id|\n"; print $debug "$_ = |$lang_files{$_}|\n" for keys %lang_files; };
    print $sqlfh <<"EOSQL";
INSERT INTO dis (type,title,english,portuguese,russian,spanish,vietnamese,chgdate,chgusr,vendor,status,alienkey,usg,site)
VALUES ('$type','$title','$lang_files{'English'}','$lang_files{'Portuguese'}','$lang_files{'Russian'}','$lang_files{'Spanish'}','$lang_files{'Vietnamese'}',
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
  
  print "$count instruction records exported for type $doctype\n";
  
  my $title = $doctype eq 'txt' ? 'Text' : 'PDF';
  open my $ini, '>:utf8', TO_DIRROOT . "medquest$doctype.ini" or die "Cannot open INI file: $!";
  print $ini "title=MedQuest/ExitCare $title\n";
  print $ini "keyword=GO\n";
  print $ini "file=$sqlfile\n";
  print $ini "record_count=$count\n";
  print $ini "dir=D\n" if $doctype eq 'pdf';
  close $ini;
}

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
    '93' => '"',
    '94' => '"',
    'c0' => 'A',
    'c1' => 'A',
    'c2' => 'A',
    'c3' => 'A',
    'c4' => 'A',
    'c5' => 'A',
    'c6' => 'A',
    'c7' => 'C',
    'c8' => 'E',
    'c9' => 'E',
    'ca' => 'E',
    'cb' => 'E',
    'cc' => 'I',
    'cd' => 'I',
    'ce' => 'I',
    'cf' => 'I',
    'd0' => 'D',
    'd1' => 'N',
    'd2' => 'O',
    'd3' => 'O',
    'd4' => 'O',
    'd5' => 'O',
    'd6' => 'O',
    'd8' => 'O',
    'd9' => 'U',
    'da' => 'U',
    'db' => 'U',
    'dc' => 'U',
    'dd' => 'Y',
    'de' => 's',
    'df' => 's',
    'e0' => 'a',
    'e1' => 'a',
    'e2' => 'a',
    'e3' => 'a',
    'e4' => 'a',
    'e5' => 'a',
    'e6' => 'a',
    'e7' => 'c',
    'e8' => 'e',
    'e9' => 'e',
    'ea' => 'e',
    'eb' => 'e',
    'ec' => 'i',
    'ed' => 'i',
    'ee' => 'i',
    'ef' => 'i',
    'f1' => 'n',
    'f2' => 'o',
    'f3' => 'o',
    'f4' => 'o',
    'f5' => 'o',
    'f6' => 'o',
    'f8' => 'o',
    'f9' => 'u',
    'fa' => 'u',
    'fb' => 'u',
    'fc' => 'u',
    'fd' => 'y',
    'ff' => 'y',
  );
  
  $text = join '', map { my $key = sprintf '%2x', ord $_; exists $diacritic_map{ $key } ? $diacritic_map{ $key } : $_; } split '', $text;
  $text =~ s/\x{2013}/\-/g; # Change unicode 'en dash' to hyphen
  $text =~ s/\x{2019}/\'/g; # Change unicode 'right single quotation mark' to single quote
  return $text;
}
