@echo off
SET PATH = %PATH%;E:\apache2\bin;
CALL _email_addresses.bat
perl E:\help\root\help_test_db.ibx | perl _email_tests.pl %MAIL_SERVER% john_humanski@picis.com %EMAIL% "Automated Test Failure Report (%DATE% %TIME%) for %COMPUTERNAME% %SERVER_NAME%"  2> testing_mail.err