#!/usr/bin/perl
use strict;
use warnings;
use DBI;
#use File::Copy;
use Data::Dumper;

use constant COLUMN_LABEL_MAPPING => {
  'english'    => 'English',
  'spanish'    => 'Spanish',
  'russian'    => 'Russian',
  'chinese'    => 'Chinese',
  'french'     => 'French',
  'vietnamese' => 'Vietnamese',
};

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

open my $debug, '>:utf8', "callibra_txt.$$.debug" or die "Cannot open debug file: $!";
print $debug "version = |$version|\n";

my ($min, $hr, $day, $mth, $yr) = (localtime)[1 .. 5];
my $curdate = sprintf '%4d%02d%02d%02d%02d', $yr + 1900, $mth + 1, $day, $hr, $min;

my $dbh  = DBI->connect( 'dbi:ODBC:callibratxt', undef, undef, { 'odbc_utf8_on' => 1 } ) or die $DBI::errstr;
$dbh->{'ChopBlanks'} = 1;
$dbh->{'LongReadLen'} = 32768; # 'Long Text' fields in MS Access are unruly.
# Just to get quote method
my $idbh = DBI->connect( 'dbi:ODBC:ibex' ) or die $DBI::errstr;
$idbh->{'ChopBlanks'} = 1;

my $sqlfile = 'callibra_txt.sql';
open my $out, '>:utf8', $sqlfile;
print $out <<'EOSQL';
IF (NOT EXISTS (SELECT * FROM syscolumns WHERE id=object_id('dis') AND name='site'))
  BEGIN
    ALTER TABLE dis ADD site TINYINT
    UPDATE dis SET site=0
  END
GO
ALTER TABLE dis ALTER COLUMN arabic nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN armenian nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN chinese nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN farsipersian nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN french nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN hmong nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN khmer nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN korean nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN polish nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN portuguese nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN russian nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN spanish nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN tagalog nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN urdu nvarchar(max)
GO
ALTER TABLE dis ALTER COLUMN vietnamese nvarchar(max)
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
DELETE from dis_languages where vendor = 'G'
GO
delete from dis where vendor = 'G'
GO
EOSQL

my $maint_count = 7;

for my $column (keys %{ COLUMN_LABEL_MAPPING() }) {
  my $label = COLUMN_LABEL_MAPPING->{ $column };
  print $out strip_indent <<"  EOSQL";
    INSERT into dis_languages (vendor, type, description)
    VALUES ('G', '$column', '$label')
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
my $sql = "SELECT EnglishText, SpanishText, RussianText, ChineseText, FrenchText, VietnameseText, RootVariationID as id, RootVariationName as title
           FROM DCExport";
my $sth = $dbh->prepare( $sql ) or die "Cannot prepare $sql - " . $dbh->errstr();
$sth->execute() or die $sth->errstr();
while (my $href = $sth->fetchrow_hashref()) {
  my $title = $idbh->quote( substr( $href->{'title'}, 0, 80) );
  my $english    = $idbh->quote( $href->{   'EnglishText'} );
  my $spanish    = $idbh->quote( $href->{   'SpanishText'} );
  my $russian    = $idbh->quote( $href->{   'RussianText'} );
  my $chinese    = $idbh->quote( $href->{   'ChineseText'} );
  my $french     = $idbh->quote( $href->{    'FrenchText'} );
  my $vietnamese = $idbh->quote( $href->{'VietnameseText'} );
  
  # Only continue if we have content for at least one language
  if ($english or $spanish or $russian or $chinese or $french or $vietnamese) {
    local $SIG{__WARN__} = sub { print "title=|$title|\nID=|$href->{'id'}|\n$_[0]"; };
    print $out strip_indent <<"    EOSQL";
      INSERT INTO dis (type, title, english, spanish, russian, chinese, french, vietnamese, chgdate, chgusr, vendor, status, alienkey, site)
      VALUES ('I', $title, $english, $spanish, $russian, $chinese, $french, $vietnamese, '$curdate', 1, 'G' ,'A', '$href->{'id'}', 0)
      GO
    EOSQL
    $count++;
    $dci_count++;
  }
}
$sth->finish();

# Pharmacy instructions
my $med_count = 0;
$sql = 'SELECT UIDNum as id, MedInstrClass as title, EnglishText, SpanishText, RussianText, ChineseText
        FROM [DC123-MedInstructionsExport]';
$sth = $dbh->prepare( $sql ) or die "Cannot prepare $sql - " . $dbh->errstr();
$sth->execute() or die $sth->errstr();
while (my $href = $sth->fetchrow_hashref()) {
  print $debug Dumper( $href );
  my $title = $idbh->quote( substr( $href->{'title'}, 0, 80) );
  my $english = $idbh->quote( $href->{'EnglishText'} );
  my $spanish = $idbh->quote( $href->{'SpanishText'} );
  my $russian = $idbh->quote( $href->{'RussianText'} );
  my $chinese = $idbh->quote( $href->{'ChineseText'} );
  
  # Only continue if we have content for at least one language
  if ($english or $spanish or $russian or $chinese) {
    print $out strip_indent <<"    EOSQL";
      INSERT INTO dis (type, title, english, spanish, russian, chinese, chgdate, chgusr, vendor, status, alienkey, site)
        VALUES ('P', $title, $english, $spanish, $russian, $chinese, '$curdate', 1, 'G', 'A', '$href->{'id'}', 0)
      GO
    EOSQL
    $count++;
    $med_count++;
  }
}
$sth->finish();

print $out <<"EOSQL";
IF (EXISTS (SELECT vendor FROM dci_version WHERE vendor='G'))
  UPDATE dci_version SET date_created='$curdate', version = '$version', date_loaded = current_timestamp
    WHERE vendor='G'
ELSE
  INSERT into dci_version (vendor, date_created, version)
  VALUES ('G', '$curdate', '$version')
GO
IF (EXISTS (SELECT vendor FROM content_version WHERE vendor='G'))
  UPDATE content_version SET date_created='$curdate', version = '$version', date_loaded = current_timestamp
    WHERE vendor='G'
ELSE
  INSERT into content_version (vendor, date_created, version)
  VALUES ('G', '$curdate', '$version')
GO
EOSQL
$maint_count += 2;
close $out;

print STDERR "$count total instruction records exported\n";
print STDERR "$dci_count DCI instruction records exported\n";
print STDERR "$med_count pharmacy instruction records exported\n";
$dbh->disconnect();

open my $ini, '>', "callibra_txt.ini" or die "Cannot open INI file: $!";
print $ini "title=Callibra (Text)\n";
print $ini "keyword=GO\n";
print $ini "file=$sqlfile\n";
print $ini "record_count=" . ($count + $maint_count) . "\n";
close $ini;
