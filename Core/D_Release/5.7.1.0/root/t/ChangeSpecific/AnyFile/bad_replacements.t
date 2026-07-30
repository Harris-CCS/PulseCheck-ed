#################################################################
#                                                               #
#                    bad_replacements.t                         #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core .mpex, .ibx, or .pm scripts contain         #
#   bad replacement regular expressions.  We have previously    #
#   encountered multiple situations where a programmer did      #
#   something like $line =~ s/<LF>/\s/g;, which does not do     #
#   what the programmer intended.  This program extends from    #
#   the most common problem case to include any replacements    #
#   that attempt to replace characters with \d, \D, \S, \w, \W, #
#   and custom character classes ([A-Z], [ABC], etc.)           #
#                                                               #
#   This test also finds inefficient uses of the substitution   #
#   operator that can be replaced with uses of the              #
#   transliteration operator.  (s/[A-Z]//g -> tr/A-Z//d,        #
#   s/0+/0/g -> tr/0/0/s, s/\D//g -> s/0-9//dc, etc.)           #
#                                                               #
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
#            1. Retrieve all lines that have bad replacements   #
#               in them.                                        #
#            2. Split the lines apart and remove escaped        #
#               characters                                      #
#            3. Find the portion of the line that has the bad   #
#               replacement, and store the file name and        #
#               replacement                                     #
#      When the loop is finished, check to ensure that the list #
#         of bad replacements does not contain any entries.  If #
#         it does, print out dialogs that show the filename and #
#         its bad replacements.                                 #
#                                                               #
#   R. Rarey  07/18/2007                                        #
#                                                               #
#################################################################

use strict;
use Test::More tests => 6;
use_ok('TestMethods');
unless(use_ok('PPI')) {
  diag("PPI is not installed. Cannot test.");
  exit;
}

my $ignore_files = join('|', qw(apache_deny_attack site hand));

# Get the 'ROOT' information from the database
my $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my $ignore_files_regex = qr/(?:$ignore_files)/;
my @files;

unless (@ARGV) {
	@files = get_file_list($ROOT);
} else {
  @files = @ARGV;
}
@files = grep { /\.(?:ibx|pm|mpex)$/ && $_ !~ $ignore_files_regex } @files;

# Examine each file in list
my (%bad_replacements, %should_be_tr);
foreach my $file (@files) {
	next if ($file =~ /_/);  
  
  my $Document;
  eval {
  	$Document = PPI::Document->new($file);
  };
  next if ($@ || !$Document);
    
  my $sub_nodes = $Document->find(
    sub {
      $_[1]->isa('PPI::Token::Regexp');
    }
  );

  next unless (ref($sub_nodes) eq ref []);

  foreach my $expr (@{$sub_nodes}) {
    my $e = $expr;
    $e =~ s/\\\///g;
    
    # Escape sequences/character classes can be used on the replacement
    # side of s///, but it may not do what the programmer intends.
    if ($e =~ /s\/[^\/]*\/[^\/]*(\\[sSwWdD]|\[.+\-.+\])[^\/]*\//) {
      push(@{$bad_replacements{$file}}, "$expr");
      
    # Only certain escape sequences work in tr///. Report the ones that
    # do not work, like \s.
    } elsif ($e =~ /tr\/\\[^+?tnrfbae0xc][^\/]*\/.+\//) {
      push(@{$bad_replacements{$file}}, "$expr");
      
    # People like to use [a-z], [0-9], etc., in tr///. This is technically
    # incorrect, but it works as long as both sides match up. Report tr///
    # instances that are doing this but do not have the same match and
    # replace values
    } elsif ($e =~ /tr\/\[.\-.\]\//) {
      $e =~ s/tr\///;
      my @parts = split(/\//, $e);
      if (lc $parts[0] ne lc $parts[1]) {
        push(@{$bad_replacements{$file}}, "$expr");      
      }
      
    # Substitutions like these can be turned into transliterations.
    } elsif ($e =~ /s\/(?:.|\[[^\\]+\]|\\[^nrt])\/.?\/g/) {
      push(@{$should_be_tr{$file}}, "$expr");
    } elsif ($e =~ /s\/[^\\]\+\/.?\/g/) {
      push(@{$should_be_tr{$file}}, "$expr");
    }
  }
}

# If there are bad replacements found
unless(ok(!%bad_replacements, "No bad replacements found")) {
  diag("  Bad replacements:");
  foreach my $file (sort {$a cmp $b} keys (%bad_replacements)) {
    diag("      File: $file" . vss_last_modified($file, 1));
    foreach my $expr (@{$bad_replacements{$file}}) {
      diag("        Expression: $expr");
    }
  }
}

unless(ok(!%should_be_tr, "No substitution inefficiencies found")) {
  diag("  These should be changed to transliterations:");
  foreach my $file (sort {$a cmp $b} keys (%should_be_tr)) {
    diag("      File: $file" . vss_last_modified($file, 1));
    foreach my $expr (@{$should_be_tr{$file}}) {
      diag("        Expression: $expr");
    }
  }
}