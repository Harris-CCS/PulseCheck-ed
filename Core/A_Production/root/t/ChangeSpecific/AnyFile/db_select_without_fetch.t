#################################################################
#                                                               #
#                db_select_without_fetch.t                      #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core .mpex, .ibx, or .pm scripts contain         #
#   SQL select statements that do not have an associated fetch  #
#   called before attempted to pull data from the database.     #
#																																#
#   Note that any file names that start with "site" are skipped.#
#                                                               #
#   There are certain files that are no longer part of          #
#   Pulsecheck, but are still stored in the $ROOT\root folder.  #
#   These files do not need to be checked, and are stored in    #
#   the @ignore_files list.                                     #
#                                                               #
#   Program Flow:                                               #
#      Open database                                            #
#      Retrieve root dir from org table                         #
#      Retrieve all *.pm, *.mpex, and *.ibx files in $ROOT\root #
#      Start looping through list of files                      #
#         If filename does not start with "site" and is not in  #
#            the list of file names to ignore...                #
#            1. Retrieve all lines in the file                  #
#            2. Split the lines apart and remove escaped        #
#               characters                                      #
#            3. Examine SQL statements for selects, and mark    #
#               them as bad if if a data pull is encountered    #
#               after a select and before a fetch               #
#      When the loop is finished, check to ensure that the list #
#         of fetchless selects does not contain any entries. If #
#         it does, print out dialogs that show the filename and #
#         its offending SQL statements.                         #
#                                                               #
#   R. Rarey  10/25/2007                                        #
#                                                               #
#################################################################

use Test::More tests => 6;
use lib '..';
use strict;

my $ignore_files = join('|', qw(apache_deny_attack site));

#################################################################
# Test code starts below.  Nothing else needs to be changed.    #
#################################################################

# Get the 'ROOT' information from the database
use_ok('Win32::ODBC');
use_ok('TestMethods');
my $DB = new Win32::ODBC('ibex');
ok($DB,"got database");
$DB->Sql("SELECT root from org WHERE site=1");
$DB->FetchRow();
our $ROOT = $DB->Data('root');
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my $ignore_files_regex = qr/(?:$ignore_files)/;
my (@list, @files);

if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list($ROOT);
}
@files = grep { /\.(?:ibx|pm|mpex)$/ } @files;

# Examine each file in the directory
my @bad_sql;
foreach my $file (@files) {

  # Ignore files that start with "site" or are in the ignore list
  if ($file !~ $ignore_files_regex) {
    chomp($file);

    open(F, $file);
    my @lines = <F>;
    close(F);
    my @newlines;
    foreach (@lines) {
      next if (/^\s*#/);
    	my @sublines = split(/;/, $_);
    	foreach my $s (@sublines) {
      	next if ($s =~ /^\s*#/);
      	push(@newlines, $s);
    	}
    }
    @lines = @newlines;

		my ($ran_select, $SQL);
    foreach my $line (@lines) {
    	if ($line =~ /\$SQL\s*=\s*['"]/i || $line =~ /\->Sql\s*\(['"]?SELECT/i) {
    		$SQL = $line;
	    	$SQL =~ s/^\s+//;
	    	$SQL =~ s/\s+$//;
	    	$SQL =~ s/^[^"]+//;
	    	$SQL =~ s/"//g;
	    	$SQL =~ s/\)$//;
    	} elsif ($line =~ /FetchRow/) {
    		$SQL = "";
    	}

    	if ($line =~ /\->Data\(/ && ($SQL =~ /SELECT/i)) {
    		push(@bad_sql, {'file' => $file, 'line' => $SQL});
    	}
    }
  }
}

# If there are fetchless selects found
if (!(ok((@bad_sql==0),"No DB selects without fetches"))) {
  diag("  Select statements missing fetches:");

my %seen;
foreach my $entry (@bad_sql) {
		unless($seen{$entry->{'file'} . ":" . $entry->{'line'}} =~ /\S/) {
    	diag("    File: $entry->{'file'}" .  vss_last_modified($entry->{'file'}, 1));
    	diag("    \tStatement: $entry->{'line'}");
    	$seen{$entry->{'file'} . ":" . $entry->{'line'}}++;
    }
  }
}