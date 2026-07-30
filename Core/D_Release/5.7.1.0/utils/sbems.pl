#!c:\perl\bin\perl.exe -w

# sbems - Service Broker Emergency Medical Service
#         examine the components of the ED PulseCheck Service Broker App;
#         try to resuscitate if dead
#
#	CALLING SEQUENCE:
#    sbems.pl	[ --csharp_app_logfile ]						# full path to c# app's logfile
#							[ --database ]											# database name ex. ibex
#							[ --dbserver ]											# if db server is on different machine than fileserver, specify it here
#							  --fileserver											# name of the machine of interest, default: name of machine on which this program is being run ex. ross-devmain
#							[ --sql_server_instance_name	]			# default: MSSQLSERVER
#							[ --ssbeas_logfile ]								# full path to SQL Server Service Broker External Activator's logfile
#
# 10/22/2015 - rather than requiring the user to specify the location
#				of the log files on the command line, now this program gets a
#				list of the fileserver's admin shares and finds the log
#				files itself; note that this is merely a convenience;
#				one may still specify the log file location on the command
#				line if desired 
#
# NOTE: to keep the read of the PulseCheck trigger from the target queue
#				from being truncated, needed to add
#				    ,LongReadLen => 1000000		# must do this or the reads from the target queue will truncate
#				when opening the connection to the database (see fn connect_to_db());
#				also, in the sql query, had to convert to varchar(max) instead of xml (see prepare_sql_statements());
#				also, when retrieving (in display_contents_of_target_queue()),
#				had to set encoding to UTF16 so that characters were interpreted correctly
#
# sbems_000.pl - program created by jbw
#

use strict;
use warnings;
use Getopt::Long;
use DBI qw(:sql_types);
use TailLite qw(tail);
use Encode qw(encode decode);
use File::Spec::Win32 qw(canonpath);

my $connection;	# database connection object
my $database;
my $dbh;		# database handle
my $dbserver;
my $fileserver;
my $sql_server_instance;

my %sthh;		# statement handle hash
my $sql;

# path to PowerShell executable
my $psexe = "C:\\Windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe";
my $list_admin_shares = "";   

my $ssbeas_logfile;
my $csharp_app_logfile;


# BEGIN BLOCK START

BEGIN {
    # die if GetOptions returns warnings
    # print all other warnings
    $SIG{__WARN__} = sub {
        my $message = shift;
        if ($message =~ /^(Option .* requires an argument|Value .* invalid for option|Unknown option)/) {
            chomp ($message);
            print "$message; aborting.\n";
            die ($message);
        }
        print "$message\n";
    };
}

# BEGIN BLOCK END

# MAIN PROGRAM START

    init();
    connect_to_db($database, $dbserver);
    prepare_sql_statements();
    
    ensure_ssbeas_is_running($fileserver);
    ensure_target_queue_is_running();
    display_contents_of_target_queue();
    display_logfiles();
    
    clean_up();

# MAIN PROGRAM END

sub clean_up {
    disconnect_from_db();
}

sub display_contents_of_target_queue {

		my $trigger_text;
				
    eval {

				# remember: must do the execute before attempting to bind    	
        $sthh{GET_CONTENTS_OF_TARGET_QUEUE}->execute();
        $sthh{GET_CONTENTS_OF_TARGET_QUEUE}->bind_col(1, \$trigger_text, SQL_WVARCHAR);
                
        print "\n ******* EDPCEventTargetQueue start ******* \n\n";        
        while ($sthh{GET_CONTENTS_OF_TARGET_QUEUE}->fetch) {  # retrieve one row
        	print decode('UTF16', $trigger_text, Encode::FB_QUIET), "\n\n";
        }
        print "\n ******* EDPCEventTargetQueue end   ******* \n\n";        
    };
    if ($@) {
        print "ERROR '$@' retrieving EDPCEventTargetQueue contents - rolling back.\n";
        $dbh->rollback;
    }
    else {
        print "Retrieving EDPCEventTargetQueue contents successful - committing.\n";
        $dbh->commit;
    }    
}

sub display_logfiles {

		print "\n";
		print "Displaying '$ssbeas_logfile'\n";    
    tail( { 'filename' => $ssbeas_logfile
			,'encoding' => 'UTF-16LE' 
			,'caption' => 'SQL Server Service Broker External Activator logfile' } );

		print "Displaying '$csharp_app_logfile'\n";    
    tail( { 'filename' => $csharp_app_logfile
			,'caption' => 'C# App logfile'
			,'lines_reqd' => 100 } );
}

