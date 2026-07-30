#!/usr/bin/perl
use strict;
use warnings;
use DBI;
use File::Copy;
use Data::Dumper;

use constant TO_DIR => 'K/';

use constant COLUMN_LABEL_MAPPING => {
  'english'    => 'English',
  'spanish'    => 'Spanish',
  'urdu'       => 'Spanish/English',
  'russian'    => 'Russian',
  'chinese'    => 'Chinese',
  'french'     => 'French',
  'vietnamese' => 'Vietnamese',
};
use constant DCI        => 'I';
use constant MED        => 'P';
use constant INST_TYPES => [ DCI, MED ];

sub strip_indent {
  my $string = shift;
  $string =~ s/^\s{4}//gm;
  return $string;
}

my $version = shift;
unless ($version) {
  print "Version is required\n";
  exit;
}

open my $debug, '>:utf8', "callibra_pdf.$$.debug" or die "Cannot open debug file: $!";
print $debug "version = |$version|\n";

mkdir TO_DIR, 0777 unless -e TO_DIR and -d TO_DIR;
for my $subdir (keys %{ COLUMN_LABEL_MAPPING() }) {
  mkdir TO_DIR . $subdir, 0777 unless -e TO_DIR . $subdir and -d TO_DIR . $subdir;
}

my ($min, $hr, $day, $mth, $yr) = (localtime)[1 .. 5];
my $curdate = sprintf '%4d%02d%02d%02d%02d', $yr + 1900, $mth + 1, $day, $hr, $min;

my $dbh1 = DBI->connect( 'dbi:ODBC:callibrapdfpharm' ) or die $DBI::errstr;
my $dbh2 = DBI->connect( 'dbi:ODBC:callibrapdfmed'   ) or die $DBI::errstr;
$dbh1->{'ChopBlanks'} = 1; $dbh2->{'ChopBlanks'} = 1;
# Just to get quote method
my $idbh = DBI->connect( 'dbi:ODBC:ibex' ) or die $DBI::errstr;
$idbh->{'ChopBlanks'} = 1;

my $sqlfile = 'callibra_pdf.sql';
open my $out, '>:utf8', $sqlfile or die "Cannot open $sqlfile: $!";
print $out <<'EOSQL';
IF (NOT EXISTS (SELECT * FROM syscolumns WHERE id=object_id('dis') AND name='site'))
  BEGIN
    ALTER TABLE dis ADD site TINYINT
    UPDATE dis SET site=0
  END
