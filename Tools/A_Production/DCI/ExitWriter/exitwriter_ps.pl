use strict;
use warnings;
use DBI;
use File::Basename;
use Data::Dumper;

use constant  EW_MED_TYPE       =>  '3';
use constant  MEDICATION_TYPE   =>  'P';
use constant  INSTRUCTION_TYPE  =>  'I';
use constant  ENGLISH           =>  1;
use constant  SPANISH           =>  2;
#use constant  LANGUAGES         =>  qw/ English Spanish /;
use constant  TO_DIR_ROOT       =>  'All Vendors CD/';
use constant  TO_DIR            =>  TO_DIR_ROOT . 'J/';
use constant  FROM_DIR_ROOT     =>  'PS/';

my $version = shift;
unless ($version) {
  print "Version is required\n";
  exit;
}

open my $debug, '>>', 'debug_ps.txt'  or die "Cannot open debug_ps.txt: $!";

my $dbh = DBI->connect( 'dbi:ODBC:exitwriter_ps' ) or die DBI::errstr;
my $sql = q/ select Language_ID, Language_Name from Languages where Language_ID in (1, 2) /;
my $sth = $dbh->prepare( $sql );
$sth->execute;
my %languages;
while (my $href = $sth->fetchrow_hashref) {
  $languages{ $href->{'Language_ID'} } = ucfirst $href->{'Language_Name'};
}
$sth->finish;

open my $toobig, '>', 'toobig_ps.txt' or die "Cannot open toobig_ps.txt: $!";
my ($min, $hr, $day, $mth, $yr) = (localtime)[1 .. 5];
my $timestamp = sprintf '%04d%02d%02d0000',     $yr + 1900, $mth + 1, $day;
my $curdate   = sprintf '%04d%02d%02d%02d%02d', $yr + 1900, $mth + 1, $day, $hr, $min;

open my $out, '>', 'exitwriter_ps.sql';
print $out <<EOSQL;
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
DELETE from DIS where vendor = 'J'
GO
EOSQL

my $COUNT = 3;

# Make sure destination directories are there
mkdir TO_DIR_ROOT, 0777 unless -e TO_DIR_ROOT and -d TO_DIR_ROOT;
mkdir TO_DIR,      0777 unless -e TO_DIR      and -d TO_DIR;
for (values %languages) {
  mkdir TO_DIR . $_,  0777 unless -e TO_DIR . $_ and -d TO_DIR . $_;
}

