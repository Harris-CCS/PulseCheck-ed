#!/usr/bin/perl
# Generate SQL Insert Statements for updating the DIS, DIS_LANGUAGES, AND DCI_VERSION tables
#   Import Discharge Instructions in * languages available into EDPulseCheck
#   This script imports from the ExitWriter Vendor [Krames]
#
#   2017/04/19 [jrudolph] - Updated to handle Unicode (UTF-8) properly
#
#   --- TXT VERSION ---
use strict;
use warnings;
use DBI;
use Data::Dumper;
use File::Copy;

use constant  VENDOR              => 'I'; # Exitwriter Vendor Letter for TXT files
use constant  TO_DIR              => VENDOR . '/';
use constant  MEDICATION_TYPE     => 'P';
use constant  MEDICATION_CATEGORY => 3;
use constant  INSTRUCTION_TYPE    => 'I';

# Instead of using COLUMN_LABEL_MAPPING use dynamic values from the VENDOR database
#  Pull languages and id's into hash
my %LANGUAGE_COLUMN_MAPPING = ();

my $version = shift;
unless ($version) {
  print "Version is required\n";
  exit;
}

my $dbh   = DBI->connect( 'DBI:ODBC:exitwriter' ) or die $DBI::errstr;  # Exitwriter vendor data
my $idbh  = DBI->connect( 'DBI:ODBC:ibex' )       or die $DBI::errstr;  # Needed quote method only

 $dbh->{ 'ChopBlanks' } = 1;
$idbh->{ 'ChopBlanks' } = 1;

# Hold Document Data
my %documents;

# Open a debug file
open my $debug, '>:utf8', 'exitwriter.debug' or die "Cannot open debug file: $!";
print $debug "version = |$version|\n";

# Set up the LANGUAGE_COLUMN_MAPPING
generate_language_mapping();

my ($min, $hr, $day, $mth, $yr) = (localtime)[1 .. 5];
my $curdate = sprintf '%4d%02d%02d%02d%02d', $yr + 1900, $mth + 1, $day, $hr, $min;

# Usable for interpolation without escaping the constant
my $vendor = VENDOR;

# Create the SQL file for this vendor
my $sqlfile = 'exitwriter_txt.sql';
open my $out, '>:utf8', $sqlfile;

# Create SQL for dis, dis_languages, and dci_version tables
print $out <<"EOSQL";
  IF (NOT EXISTS (SELECT * FROM syscolumns WHERE id=object_id('dis') AND name='site' ))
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
  DELETE FROM dis_languages WHERE vendor = '$vendor'
GO
  DELETE FROM dis WHERE vendor = '$vendor'
GO
EOSQL

# id and lang are Language_ID and Language_Name
# lang represents column name
while (my ($id, $lang) = each %LANGUAGE_COLUMN_MAPPING) {
  my $lang_clean  = clean_language_column($lang);
  # Create a column in dis for each language [if it does not exist]
  print $out <<"  EOSQL";
  IF (NOT EXISTS (SELECT * FROM syscolumns WHERE id=object_id('dis') AND name='$lang_clean' ))
    BEGIN
      ALTER TABLE dis ADD $lang_clean TEXT
    END
GO
  EOSQL

  # Insert each language into the dis_languages table for this vendor
  print $out <<"  EOSQL";
  INSERT INTO dis_languages (vendor, type, description)
  VALUES ('$vendor', '$lang_clean', '$lang')
GO
  EOSQL

}

# Read from the DocumentTranslations Table to process each file
my $sql = "SELECT FileName, Doc_ID, Doc_Lang_Id, Document_Name, Language_ID, CategoryID
           FROM DocumentTranslations";
my $doc_rows = db_command($sql, $dbh);

# Determine the number of rows that are going to be exported to db
my $COUNT = 0;

