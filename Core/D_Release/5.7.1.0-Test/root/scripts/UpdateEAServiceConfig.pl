# Update Service Broker Config to have retry attempts and retry interval args
# See sample updated config line below
# <CmdLineArgs>ROS-PATCH-DEV ibex "c:\\ibex\\ServiceBroker\\XferPulseCheckTriggersToHSF\\Logs\\XferPulseCheckTriggersToHSFLog.txt" "http://localhost:9980/trigger" 20000 3 MINUTIAE</CmdLineArgs>

use strict;
use warnings;

my $config_file = "C:\\Program Files\\Service Broker\\External Activator\\Config\\EAService.config";

my $retry_attempts = 3;
my $retry_interval = 20000;

open (FILE, '<', $config_file) or die "Can't open $config_file $!";
chomp(my @lines = <FILE>);
close FILE;

my @updated_config;

foreach my $line ( @lines ){

    if( $line =~m/<\/CmdLineArgs>/ ){

        if ( $line =~m/"\s\d+\s\d+\s\S+<\/CmdLineArgs>/ ){
	    print "$line\n\n";
	    print "Already seems to have retry attempts and retry interval arguments populated\n";
	    print "Exiting...\n";
	}
	elsif( $line =~m/"\s(\S+)<\/CmdLineArgs>/ ){

            my $log_level = $1;
            print "Updating config tag <CmdLineArgs>:\n";
	    print "$line\n";
            $line =~s/$log_level/$retry_interval $retry_attempts $log_level/;
	    print "Updated tag:\n";
	    print "$line\n";
	}
    }

    push(@updated_config, $line);
}

open (NEWFILE, '>', $config_file) or die "Can't open $config_file $!";

foreach my $new_line ( @updated_config ){

	print NEWFILE "$new_line\n";
}

close NEWFILE;


