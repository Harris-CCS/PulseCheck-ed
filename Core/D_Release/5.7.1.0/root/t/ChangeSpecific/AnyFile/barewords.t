####################################################################
#                                                                  #
#                           barewords.t                            #
#                                                                  #
#   This program uses the Test::More module to determine if        #
#   any of the core .mpex, .ibx or .pm scripts contain barewords.  #
#   If any of these scripts contain barewords, the test will fail. #
#   Note that any file names that start with "site" are skipped.   #
#                                                                  #
#   There are certain files that are no longer part of             #
#   Pulsecheck, but are still stored in the $ROOT\root folder.     #
#   These files do not need to be checked, and are stored in       #
#   the @ignore_files list.                                        #
#                                                                  #
#   There are also certain strings that Perl will report as        #
#   barewords, but are not actually barewords.  These strings      #
#   are stored in the @ignore_words list.                          #
#                                                                  #
#   Program Flow:                                                  #
#      Open database                                               #
#      Retrieve root dir from org table                            #
#      Retrieve all *.pm, *.mpex, and *.ibx files in $ROOT\root    #
#      Start looping through list of files                         #
#         If filename does not start with "site" and is not in     #
#            the list of file names to ignore...                   #
#            1. Run perl on it with strict 'subs' turned on,       #
#               and compile, taint, and warning checks turned      #
#               on, and capture the output.                        #
#            2. Parse bareword warnings out of the output,         #
#               skipping any words that are known to be            #
#               recognized by Perl as barewords, but are not       #
#               actually barewords.                                #
#            3. Parse the line number and bareword reported out    #
#               of the output, and store them in a hash that is    #
#               appended to the list of barewords found.           #
#      When the loop is finished, check to ensure that the list    #
#         of barewords does not contain any entries.  If it        #
#         does, print out dialogs that show the filename,          #
#         line number, and bareword found for each entry in        #
#         the list.                                                #
#                                                                  #
#   R. Rarey  08/17/2006                                           #
#                                                                  #
####################################################################

use Test::More tests => 6;
use lib '..';
use strict;

my $ignore_words = join('|',qw(PF_INET SOCK_STREAM INADDR_ANY));
my $ignore_files = join('|',qw(ctr01 ctr02 apache site));

####################################################################
# Test code starts below.  Nothing else needs to be changed.       #
####################################################################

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

my $ignore_regex = qr/(?:$ignore_words)/;
my $ignore_files_regex = qr/(?:$ignore_files)/;
my (@list, @files);

if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list($ROOT);
}
@files =  grep { /\.(ibx|pm|mpex)$/ } @files;

# Examine each file in the directory
foreach (@files) {

   # Ignore files that start with "site" or are in the ignore list
   if ($_ !~ $ignore_files_regex) {
      chomp;

      # Run Perl on the file, and capture the output
      my $command = "perl -I.. -cWTM\"strict 'subs'\" $_ 2>&1";
      chomp(my $output = `$command`);

      # Retrieve just the barewords output messages
      my @olines = grep(/^Unquoted|Bareword/,split(/\n/,$output));

      # Get rid of any barewords output messages that contain strings
      # that are known to be incorrectly reported as barewords
      @olines = grep($_ !~ $ignore_regex,@olines);

      # Parse the line numbers and barewords ouf of the messages
      foreach my $vline (@olines) {
         $vline =~ /\"([^\"]*)\".*line ([\d]+)\./;
         if ($1 && $2) {

            # Store the file, line number, and bareword for each message
            my %hash = ('file'=>$_,'line'=>$2,'bareword'=>$1);
            push(@list,\%hash);
         }
      }
   }
}

# If there are barewords found
if (!(ok((@list==0),"No barewords found"))) {
  diag("  Barewords listing:");

  # Print them all out
  foreach(@list) {
    my %hash = %{$_};
    diag("    File: $hash{'file'}" . vss_last_modified($hash{'file'}, 1));
    diag("    \tLine: $hash{'line'}\tBareword: $hash{'bareword'}");
  }
}