while (my $row = $doc_rows->fetchrow_hashref()) {
  # Set up some preliminary variables
  my $language      = $LANGUAGE_COLUMN_MAPPING{ $row->{'Language_ID'} };
  my $lang_column   = clean_language_column($language);
  my $filename      = replace_file_extension( $row->{'FileName'} );
  my $original_path = 'TXT/'  . $filename;
  my $title         = clean_title($row->{'Document_Name'});
  my $type          = $row->{'CategoryID'} == MEDICATION_CATEGORY ? MEDICATION_TYPE : INSTRUCTION_TYPE;
  my $doc_id        = int $row->{'Doc_ID'};
  
  # Check to make sure the *.txt file does exist in the original converted TXT directory
  unless (-e $original_path) {
    warn "$filename does not exist: $!";
    next;
  }
  
  my $file_content = get_file_contents($original_path, $lang_column);
  
  if (!defined $file_content) {
    print $debug "Could not open $original_path\n";
    print STDERR "Could not open $original_path\n";
    next;
  }
  
  # Next line deprecated due to proper utf8 handling
  #$file_content =~ s/\031 /\'/g;                      # Change CTRL-Y space to single quote
  $file_content =~ tr/\000-\011\013-\014\017-\037//d; # Strip control chars except LFCR (linefeed and carriage return)
  $file_content =~ s/\(f:[^)]+\)/_____/g;
  $file_content =  $idbh->quote( $file_content );
  
  $COUNT++;
  
  if (!exists $documents{ $doc_id }) {
    $documents{$doc_id} = {
      'type'       => $type,
      'title'      => [$title],
      'alienkey'   => $doc_id,
      $lang_column => $file_content,
    };
  } else {
    # Row already exists, add the new language
    $documents{$doc_id}->{$lang_column} = $file_content;
  }
}
# Close/Release the document_rows
$doc_rows->finish();

## Lookup medication keywords, and duplicate documents with the keywords as titles, for searching.
##  Yeah, this created duplicate entries in the db, but it's the easiest way to do this without
##  making changes to core code.
$sql = "SELECT DISTINCT Keywords.Title, DocumentTranslations.Doc_ID
        FROM   Keywords INNER JOIN DocumentTranslations
          ON   Keywords.DOC_ID = DocumentTranslations.Doc_ID
        WHERE  DocumentTranslations.CategoryID = 3";
$doc_rows = db_command($sql, $dbh);
while (my $row = $doc_rows->fetchrow_hashref()) {
  my $title = $row->{'Title'};
  next if $title =~ /\s/; # we only want single word keywords, not stuff with spaces
  my $doc_id = $row->{'Doc_ID'};
  $doc_id =~ s/.0$//; # MS Access returns them like '139193.0' due to being a 'number' field
  print $debug "KEYWORD ROW: id($doc_id) title($title)\n";
  if (exists $documents{ $doc_id }) {
    push $documents{ $doc_id }{'title'}, $title;
  }
}
$doc_rows->finish();

print $debug "$COUNT\n";

# Output the SQL

for my $document_id (keys %documents) {
  # Initialize variables
  my $type      = $documents{$document_id}->{'type'};
  my @languages = get_languages_for_document($document_id); # cleaned version
  
  # Get the languages columns and values to match in order and will be appended to query
  my $langs_str = join(', ', @languages);
  my $content_str = '';
  for my $lang (@languages) {
    $content_str .= $documents{$document_id}->{$lang} . ', ';
  }
  $content_str =~ s/, $//;
  
  # Output main row for each title
  my @titles = @{ $documents{$document_id}->{'title'} };
  if ($#titles > 1) {
    print $debug "DOCID $document_id has $#titles titles: '" . join("', '", @titles) . "'\n";
  }
  foreach my $raw_title (@titles) {
    my $title = $idbh->quote($raw_title);
    #print STDERR "DOCID $document_id title: $title\n";
    print $out "  INSERT INTO dis (type, title, chgdate, chgusr, vendor, status, alienkey, site, $langs_str)
  VALUES ('$type', $title, '$curdate', 1, '$vendor', 'A', '$document_id', '0', $content_str)
GO\n";
  }
  
}