#
# ensure that SQL Server Service Broker External Activator service (ssbeas)
# is running
#

sub ensure_ssbeas_is_running {
    
    my $ssbeas_server = shift;
    
    my @exit_code;
    
    my $ssbeas_status = get_ssbeas_status($ssbeas_server);
    if ($ssbeas_status =~ /^Running$/) {
        print "SQL Server Service Broker External Activator Windows service (SSBEAS) is running.\n";
        return;
    }
    else {
        print "SQL Server Service Broker External Activator Windows service (SSBEAS) is NOT running.\n";
    }
        
    @exit_code = start_ssbeas($ssbeas_server);
    if ($exit_code[0] == 0) {
        print "All is well; ck for 'started' status\n";
    }
    else {
        if ($exit_code[0] == 1066 && $exit_code[1] == 21) {
            print "\nSSBEAS can't start; check path to XferPulseCheckTriggersToHSF executable in EAService.config file (at xpath /Activator/ApplicationServiceList/ApplicationService[\@name='EDPCEventTargetService']/LaunchInfo/ImagePath).\n";
        }
        else {
            print "Unknown error condition: exit code = $exit_code[0], service specific exit (error) code = $exit_code[1].\n";
        }
        clean_up();
        exit;
    }
    #print "output of start cmd = '" . chomp($output_of_start_cmd) . "'\n";
    
    $ssbeas_status = get_ssbeas_status($ssbeas_server);
    
    my $number_of_times_to_check_ssbeas_status = 5;
    while ($ssbeas_status !~ /^Running$/ && $number_of_times_to_check_ssbeas_status--) {
        print "SSBEAS not yet running; will wait a bit and check again...\n";
        sleep 5;
        $ssbeas_status = get_ssbeas_status($ssbeas_server);
    }

    print "After while, \$ssbeas_status = '$ssbeas_status'\n";
    $number_of_times_to_check_ssbeas_status = 0;    
    if ($ssbeas_status =~ /^Running$/) {
        print "if check successful.\n";
    }
    else {
        print "if check unsuccessful.\n";
    }
    
}

sub ensure_target_queue_is_running {
    
    eval {
        print "Running stored procedure dbo.pci_SetEDPCEventTargetQueueStatus \@SetQueueStatusTo = 'ON'; this enables the queue AND recreates event notification.\n";
        $dbh->do(q{EXEC dbo.pci_SetEDPCEventTargetQueueStatus @SetQueueStatusTo = 'ON'});
    };
    if ($@) {
        print "ERROR! Unable to set EDPCEventTargetQueueStatus to 'ON'\n";
        $dbh->rollback;
    }
    else {
        print "Setting EDPCEventTargetQueueStatus to 'ON' operation successful.\n";
        $dbh->commit;
    }
}

sub find_file_on_admin_share {
	
	my $file_of_interest_template = shift;
	
	my $file_of_interest;
	
	# this PowerShell script by Simon Catlin (via serverfault.com) lists admin shares;
	# note a modification from the original: the pipe symbol had to escaped with ^;
	# included script here rather than in a separate .ps1 file
	# because didn't know how to definitively specify the
	# the .ps1 file's path (couldn't just use .\list_admin_shares.ps1
	# since we aren't necessarily in a specific directory at runtime
	# on a client's machine);
	
	my $ps_script = '[System.Management.ManagementBaseObject[]] $Local:arrShares        = @(); ';
	$ps_script .= ' [System.Management.ManagementBaseObject]   $Local:objShare         = $null; ';
	$ps_script .= ' $arrShares = Get-WMIObject -class "Win32_Share" -namespace "root\CIMV2" -computername ' . $fileserver . ' -ErrorAction SilentlyContinue ^| ';
	$ps_script .= ' Where-Object { $_.Type -eq 2147483648 }; ';
	$ps_script .= ' if ( $? ) {   ';
	$ps_script .= ' foreach ( $objShare in $arrShares ) {         Write-Output ( $objShare.Name );         } ';
	$ps_script .= ' } else {  ';
	$ps_script .= '  Write-Output -Object "ERROR."; } ';
	
	# list the admin shares available on $fileserver
	
	my @admin_share = `$psexe $ps_script`;
	
	foreach (@admin_share) {
		chomp;
		next if (length($_) > 2);

		$file_of_interest = $file_of_interest_template;
		$file_of_interest =~ s/COMPUTERNAME/$fileserver/;
		$file_of_interest =~ s/ADMIN_SHARE/$_/;

		# use canonpath to avoid having to escape the dollar sign in admin_share
		# and all the backslashes in the path		
		$file_of_interest = File::Spec::Win32->canonpath($file_of_interest);
		
		if (-f $file_of_interest) {
			return ($file_of_interest);
		}

	}
	return "NOT FOUND!";
}

