@ECHO OFF
ECHO ##################################################
ECHO #                                                #
ECHO #             Checking environment               #
ECHO #                                                #
ECHO ##################################################
ECHO.
IF DEFINED IBEX (ECHO IBEX Directory: %IBEX% ) ELSE (GOTO MISSINGIBEX)
IF DEFINED APACHE22 (ECHO Apache 2.2 Directory: %APACHE22% ) ELSE (GOTO MISSINGAPACHE22)

SET MODPERL=
for %%X in (mod_perl.so) do (set MODPERL=%%~$PATH:X)
IF DEFINED MODPERL (ECHO Found %MODPERL% ) ELSE (GOTO MISSINGMODPERL)

SET APACHE_HTTPD=
for %%X in (httpd.exe) do (set APACHE_HTTPD=%%~$PATH:X)
IF DEFINED APACHE_HTTPD (ECHO Found %APACHE_HTTPD% ) ELSE (GOTO MISSINGAPACHEHTTPD)

perl -e "eval { require IBEX::DB }; if ($@) { exit 1; } { exit 0 }"
IF ERRORLEVEL 1 GOTO MISSINGIBEXMODULES
ECHO Found IBEX perl modules

perl -e "eval { require TestMethods }; if ($@) { exit 1; } { exit 0 }"
IF ERRORLEVEL 1 GOTO MISSINGIBEXTESTMODULES
ECHO Found IBEX perl test modules

ECHO.
ECHO ############# VALID ENVIRONMENT ################
ECHO.
ECHO The automated test suite should run correctly in this environment
ECHO.
GOTO END

:MISSINGIBEX
Set ERRORMESSAGE=Missing IBEX environment variable.  This should be set to the local ibex directory (ie C:\ibex)
GOTO DISPLAYERROR

:MISSINGAPACHE22
Set ERRORMESSAGE=Missing APACHE22 environment variable.  This should be set to the Apache 2.2 directory (ie C:\Apache22)
GOTO DISPLAYERROR

:MISSINGMODPERL
Set ERRORMESSAGE=Cannot find mod_perl.so in PATH environment variable. The Apache 2.2 modules directory should be added to the PATH environment variable.
GOTO DISPLAYERROR

:MISSINGAPACHEHTTPD
Set ERRORMESSAGE=Cannot find httpd.exe in PATH environment variable. The Apache 2.2 bin directory should be added to the PATH environment variable.
GOTO DISPLAYERROR

:MISSINGIBEXMODULES
Set ERRORMESSAGE=Cannot find IBEX perl modules. The IBEX perl directory (ie C:\ibex\root) should be added to the PERL5LIB environment variable.
GOTO DISPLAYERROR

:MISSINGIBEXTESTMODULES
Set ERRORMESSAGE=Cannot find IBEX perl test modules. The IBEX perl directory (ie C:\ibex\root\t) should be added to the PERL5LIB environment variable.
GOTO DISPLAYERROR

:DISPLAYERROR
ECHO.
ECHO ############# INVALID ENVIRONMENT ################
ECHO.
ECHO %ERRORMESSAGE%
GOTO END

:END
pause