# Update the dci_version table for this vendor
print $out <<EOSQL;
  IF (EXISTS (SELECT vendor FROM dci_version WHERE vendor='$vendor'))
    BEGIN
      UPDATE dci_version SET date_created='$curdate', version = '$version', date_loaded = current_timestamp
      WHERE vendor='$vendor'
    END
  ELSE
    BEGIN
      INSERT into dci_version (vendor, date_created, version)
      VALUES ('$vendor', '$curdate', '$version')
    END
GO
EOSQL

# Output INI information

print STDERR $COUNT . " instruction records exported\n";

open my $ini, '>', 'exitwriter_txt.ini' or die "Cannot open INI file: $!";
print $ini "title=ExitWriter (TXT)\n";
print $ini "keyword=GO\n";
print $ini "file=exitwriter_txt.sql\n";
print $ini "instruction_record_count=$COUNT\n";
close $ini;


# Functions ----------------------------------------------------------------------

# Make sure language column conforms to valid SQL
#   Some input languages contain spaces and parens, remove them
sub clean_language_column {
  my $lang = shift;
  $lang =~ s/[\s()]//g; # change "Farsi (Persian)" to "Farsi"
  $lang =~ tr/[A-Z]/[a-z]/; # Lowercase column name
  return $lang;
}

# Make sure titles don't start or end with whitespace and single quotes
sub clean_title {
  my $title = shift;
  while ($title =~ /^\s/ or $title =~ /^\'/) {
    $title =~ s/^\s+//;
    $title =~ s/^\'+//;
  }
  while ($title =~ /\s$/ or $title =~ /\'$/) {
    $title =~ s/\s+$//;
    $title =~ s/\'+$//;
  }
  return $title;
}

# Process a SQL command and return the result set
sub db_command {
  my ($sql, $db_handle) = @_;
  my $statement = $db_handle->prepare( $sql ) or die "Could not prepare SQL - $sql\n\t$db_handle->errstr";
  $statement->execute() or die "Could not execute: $statement->errstr";
  return $statement;
}

# Generate the language mapping between Language_ID and Language_Name
sub generate_language_mapping {
  my $sql = "SELECT Language_Name, Language_ID FROM Languages";
  my $result_set_ref = db_command($sql, $dbh);
  while (my $row = $result_set_ref->fetchrow_hashref()) {
    $LANGUAGE_COLUMN_MAPPING{ $row->{'Language_ID'} } = $row->{'Language_Name'};
  }
}

# Open the file and read its contents
sub get_file_contents {
  my $filename = shift;
  my $fh;
  unless (open $fh, "<:utf8", $filename) {
    print $debug "Could not open $filename: $!";
    return;
  }
  # Skip the first line, it has header information
  <$fh>;
  my $contents = '';
  while (<$fh>) {
    $contents .= $_;
  }
  close $fh;
  return $contents;
}

# Return an array of languages for the document_id
#   The languages are the CLEANED versions
#   Only return English and Spanish
sub get_languages_for_document {
  my $doc_id = shift;
  my @langs;
  while (my ($id, $language) = each %LANGUAGE_COLUMN_MAPPING) {
    my $lang_col = clean_language_column($language);
    if (exists $documents{$doc_id}->{$lang_col}) {
      # Support English, Spanish, Polish, Tagalog, French
      #my @supported = qw/ english spanish polish tagalog french /;
      my @supported = qw/ english spanish /;
      if ($lang_col ~~ @supported) {
        push @langs, $lang_col;
      }
    }
  }
  return @langs;
}

# Replace rtf extension with .txt
sub replace_file_extension {
  my $filename = shift;
  $filename  =~  s/\.(rtf)$/.txt/i;
  return $filename;
}