sub get_ssbeas_status {

    my $ssbeas_server = shift;
    
    # NOTE: must escape the pipe symbol (precede it with ^) to keep DOS shell from misinterpreting it
    my $out = `$psexe Get-Service -ComputerName $ssbeas_server SSBExternalActivator ^| Format-Table -Auto`;
    if ($out =~ m/^(Running|Stopped).?SSBExternalActivator/m) {
        return ($1);
    }
    return ("");
}

sub init {

    GetOptions(	'csharp_app_logfile=s' => \$csharp_app_logfile
				, 'database=s' => \$database
				, 'dbserver=s' => \$dbserver
				, 'fileserver=s' => \$fileserver
				, 'sql_server_instance_name=s' => \$sql_server_instance
				, 'ssbeas_logfile=s' => \$ssbeas_logfile
    );

    # remove newlines if present
    chomp($csharp_app_logfile) if defined $csharp_app_logfile;
    chomp($database) if defined $database;
    chomp($dbserver) if defined $dbserver;
    chomp($fileserver) if defined $fileserver;
    chomp($sql_server_instance) if defined $sql_server_instance;
    chomp($ssbeas_logfile) if defined $ssbeas_logfile;
    
    # set defaults if not defined on the command line
    $csharp_app_logfile = ($csharp_app_logfile) ? $csharp_app_logfile : find_file_on_admin_share('//COMPUTERNAME/ADMIN_SHARE/ibex/ServiceBroker/XferPulseCheckTriggersToHSF/logs/XferPulseCheckTriggersToHSFLog.txt');
    $database = ($database) ? $database : "ibex";
    $fileserver = ($fileserver) ? $fileserver : `echo %computername%`;
    $dbserver = ($dbserver) ? $dbserver : $fileserver;
    $sql_server_instance = ($sql_server_instance) ? $sql_server_instance : "MSSQLSERVER";
    $ssbeas_logfile = ($ssbeas_logfile) ? $ssbeas_logfile : find_file_on_admin_share('//COMPUTERNAME/ADMIN_SHARE/Program Files/Service Broker/External Activator/Log/EATrace.log');
    
    if ($sql_server_instance !~ /^MSSQLSERVER$/i) {
        $dbserver .= "\\$sql_server_instance";
    }

    chomp($database);
    chomp($dbserver);
    chomp($fileserver);
    chomp($sql_server_instance);
    
		print "\n";
    print "Database            = '$database'\n";
    print "Database server     = '$dbserver'\n";
    print "Fileserver          = '$fileserver'\n";
    print "SQL Server instance = '$sql_server_instance'\n";
    print "\n";
    
}

sub prepare_sql_statements {

        $sthh{GET_CONTENTS_OF_TARGET_QUEUE} = $dbh->prepare(q{

                    --USE ibex;
                    --SELECT CAST(message_body AS XML) AS 'message_text', *
                    SELECT CAST(message_body AS varchar(max)) AS 'message_text', *
                    --SELECT CONVERT(XML, message_body) AS 'message_text', *
                    FROM EDPCEventTargetQueue
                    WITH (NOLOCK)
                    ORDER BY queuing_order desc;

        });

}

