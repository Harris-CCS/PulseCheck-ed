use strict;
use warnings;
use DBI;
use Data::Dumper;

use constant  MEDICATION_TYPE   =>  'P';
use constant  INSTRUCTION_TYPE  =>  'I';

use constant  ENGLISH           =>  1;
use constant  SPANISH           =>  2;

my $version = shift;
unless ($version) {
  print "Version is required\n";
  exit;
}

my $dbh  = DBI->connect( 'dbi:ODBC:exitwriter' ) or die DBI::errstr;
my $sql = 'select FileName, Doc_ID, Document_Name, Language_ID, CategoryID
           from DocumentTranslations
           where Language_ID in (1, 2)';
my $sth = $dbh->prepare( $sql );
$sth->execute;
my %alltitles;
open my $toobig, '>', 'toobig.txt' or die "Cannot open toobig.txt: $!";
open my $debug,  '>', 'debug.txt'  or die "Cannot open debug.txt: $!";
while (my $href = $sth->fetchrow_hashref) {
  $href->{'type'}          = $href->{'CategoryID'} == 3 ? MEDICATION_TYPE : INSTRUCTION_TYPE;
  $href->{'unquoted_name'} = $href->{'Document_Name'};
  $href->{'Document_Name'} = $dbh->quote( $href->{'Document_Name'} );
  $href->{'Document_Name'} =~ s/^'//;
  $href->{'Document_Name'} =~ s/'$//;
  $href->{'FileName'}      =~ s/rtf$/txt/i;
  if (length $href->{ 'Document_Name' } > 80) {
    print $toobig "Title: $href->{'Document_Name'}\n";
    next;
  }
  if (exists $alltitles{ int $href->{'Doc_ID'} }{ $href->{'Language_ID'} }) {
    print STDERR "--ERROR: Doc ID mismatch - Doc ID: $href->{'Doc_ID'}, Lang ID: $href->{'Language_ID'}\n";
  }
  else {
    $alltitles{ int $href->{'Doc_ID'} }{ $href->{'Language_ID'} } = $href;
  }
}
$sth->finish;
print $debug Dumper( \%alltitles );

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
close $toobig;
print $debug Dumper( \%synonyms );

my ($min, $hr, $day, $mth, $yr) = (localtime)[1 .. 5];
my $curdate = sprintf '%4d%02d%02d%02d%02d', $yr + 1900, $mth + 1, $day, $hr, $min;

open my $out, '>', 'exitwriter.sql';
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
DELETE from DIS where vendor = 'I'
GO
EOSQL

# Keep track of the number of SQL instructions (i.e., GO count)
my $COUNT = 3;

open my $missing, '>', 'missing_files.txt' or die "Cannot open missing_files.txt: $!";
ID:
for my $id (keys %alltitles) {
  my %dci_content;
  my ($type, $docname);
  for my $lang ( ENGLISH, SPANISH ) {
    unless (exists $alltitles{$id}{$lang}) {    # Some titles only have one language
      $dci_content{$lang} = '';
      next;
    }
    if ($type and $type ne $alltitles{$id}{$lang}{'type'}) {
      print STDERR "--ERROR: Type mismatch - Doc ID: $id, Lang ID: $lang\n";
      next ID;
    }
    $type = $alltitles{$id}{$lang}{'type'};
    if ($docname and $docname ne $alltitles{$id}{$lang}{'Document_Name'}) {
      print STDERR "--ERROR: Doc name mismatch - Doc ID: $id, Lang ID: $lang\n";
      next ID;
    }
    $docname = $alltitles{$id}{$lang}{'Document_Name'};
    #my $datafile = "TXT/$alltitles{$title}{$lang}{'file'}";
    my $datafile = "TXT/$alltitles{$id}{$lang}{'FileName'}";
    unless (open FILEN, $datafile) {
      print STDERR "--ERROR: failed opening $datafile: $!\n";
      print $missing "$datafile\n";
      next ID;
    }
    else {
      my $alldata;
      <FILEN>;  # Skip the first line - it is header info
      {
        local $/;
        $alldata = <FILEN>;
      }
      close FILEN;

      $alldata =~ s/\031 /'/g;                         # Change CTRL-Y space to single quote
      $alldata =~ tr/\000-\011\013-\014\017-\037//d;   # Strip control chars except carriage return
      $alldata =~ s/\(f:[^)]+\)/_____/g;

      $alldata = $dbh->quote( $alldata );
      $alldata =~ s/^'//;
      $alldata =~ s/'$//;
      $dci_content{$lang} = $alldata;
    }
  }
  my $title;
  local $SIG{__WARN__} = sub { print "id = |$id|\ntype = |$type|\ntitle = |$title|\n"; };
  for $title ($docname, @{ $synonyms{ $id } }) {
    print $out <<"    EOSQL";
  INSERT into dis (type,title,english,portuguese,russian,spanish,vietnamese,chgdate,chgusr,vendor,status,alienkey,usg,site)
  VALUES ('$type', '$title','$dci_content{1}','','','$dci_content{2}','','$curdate','1','I','A','$id','',0)
GO
    EOSQL
    $COUNT++;
  }
}

print $out <<"EOSQL";
IF (EXISTS (SELECT vendor FROM dci_version WHERE vendor='I'))
  UPDATE dci_version SET date_created='$curdate', version = '$version', date_loaded = current_timestamp
    WHERE vendor='I'
ELSE
  INSERT into dci_version (vendor, date_created, version)
  VALUES ('I', '$curdate', '$version')
GO
EOSQL
$COUNT++;

print STDERR $COUNT-4 . " instruction records exported\n";
close $out;

open my $ini, '>', 'exitwriter.ini' or die "Cannot open INI file: $!";
print $ini "title=ExitWriter (Text)\n";
print $ini "keyword=GO\n";
print $ini "file=exitwriter.sql\n";
print $ini "record_count=$COUNT\n";
close $ini;
