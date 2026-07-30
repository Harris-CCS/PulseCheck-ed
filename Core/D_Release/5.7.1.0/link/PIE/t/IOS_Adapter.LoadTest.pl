use strict;

use Time::HiRes qw ( time );
use IOS::Adapter;
use IOS::Patient;

my ($ios, $patient);
    
eval {
    $ios = IOS::Adapter->new('ProductID' => 'TPED');
    $patient = IOS::Patient->new('ID' => '50^^^&1.3.6.1.4.1.21367.2010.1.2.300.2.6&ISO');
};
if ($@) {
    printf "error when creating IOS::Adapter instance %d %s\n", $@->error_code, $@->error_message;
    exit;
}

for (my $i = 0; $i < 160; $i++) {
    eval {
        my $documents = $ios->get_documents('Patient' => $patient);
        my $counter = 1;
        printf "%03d GOOD[%d]\n", $i, scalar(@$documents);
    };
    if ($@) {
        printf "%03d BAD %d %s\n", $i, $@->error_code(), $@->error_message, $@->stacktrace;
    }    
}
