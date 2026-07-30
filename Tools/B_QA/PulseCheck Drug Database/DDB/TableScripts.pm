use strict;

my $cmd = 'sqlps -Command ""&{./TableScripts.ps}""';
print "$cmd\n";
system ( 'sqlps -Command ""&{./TableScripts.ps}""' );