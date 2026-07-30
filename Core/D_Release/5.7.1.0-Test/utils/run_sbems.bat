@ECHO OFF
REM
REM run_sbems.bat - run the Service Broker EMS Perl script
REM 
REM arguments: 	%1: name of the fileserver where SQL Server resides;
REM							Service Broker External Activator Windows service
REM							resides on this machine
REM
REM calling sequence: run_sbems ross-devmain
REM
perl c:\ibex\utils\sbems.pl ^
    --database=ibex ^
    --dbserver=%1 ^
    --fileserver=%1 ^
    --sql_server_instance=MSSQLSERVER ^
