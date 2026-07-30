@ECHO OFF
ECHO ##################################################
ECHO #                                                #
ECHO #               Setup environment                #
ECHO #                                                #
ECHO ##################################################
ECHO.

ECHO Setting IBEX to c:\ibex
SET IBEX=c:\ibex
ECHO Setting APACHE22 to c:\apache22
SET APACHE22=c:\apache22
ECHO Updating PATH Environment ...
SET PATH=%PATH%;%APACHE22%\bin;%APACHE22%\modules;
ECHO %PATH%
ECHO Updating PERL5LIB Environment ...
SET PERL5LIB=%PERL5LIB%;%IBEX%\root;%IBEX%\root\t
ECHO %PERL5LIB%