GO
if ((select length from syscolumns where id=object_id('dis') and name='alienkey') < 20)
  begin
    alter table dis alter column alienkey varchar(20)
  end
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
IF (NOT EXISTS (SELECT * FROM sysobjects WHERE id=object_id('content_version') AND OBJECTPROPERTY(id, 'IsUserTable') = 1))
  BEGIN
    CREATE TABLE [dbo].[content_version] (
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
DELETE from dis_languages where vendor = 'K'
GO
delete from dis where vendor = 'K'
GO
EOSQL

my $maint_count = 7;

for my $column (keys %{ COLUMN_LABEL_MAPPING() }) {
  my $label = COLUMN_LABEL_MAPPING->{ $column };
  print $out strip_indent <<"  EOSQL";
    INSERT into dis_languages (vendor, type, description)
    VALUES ('K', '$column', '$label')
    GO
    IF (NOT EXISTS (SELECT * FROM syscolumns WHERE id=object_id('dis') AND name='$column'))
      BEGIN
        ALTER TABLE dis ADD $column TEXT
      END
    GO
  EOSQL
  $maint_count += 2;
}

# Process non-pharmacy instructions
my $count = 0;
my $dci_count = 0;
my $med_count = 0;
for my $inst_type (@{ INST_TYPES() }) {
  my $sql = $inst_type eq DCI ?
    "SELECT English, Spanish, SpanishEnglish, Russian, Chinese, French, Vietnamese,
            RootVariationID as id, RootVariationName as title
     FROM   DCExportRTF"
    :
    "SELECT English, Spanish, SpanishEnglish, Russian, Chinese,
            UID as id, [MedInstrClass-English] as title
     FROM   DCExportMedRTF"
  ;
  my $dbh        = $inst_type eq DCI ? $dbh1       : $dbh2;
  my $inst_count = $inst_type eq DCI ? \$dci_count : \$med_count;
  
  my $sth = $dbh->prepare( $sql ) or die "Cannot prepare $sql - " . $dbh->errstr();
  $sth->execute() or die "sql = $sql\n" . $sth->errstr();
  while (my $href = $sth->fetchrow_hashref()) {
    print $debug Dumper( $href );
    my $title = $idbh->quote( substr( $href->{'title'}, 0, 80) );
    #for (qw/ eng_file span_file rus_file chinese_file french_file viet_file /) {
    #  $href->{$_} =~ s#\.rtf$#.pdf#i if $href->{$_};
    #}
    for (qw/ English Spanish SpanishEnglish Russian Chinese French Vietnamese /) {
      next if !defined $href->{$_};
      $href->{$_} =~ s#\.rtf$#.pdf#i;
    }
    # English and Spanish should exist for all instruction content
    # The other languages may or may not exist
    my $englishfile = 'PDF/English/' . $href->{'English'};
    unless (-e $englishfile) {
      warn "$englishfile does not exist: $!";
      next;
    }
    unless (copy( $englishfile, TO_DIR . 'English/'. $href->{'English'} )) {
      warn "Could not copy $englishfile to " . TO_DIR . "English: $! --- $^E";
      next;
    }
    my $spanishfile = 'PDF/Spanish/' . $href->{'Spanish'};
    unless (-e $spanishfile) {
      warn "$spanishfile does not exist: $!";
      next;
    }
    unless (copy( $spanishfile, TO_DIR . 'Spanish/'. $href->{'Spanish'} )) {
      warn "Could not copy $spanishfile to " . TO_DIR . "Spanish: $! --- $^E";
      next;
    }
    
    my %other_files = (
      'SpanishEnglish' => {
        'file'   => ($href->{'SpanishEnglish'} ? 'PDF/Spanish/' . $href->{'SpanishEnglish'} : ''),
        'column' => 'urdu',
      },
      'Russian' => {
        'file'   => ($href->{'Russian'} ? 'PDF/Russian/' . $href->{'Russian'} : ''),
        'column' => 'russian',
      },
      'Chinese' => {
        'file'   => ($href->{'Chinese'} ? 'PDF/Chinese/' . $href->{'Chinese'} : ''),
        'column' => 'chinese',
      },
      'French' => {
        'file'   => ($href->{'French'}  ? 'PDF/French/' . $href->{'French'} : ''),
        'column' => 'french',
      },
      'Vietnamese' => {
        'file'   => ($href->{'Vietnamese'} ? 'PDF/Vietnamese/' . $href->{'Vietnamese'} : ''),
        'column' => 'vietnamese',
      },
    );
    
    print $debug Dumper( \%other_files );
    my $columns = 'english,spanish,';
    my $values  = (join ',', map { "'$_'" } @{ $href }{ 'English', 'Spanish' }) . ',';
    print $debug "columns = |$columns|\nvalues  = |$values|\n";
    for my $lang (keys %other_files) {
      if ($href->{ $lang } and -e $other_files{ $lang }{ 'file' }) {
        unless (copy( $other_files{ $lang }{ 'file' }, TO_DIR . $other_files{ $lang }{ 'column' } . '/' . $href->{ $lang } )) {
          warn "Could not copy $other_files{ $lang }{ 'file' } to " . TO_DIR . "$other_files{ $lang }{ 'column' } : $! --- $^E";
          next;
        }
        $columns .= $other_files{ $lang }{ 'column' } . ',';
        $values  .= "'$href->{ $lang }',";
      }
    }
    print $debug "columns = |$columns|\nvalues  = |$values|\n";
    
    local $SIG{__WARN__} = sub { print "title=|$title|\nID=|$href->{'id'}|\n$_[0]"; };
    my $ret = print $out strip_indent <<"    EOSQL";
      INSERT INTO dis (type, title, $columns chgdate, chgusr, vendor, status, alienkey, site)
        VALUES ('$inst_type', $title, $values '$curdate', 1, 'K', 'A', '$href->{'id'}', 0)
      GO
    EOSQL
    unless ($ret) {
      print $debug "inst_type = |$inst_type|\ntitle = |$title|\ncurdate = |$curdate|\nhref->{'id'} = |$href->{'id'}|\n";
    }
    $count++;
    ${ $inst_count }++;
  }
  $sth->finish();
}

$dbh1->disconnect();
$dbh2->disconnect();

print $out <<"EOSQL";
IF (EXISTS (SELECT vendor FROM dci_version WHERE vendor='K'))
  UPDATE dci_version SET date_created='$curdate', version = '$version', date_loaded = current_timestamp
    WHERE vendor='K'
ELSE
  INSERT into dci_version (vendor, date_created, version)
  VALUES ('K', '$curdate', '$version')
GO
IF (EXISTS (SELECT vendor FROM content_version WHERE vendor='K'))
  UPDATE content_version SET date_created='$curdate', version = '$version', date_loaded = current_timestamp
    WHERE vendor='K'
ELSE
  INSERT into content_version (vendor, date_created, version)
  VALUES ('K', '$curdate', '$version')
GO
EOSQL
$maint_count += 2;

print STDERR "$count total instruction records exported\n";
print STDERR "$dci_count DCI instruction records exported\n";
print STDERR "$med_count pharmacy instruction records exported\n";

open my $ini, '>', 'callibra_pdf.ini' or die "Cannot open INI file: $!";
print $ini "title=Callibra (PDF)\n";
print $ini "keyword=GO\n";
print $ini "file=$sqlfile\n";
print $ini "record_count=" . ($count + $maint_count) . "\n";
print $ini "dir=K\n";
close $ini;
