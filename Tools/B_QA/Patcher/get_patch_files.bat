rem @echo off
set ssdir=\\picischi-public\sourcesafe_repo$
rem set path="%path%;c:\Program Files\Microsoft Visual SourceSafe"
rem Put VSS username and password here
set ssuser=patchmaker
set sspwd=ibexibex

ss cp %1
ss get ED_PulseCheck_patch*unsigned.bin
