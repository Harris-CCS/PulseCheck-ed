del *.class
del presentation\*.class
del imageprocessing\*.class
del scanners\*.class

javac Biometrics.java -cp lib\*;presentation;"%JAVA_HOME%\jre\lib\plugin.jar";. ^
  && jar cvfm biometrics.jar manifest.mf *.class imageprocessing\*.class presentation\*.class scanners\*.class ^
  && jarsigner -storetype pkcs12 -keystore HarrisCodeSigningCert.p12 biometrics.jar "harris, n. computer corporation's comodo ca limited id" ^
  && copy /y biometrics.jar ..\root\biometrics\ ^
  && copy /y lib\*.jar ..\root\biometrics\lib\