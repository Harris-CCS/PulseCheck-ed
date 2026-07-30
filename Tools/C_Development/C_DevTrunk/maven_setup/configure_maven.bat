set @echo off

echo Installing SQL jar to local Maven repository ^
&& mvn install:install-file -Dfile=sqljdbc4.jar -Dpackaging=jar -DgroupId=com.microsoft.sqlserver -DartifactId=sqljdbc4 -Dversion=4.0 ^
&& echo Installing DigitalPersona jar to local Maven repository ^
&& mvn install:install-file -Dfile=dpuareu.jar -Dpackaging=jar -DgroupId=com.digitalpersona.uareu -DartifactId=dpuareu -Dversion=2.2.3 ^

&& echo Jars installed
