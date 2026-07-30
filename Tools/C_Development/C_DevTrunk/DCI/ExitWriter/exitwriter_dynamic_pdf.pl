#!/usr/bin/perl
# Generate SQL Insert Statements for updating the DIS, DIS_LANGUAGES, AND DCI_VERSION tables
#   Import Discharge Instructions in * languages available into EDPulseCheck
#   This script imports from the ExitWriter Vendor [Krames]
#   --- PDF VERSION ---
use strict;
use warnings;
use DBI;
use Data::Dumper;
use File::Copy;

use constant  VENDOR              => 'J'; # Exitwriter Vendor Letter for PDF files
use constant  TO_DIR              => VENDOR . '/';
use constant  DIAGNOSIS_CATEGORY  => 1; # DCI instructions
use constant  INSTRUCTION_TYPE    => 'I';
use constant  MEDICATION_TYPE     => 'P';

# Instead of using COLUMN_LABEL_MAPPING use dynamic values from the VENDOR database
#  Pull languages and id's into hash
my %LANGUAGE_COLUMN_MAPPING = ();

my $version = shift;
unless ($version) {
  print "Version is required\n";
  exit;
}

my $dbh  = DBI->connect( 'DBI:ODBC:exitwriter' ) or die $DBI::errstr;  # Exitwriter vendor data
my $idbh = DBI->connect( 'DBI:ODBC:ibex' )       or die $DBI::errstr;  # Needed quote method only

 $dbh->{ 'ChopBlanks' } = 1;
$idbh->{ 'ChopBlanks' } = 1;


# Hold Document Data
my %documents;


# Open a debug file
open my $debug, '>:utf8', 'exitwriter.debug' or die "Cannot open debug file: $!";
print $debug "version = |$version|\n";


# Create the root directory if they do not exist already
mkdir TO_DIR, 0777 unless -e TO_DIR and -d TO_DIR;


# Set up the LANGUAGE_COLUMN_MAPPING
generate_language_mapping();


# Create a subdirectory for each language [if it does not exist]
for my $subdir (values %LANGUAGE_COLUMN_MAPPING) {
 mkdir TO_DIR . $subdir, 0777   unless -e TO_DIR . $subdir and -d TO_DIR . $subdir;
}

my ($min, $hr, $day, $mth, $yr) = (localtime)[1 .. 5];
my $curdate = sprintf '%4d%02d%02d%02d%02d', $yr + 1900, $mth + 1, $day, $hr, $min;

# Usable for interpolation without escaping the constant
my $vendor = VENDOR;

# Create the SQL file for this vendor
my $sqlfile = 'exitwriter_pdf.sql';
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
  my $lang_clean = clean_language_column($lang);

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
  next if !defined $language;
  my $lang_column   = clean_language_column($language);
  my $filename_pdf  = replace_file_extension( $row->{'FileName'} );
  my $original_path = 'PDF/'  . $filename_pdf;
  my $title         = clean_title( $row->{'Document_Name'} );
  my $type          = $row->{'CategoryID'} == DIAGNOSIS_CATEGORY ? INSTRUCTION_TYPE : MEDICATION_TYPE;
  if ($type eq INSTRUCTION_TYPE) {
    $inst_ct++;
  } else {
    $med_ct++;
  }
  my $doc_id        = int $row->{'Doc_ID'};
  
  # Check to make sure the *.pdf file does exist in the original converted PDF directory
  unless (-e $original_path) {
    warn "'$filename_pdf' does not exist at path '$original_path': $!";
    next;
  }
  
  # The file exists so copy it to the VENDOR/{LANGUAGE}/ directory
  unless( copy( $original_path, TO_DIR . $language . '/' . $filename_pdf ) ){
    warn "Could not copy $original_path to " . TO_DIR . $language . '/' . $filename_pdf . " $! --- $^E";
    next;
  }
  
  $COUNT++;
  
  # Row already exists, add the new language
  if (exists $documents{$doc_id}) {
    $documents{$doc_id}->{$lang_column} = $filename_pdf;
  } else {
    $documents{$doc_id} = {
      'type'       => $type,
      'title'      => $title,
      'alienkey'   => $doc_id,
      $lang_column => $filename_pdf,
    };
  }
}
# Close/Release the document_rows
$doc_rows->finish();