$sql = 'select FileName, Doc_ID, Document_Name, Language_ID, CategoryID from DocumentTranslations where Language_ID in (1, 2)';
$sth = $dbh->prepare( $sql );
$sth->execute;
my (%good_files, %missing_files, %alltitles);
while (my $href = $sth->fetchrow_hashref) {
  $href->{'Doc_ID'}        = int $href->{'Doc_ID'};
  my $unquoted_name = $href->{'Document_Name'};
  #$href->{'Document_Name'} = substr $href->{'Document_Name'}, 0, 80 if length $href->{'Document_Name'} > 80;
  if (length $href->{'Document_Name'} > 80) {
    print STDERR "--WARN: Document title over 80 => $href->{'Doc_ID'}\n";
    next;
  }
  $href->{'Document_Name'} = $dbh->quote( $href->{'Document_Name'} );
  $href->{'Document_Name'} =~ s/^'//;
  $href->{'Document_Name'} =~ s/'$//;
  my $psfile  = 'j' . $href->{'Doc_ID'} . '.ps';
  my $base    = basename( $href->{'FileName'}, '.rtf' );
  my $srcfile = FROM_DIR_ROOT . $base . '.ps';
  my $ifh;
  unless (open $ifh, '<', $srcfile) {
    $missing_files{ $href->{'FileName'} } = 1;
    print STDERR "--ERROR: failed opening source $srcfile: $!\n";
    next;
  }
  my $destfile = TO_DIR . "$languages{ $href->{'Language_ID'} }/$psfile";
  my $ofh;
  unless (open $ofh, '>', $destfile) {
    print STDERR "--ERROR: failed opening output $destfile: $!\n";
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
  close $ifh;
  close $ofh;
  $alltitles{ $href->{'Doc_ID'} }{ 'category' }                              = $href->{ 'CategoryID' } eq EW_MED_TYPE ? MEDICATION_TYPE : INSTRUCTION_TYPE;
  $alltitles{ $href->{'Doc_ID'} }{ 'title' }                                 = $href->{'Document_Name'};
  $alltitles{ $href->{'Doc_ID'} }{ $href->{'Language_ID'} }{ 'file' }        = $psfile;
  $alltitles{ $href->{'Doc_ID'} }{ $href->{'Language_ID'} }{'unquoted_name'} = $unquoted_name;
}

# Get title synonyms
my %synonyms;
$sql = 'select Doc_ID, Title from Keywords';
$sth = $dbh->prepare( $sql );
$sth->execute;
while (my $href = $sth->fetchrow_hashref) {
  $href->{ 'Doc_ID' } = int $href->{ 'Doc_ID' };
  next unless exists $alltitles{ $href->{ 'Doc_ID' } };   # Skip non-existant doc IDs

  ## Skip all synonyms that are longer than 80 characters
  #if (length $href->{ 'Title' } > 80) {
  #  print $toobig "Synonym: $href->{'Title'}\n";
  #  next;
  #}

  ## Skip if length of title and synonym are both greater than 40 characters
  #if (length $href->{ 'Title' } > 40 and length $alltitles{ $alltitles{ $href->{ 'Doc_ID' } }{ ENGLISH() }{ 'unquoted_name' } } > 40 ) {
  #  print $toobig "Synonym+Title: $href->{'Title'}\n";
  #  next;
  #}

  ## Prepend synonym to title
  #$href->{ 'Title' } .= ':' . $alltitles{ $href->{ 'Doc_ID' } }{ ENGLISH() }{ 'unquoted_name' };
  $href->{ 'Title' } = substr $href->{ 'Title' }, 0, 80;
  $href->{ 'Title' } = $dbh->quote( $href->{ 'Title' } );
  $href->{ 'Title' } =~ s/^'//;
  $href->{ 'Title' } =~ s/'$//;
  push @{ $synonyms{ $href->{ 'Doc_ID' } } }, $href->{ 'Title' };
}

for my $id (keys %alltitles) {
  my $alienkey = $id;
  my $category = $alltitles{ $id }{ 'category' };
  my $english  = (exists $alltitles{$id}{ ENGLISH() }{'file'}) ? $alltitles{$id}{ ENGLISH() }{'file'} : '';
  my $spanish  = (exists $alltitles{$id}{ SPANISH() }{'file'}) ? $alltitles{$id}{ SPANISH() }{'file'} : '';
  for my $title ($alltitles{$id}{'title'}, @{ $synonyms{ $alienkey } }) {
    print $out <<"    EOSQL";
    INSERT into dis (type,title,english,portuguese,russian,spanish,vietnamese,chgdate,chgusr,vendor,status,alienkey,usg,site)
    VALUES ('$category', '$title','$english','','','$spanish','','$timestamp','1','J','A','$alienkey','',0)
    GO
    EOSQL
    $COUNT++;
  }
}
print $out <<"EOSQL";
IF (EXISTS (SELECT vendor FROM dci_version WHERE vendor='J'))
  UPDATE dci_version SET date_created='$curdate', version = '$version', date_loaded = current_timestamp
    WHERE vendor='J'
ELSE
  INSERT into dci_version (vendor, date_created, version)
  VALUES ('J', '$curdate', '$version')
GO
EOSQL
$COUNT++;
close $out;

print STDERR $COUNT-4 . " instruction records exported\n";

open my $ini, '>', 'exitwriter_ps.ini' or die "Cannot open INI file: $!";
print $ini "title=ExitWriter (PostScript)\n";
print $ini "keyword=GO\n";
print $ini "file=exitwriter_ps.sql\n";
print $ini "dir=J\n";
print $ini "record_count=$COUNT\n";
close $ini;
print "\n\n";

print map { "$_\n"; } sort keys %missing_files;
