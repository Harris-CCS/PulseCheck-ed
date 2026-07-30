@SET PRG="C:\Program Files (x86)\Java\jdk1.8.0_144\bin\jarsigner" -keystore harris.pfx -storepass fM6x*VQeEsx5 -storetype pkcs12 -tsa http://tsa.starfieldtech.com -debug -verbose:all -certs
@SET KEY=1bb810e7-1b5e-4351-a178-c598a9d6de63
@%PRG% resources/jars/commons-codec-1.6.jar %KEY%
@%PRG% resources/jars/commons-logging-1.1.3.jar %KEY%
@%PRG% resources/jars/fluent-hc-4.3.1.jar %KEY%
@%PRG% resources/jars/httpclient-4.3.1.jar %KEY%
@%PRG% resources/jars/httpclient-cache-4.3.1.jar %KEY%
@%PRG% resources/jars/httpcore-4.3.jar %KEY%
@%PRG% resources/jars/httpmime-4.3.1.jar %KEY%
@%PRG% resources/jars/jia-core.jar %KEY%
@%PRG% resources/jars/json-simple-1.1.1.jar %KEY%
@%PRG% resources/jars/JTwain.jar %KEY%
