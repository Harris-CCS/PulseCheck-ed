## Author: Matt Moore
##
## Purpose:
## This script will export files that have changed for a service pack branch.

use strict;
use warnings;
use Archive::Extract;
use File::Copy;
use File::Basename;

use constant {
'EXPORT_PATH' => 'c:/Patches/dev'
};

use constant CV_MAP => {
'copper' => '1735',
'edelweiss' => '1830',
}; 

my @opts = @ARGV;
my $REPO_PATH = shift @opts;
my $MAIN_BRANCH = shift @opts; # main branch that does not yet contain SP updates
my $PATCH_BRANCH = shift @opts; # patch branch containing SP updates.
(my $EXPORT_PATH = shift @opts) =~ s/\\/\//g;
open my $LOG, '>', $PATCH_BRANCH . '_file_generation.log';
my $patch_branch_info = get_patch_branch_info();
my $NEW_PATCH_BRANCH = 'patch_' . CV_MAP()->{lc $patch_branch_info->[0]} . lc $patch_branch_info->[2];
my $LIST_FILE = "$EXPORT_PATH/$NEW_PATCH_BRANCH/$NEW_PATCH_BRANCH" . '.lis';

log_it("Repo path: $REPO_PATH\n");
log_it("Main branch: $MAIN_BRANCH\n");
log_it("Patch branch: $PATCH_BRANCH\n");
log_it("Export path: $EXPORT_PATH\n");
log_it("New patch branch: $NEW_PATCH_BRANCH\n");

my @PATCH_FILES;

export_patch_files();
extract_zip_archive();
arrange_patch_files();
generate_list_file();
log_it("\n=== SCRIPT COMPLETED SUCCESSFULLY ===\n");

## Export the patch files from Git as defined by the diff of the patch branch against the baseline.
sub export_patch_files {
  # Get file diff list from Git
  my $diff_filter = 'ACMRTUXB'; # Include all diff types except deleted files.
  log_it("Using diff filter: $diff_filter\n");
  @PATCH_FILES = grep {`git -C "$REPO_PATH" diff --diff-filter=$diff_filter --ignore-space-change --ignore-blank-lines $MAIN_BRANCH..$PATCH_BRANCH -- $_`}
    split "\n", `git -C "$REPO_PATH" diff --diff-filter=$diff_filter --name-only $MAIN_BRANCH..$PATCH_BRANCH`;
  filter_patch_files();
  log_it("File list:\n\t");
  log_it((join "\n\t", @PATCH_FILES));
  log_it("\n");

  # Generate the archive from the diff list
  my $file_list = join "\n", @PATCH_FILES;
  my $archive_output = `git -C "$REPO_PATH" archive -o "$EXPORT_PATH/$NEW_PATCH_BRANCH.zip" $PATCH_BRANCH $file_list`;

  # Print success/fail message
  log_it(($? == 0? "\n=== Archive creation SUCCESS ===\n" : "\n!!! Archive creation FAIL !!!\n"));
}

## Extract the archive - git-archive stores it as an archive.
sub extract_zip_archive {
  my $result = eval {
    my $extractor = Archive::Extract->new(archive => "$EXPORT_PATH/$NEW_PATCH_BRANCH.zip");
    $extractor->extract(to => "$EXPORT_PATH/$NEW_PATCH_BRANCH");
    unlink "$EXPORT_PATH/$NEW_PATCH_BRANCH.zip";
  };
  unless($result) {
    log_it($@);
  }
  log_it("=== Archive extract SUCCESS ===\n");
}

sub arrange_patch_files {
  # Copy files under root to the top level in the patch folder.
  (my $source      = "$EXPORT_PATH/$NEW_PATCH_BRANCH/root/") =~ s/\//\\/g;
  (my $destination = "$EXPORT_PATH/$NEW_PATCH_BRANCH/") =~ s/\//\\/g;

  # Using system calls because Perl copy functionality sucks and too lazy to install modules from CPAN.
  `echo off`;
  `xcopy /y /e "$source*" "$destination"`;
  `rd /s /q "$source"`;
}

sub filter_patch_files {
  # Remove java source files
  @PATCH_FILES = grep !/\.java/, @PATCH_FILES;
  # Remove t folder
  @PATCH_FILES = grep !/^root\/t/, @PATCH_FILES;
  # Sort alphabetically for easy human reading
  @PATCH_FILES = sort {$a cmp $b} @PATCH_FILES;
}

sub generate_list_file {
  my @lines;
  for my $file (@PATCH_FILES) {
    my $line .= EXPORT_PATH() . "/$NEW_PATCH_BRANCH";
    $line .= '/' . $file . "\t";
    $line =~ s/root\///;
    (my $name, my $path) = fileparse($file);
    if (scalar(my @slash_count = $file =~ /\//g) > 1) {
      $line .= $path;
    }
    push @lines, $line;
  }
  open my $list_file, '>', "$LIST_FILE";
  print $list_file join "\n", @lines;
  print $list_file "\n";
  close $list_file;
}

sub get_patch_branch_info {
  my @names = split /\_/, $PATCH_BRANCH;
  unless ( CV_MAP()->{lc $names[0]} ) {
    log_it("Bad patch branch provided: $PATCH_BRANCH!\n");
    exit(0);
  }

  return \@names;
}

sub log_it {
  my $txt = shift;

  print $txt;
  print $LOG $txt;
}
