@ECHO OFF
rem
rem Start the 'PulseCheck ED Update' program in a DOS window
rem  minimized if executing with the TK package.
rem  displayed normally when in command mode
rem
perl -e "print qq/Perl Version '$^V'\n/;"
perl -e "eval{use Tk;}; exit ( $@ ? 1 : 0 );"
IF %ERRORLEVEL% == 0 GOTO TK_OK
ECHO
ECHO Start the 'PulseCheck ED Update' program in a DOS window
ECHO
start "PulseCheck ED Update" perl -S update.ibx -cp
GOTO DONE
:TK_OK
ECHO Start the 'PulseCheck ED Update' program in a Prompt window
start /min "PulseCheck ED Update" perl -S update.ibx -p
IF %ERRORLEVEL% == 0 GOTO DONE
ECHO
:DONE
rem CLS
rem EXIT