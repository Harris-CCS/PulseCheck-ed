# This script is used to generate files for PulseCheck patch release.
# Usage: perl get_file_from_perforce.pl stream_name
# For example: 
#     perl get_file_from_perforce.pl 5.2_Patch_A
#     perl get_file_from_perforce.pl Aspen_Patch_B
# The assumption is when creating stream for patch release, the naming convention
# is always: number . number _Patch_ Capital Letter

use strict;
use File::Path qw(make_path rmtree);
use File::Basename;
use File::Copy;

# Collect the change ids from perforce for this to-be-released stream
my %cv_mapping = (
    '5.2'   => 1550, 
    '5.3'   => 1600,
    'Aspen' => 1600,
    '5.4'   => 1675,
    'Breckenridge' => 1675,
    '5.5'   => 1735,
    'Copper' => 1735,
    'Edelweiss' => 1830,
);

my @changelist;
my $patch = shift;

my $log_file = $patch . '_file_generation.log';

# The directory for patch file is like patch_1600a, which
# contains a file patch_1600a.lis to list all the files/directory 
my @names = split /\_/, $patch;
my $dir_name = 'patch_'. $cv_mapping{$names[0]}. lc $names[2];
rmtree($dir_name) if (-e $dir_name);
my $patch_list = $dir_name. '.lis';

open my $log, '>', $log_file;
print $log "patch is $patch\n";
 
my $stream_root = "//PulseCheck/$patch";
my $stream = "$stream_root/...";
print $log "stream is $stream\n";

print $log "\n\n#####################################
Collecting change ids based on stream:\n\n";
# step 1: run p4 changes command to find change list for this stream
# and put output into @temp array. The change id is a 5 digit (at least 5?) number,
# parse the output and put the id into @changelist array
# Pick the first one as the base, and compare the rest with the base to find
# all changed files in this stream.
 
my @temp = `p4 changes $stream`;
print $log " @temp\n";
@changelist = map{/Change\s(\d{5,})\s/; $_= $1;} @temp;
print $log "changelist contains: @changelist\n";

# Be default the output seems sorted already, but sort again anyway.
my @sort_changelist = sort @changelist;
print $log " sorted: @sort_changelist\n";

# Pick the first change id from change list as the base.
my $base = shift @sort_changelist;
print $log " change base is $base\n";
print $log " change list is: @sort_changelist\n";

# step 2: run p4 diff2 command to compare the change id and its base id,
# collect all the changed files and put into hash table %patch_file_list.
# At the same time, parse the file name for their directory paths and 
# create directory structures, such as root, root/ibex, root/rmi, .... 

print $log "\n\n#####################################
Collecting files based on change ids:\n\n";
my %patch_file_list;

foreach (@sort_changelist) {
    print $log " collecting file on change id $_\n";
    my $command = 'p4 diff2 -q -t '. "-S $stream_root". " -P $stream_root ". "$stream\@$base $stream\@$_";
    print $log "\n command issued is: $command\n\n";
    my @temp = split /\n/, `$command`;
    foreach (@temp){
        print $log " $_\n";
        if ( /\/\/PulseCheck\/$patch\/(\S+\.\S+)\#\d/i ) {
        	  my $file = lc $1;
            # Exclude /root/t/... files
            if ($file !~ /root\/(t|help)\/\S+$/) {              
              print "file is $file\n";
              $patch_file_list{$file} = undef if !exists $patch_file_list{$file};
              print $log " $file\n";
           }
        }
    }
}

# Step 3: create directory named to the desired patch name
# For example, the stream name is Breckenridge_Patch_A, its corresponding
# patch file directory name should be Patch_1675a
if (-e $dir_name) {
  rmtree $dir_name;
}

mkdir $dir_name || die "Could not create $dir_name: $!";

# Step 4: output name and directory to .lis file
open my $list, '>', $dir_name . '/' . $patch_list;
my $original_path; # Keep path from patch_1675a/(root|link|etc)/.../ to (root|link|etc)/.../
foreach my $file ( keys %patch_file_list ) {
  (my $name, my $path) = fileparse($file);

  # If path has root in it, it needs special handling
  # If only root, original path is empty else it is the path
  if (substr($path,0,5) eq 'root/') {
  	$original_path = length $path == 5 ? '' : $path; 
    $path = substr($path,5);
    $file = $path . $name;
  } else {
    $original_path = $path;
  }
  $path = "$dir_name\\$path";

  make_path($path, {mode => 0777}) if ( ! -d $path);

  # output file name, directory to .lis file
  my $list_file_name = 'C:/Patches/dev/' . $dir_name . '\\' . $file;
  print $list "$list_file_name\t$original_path\n";
}
close $list;

# step 5: run p4 print command to output all the files changed in this stream
# to local directory, which is already constructed in step 3.
print $log "\n\n#####################################
Extract files from depot to current directory.\n\n";
foreach (keys %patch_file_list) {
    print $log " $_\n";
    my $source = "//PulseCheck/$patch/".$_;
    $_ = substr($_,5) if substr($_,0,5) eq 'root/';
    my $target = $dir_name.'\\'.$_;
    my $cmd = "p4 print -o $target $source";
    #print "output cmd is $cmd\n";
    system($cmd);
}
close $log;