sub start_ssbeas {
    
    my $ssbeas_server = shift;
    
    # I think I have to do the following to get this to work (because WMI objects are not dynamic; they get initial values and are not updated):
    #        create a WMI object, $objWMIService
    #        start SSBEA with $objWMIService.StartService()
    #        create another WMI object ($objWMIService2) to get the results of the StartService() (stupid, I realize but PowerShell doesn't seem to work correctly unless we do this)
    #        check results of StartService(), specifically $objWMIService2.ExitCode and $objWMIService2.ServiceSpecificExitCode
    #        if they are 1066 and 21 respectively, path to executable in SSBEAS config file is incorrect
    
    print "Attempting to start SSBEAS on $ssbeas_server...\n"; 
    # note that you can't just use Start-Service because it only starts services on the local machine
    #my $result_of_start_attempt = `$psexe Get-Service -Name SSBExternalActivator -ComputerName $ssbeas_server ^| Set-Service -Status Running`;
    #my $cmd = $psexe . 
    #my $result_of_start_attempt = `$psexe \$objWMIService = Get-Wmiobject -Class win32_service -computername localhost -filter "name = 'SSBExternalActivator'";$objWMIService.ServiceSpecificExitCode`;
    # DOS & Perl escaping strike again
    # this is golden - returns Service Specific Exit (Error) Code ### my $result_of_start_attempt = `$psexe \$objWMIService = "Get-Wmiobject -Class win32_service -computername localhost -filter ""name = 'SSBExternalActivator'""";\$objWMIService.ServiceSpecificExitCode`;
    # golden golden - returns both Exit Code & Service Specific Exit (Error) Code ### my ($exit_code, $service_specific_exit_code) = `$psexe \$objWMIService = "Get-Wmiobject -Class win32_service -computername localhost -filter ""name = 'SSBExternalActivator'""";\$objWMIService.ExitCode;\$objWMIService.ServiceSpecificExitCode`;
    #my ($exit_code, $service_specific_exit_code) = `$psexe \$objWMIService = "Get-Wmiobject -Class win32_service -computername $ssbeas_server -filter ""name = 'SSBExternalActivator'""";\$objWMIService.StartService();Start-Sleep -s 10;\$objWMIService1 = "Get-Wmiobject -Class win32_service -computername $ssbeas_server -filter ""name = 'SSBExternalActivator'""";\$objWMIService1.ExitCode;\$objWMIService1.ServiceSpecificExitCode`;

    # finally! this works. we have to do it in two steps;
    # maybe the single line was too long;
    # note that the double quotes have to be dos-escaped,
    # that is, doubled, and the powershell variables have
    # to be escaped so that Perl doesn't try to replace them
    my ($exit_code, $service_specific_exit_code) = `$psexe \$o = "Get-Wmiobject -Class win32_service -computername $ssbeas_server -filter ""name = 'SSBExternalActivator'""";\$o.StartService();`;
    ($exit_code, $service_specific_exit_code) = `$psexe \$n = "Get-Wmiobject -Class win32_service -computername $ssbeas_server -filter ""name = 'SSBExternalActivator'""";\$n.ExitCode;\$n.ServiceSpecificExitCode"`;

    #my ($exit_code, $service_specific_exit_code) = `$psexe \$objWMIService = "Get-Wmiobject -Class win32_service -computername $ssbeas_server -filter ""name = 'SSBExternalActivator'""";\$ec=\$objWMIService.ExitCode;\$ssec=\$objWMIService.ServiceSpecificExitCode;if (\$ec -eq 1066 -and \$ssec -eq 21) { echo \$ec; echo \$ssec; } else { \$objWMIService.StartService();echo 0;echo 0 }`;
    chomp($exit_code) if defined $exit_code;
    chomp($service_specific_exit_code) if defined $service_specific_exit_code;
    print "exit code = '$exit_code', service specific exit code = '$service_specific_exit_code'\n";
    return ($exit_code, $service_specific_exit_code);
}

sub connect_to_db {

    my ($db, $server) = @_;

    print "Connecting to database $db at server $server...\n";
    eval {
    
        $connection = 'dbi:ODBC:driver={SQL Server};'
            . "Server=$server;"
            . "Database=$db;"
            . 'Trusted_Connection=Yes'
        ;
    
        $dbh = DBI->connect(
            $connection,
            undef,    # trusted connection uses the Windows 
            undef,    # credentials of user running this program;
                    # thus, no need to explicitly specify
                    # username/login
            {
                RaiseError => 1
                ,AutoCommit => 0
                ,LongReadLen => 1000000		# must do this or the reads from the target queue will truncate
                ,LongTruncOk => 1
            }
        );
    };

    if ($@) {
        die "Error $DBI::errstr connecting to database $db; aborting.\n";
    }
    else {
        print "Connect to database $db successful.\n";
        #print "ODBC has unicode: ", ($dbh->{odbc_has_unicode} == 1) ? "TRUE" : "FALSE", "\n";
        print "ODBC has unicode: $dbh->{odbc_has_unicode}\n";
        
        #my $sth = $dbh->func("SQL_ALL_TYPES", "GetTypeInfo");
  			#DBI::dump_results($sth);


    }

}

sub disconnect_from_db {

    if ($dbh) {
        print "Disconnecting from database\n";
        $dbh->disconnect;
    }
}