print $debug Dumper(%documents);

print $debug $COUNT;

# Generate a list of language columns for use in SQL statements
my $lang_cols; 
for my $lang (values %LANGUAGE_COLUMN_MAPPING) {
  $lang_cols .= clean_language_column($lang) . ', ';
}
# strip off the last ,space from lang_cols
$lang_cols =~ s/, $//;


# Output the SQL

for my $document_id (keys %documents) {
  # Initialize variables
  my $type      = $documents{$document_id}->{'type'};
  my $title     = $documents{$document_id}->{'title'};
  $title        = $idbh->quote($title);
  my @languages = get_languages_for_document($document_id); # cleaned version
  
  # Get the langauges columns and values to match in order and will be appended to query
  my $langs_str = '';
  my $files_str = '';
  for my $lang (@languages){
    $langs_str .= $lang . ',';
    $files_str .= "\'$documents{$document_id}->{$lang}\',";
  }
  $langs_str =~ s/,$//;
  $files_str =~ s/,$//;
  
  # Output main row
  print $out <<"  EOSQL";
  INSERT INTO dis (type, title, chgdate, chgusr, vendor, status, alienkey, site, $langs_str)
  VALUES ('$type', $title, '$curdate', 1, '$vendor', 'A', '$document_id', '0', $files_str)
GO
  EOSQL
  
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

print STDERR $COUNT . " instruction records exported ($med_ct meds, $inst_ct instructions).\n";

open my $ini, '>', 'exitwriter_pdf.ini' or die "Cannot open INI file: $!";
print $ini "title=ExitWriter (PDF)\n";
print $ini "keyword=GO\n";
print $ini "file=exitwriter_pdf.sql\n";
print $ini "dir=".VENDOR , "\n";
print $ini "instruction_record_count=$COUNT\n";
close $ini;



# Functions ----------------------------------------------------------------------


# Make sure language column conforms to valid SQL
#   Some input languages contain spaces and parens, remove them
sub clean_language_column {
  my $lang = shift;
  $lang =~ s/[\s()]//g;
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


#Language_Name	Language_ID
#English	1
#Spanish	2
#Vietnamese	3
#Chinese	4
#Russian	5
#Armenian	6
#Farsi (Persian)	7
#Hmong	8
#Korean	9
#Tagalog	10
#Arabic	11
#Portuguese	12
#French	13
#Polish	14
#Khmer	15
#Urdu	16
# Generate the language mapping between Language_ID and Language_Name
sub generate_language_mapping {
  my $sql = "SELECT Language_Name as name, Language_ID as id FROM Languages";
  my $result_set_ref = db_command($sql, $dbh);
  #my @langs = qw/ English Spanish /;
  my @langs = qw/ English Spanish French Chinese Russian Tagalog Polish /;
  while (my $row = $result_set_ref->fetchrow_hashref()) {
    next if !($row->{'name'} ~~ @langs);
    $LANGUAGE_COLUMN_MAPPING{ $row->{ 'id' } } = $row->{'name'};
  }
}



# Return an array of languages for the document_id
#   The languages are the CLEANED versions
sub get_languages_for_document {
  my $doc_id = shift;
  my @langs;
  
  while (my ($id, $language) = each %LANGUAGE_COLUMN_MAPPING) {
    my $lang_col = clean_language_column($language);
    if (exists $documents{$doc_id}->{$lang_col}) {
      #print "$language   => $documents{$document_id}->{$lang_col}\n";
      push @langs, $lang_col;
    }
  }
  return @langs;
}


# Replace txt or rtf extension to .pdf
sub replace_file_extension {
  my $filename = shift;
  $filename  =~  s/\.(txt|rtf)$/.pdf/i;
  return $filename;
}
