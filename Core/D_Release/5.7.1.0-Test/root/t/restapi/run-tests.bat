@ECHO OFF
ECHO ##################################################
ECHO #                                                #
ECHO #     Running RESTAPI Automated Testing          #
ECHO #                                                #
ECHO ##################################################
ECHO.
perl t/TEST -libmodperl %APACHE22%\modules\mod_perl.so %*