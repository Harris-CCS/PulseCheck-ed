use strict;
use Storable qw(thaw retrieve);
use Data::Dumper;

my $file = shift;
my $data;
if (!eval {$data = retrieve $file; 1;}) {
    open my $frozen, $file;
    my $all;
    while (my $line = <$frozen>) {
        $all .= $line;
    }
    close $frozen;
    if (!eval {$data = thaw $all; 1;}) {
        exit;
    }
}

open my $temp, '>', 'temp.txt';
print $temp Dumper $data;
close $temp;

system('start notepad.exe temp.txt');
sleep 2;
unlink 'temp.txt';
