import java.security.*;
import java.io.*;
public class ibx11 {

public static void main (String args[]) {
//String ck=Server.getVariable("HTTP_Cookie");
getenv env = new getenv();
String ck = env.getenv("HTTP_COOKIE");
if(ck==null){loc("index.ibx");}
int ix=ck.length();if(ix<7){loc("index.ibx");}
String cka=ck.substring(5,6);
if(!cka.equals("u")){loc("index.ibx");}

String ea="<HTML><HEAD><TITLE>Ibex DSA Keys</TITLE></HEAD><BODY BGCOLOR=FFFFFF>";
String eb="\n<B><FONT COLOR=RED>Ibex edit check ibx11";
String ec="\n<FORM METHOD=POST ACTION=dummy.ibx>";
String ed="\n<INPUT TYPE=BUTTON VALUE=Back ONCLICK=window.history.go(-1)></FORM></BODY></HTML>";
try
{ck=env.getenv("QUERY_STRING");
 if(ck.length()==0){System.out.println(ea + eb + "a</FONT><P>Bad parm" + ec + ed);System.exit(0);}
 ix=ck.length();if(ix<7){System.out.println(eb + "b</FONT><P>Bad parm" + ec + ed);System.exit(0);}
 String usertype=ck.substring(2,3);
 String userfile=ck.substring(6);
 KeyPairGenerator kpg=KeyPairGenerator.getInstance("DSA");
 kpg.initialize(1024);
 KeyPair kp=kpg.generateKeyPair();
 byte[] buf=new byte[2048];
 FileOutputStream prvfile=new FileOutputStream(userfile + ".prv");
 ObjectOutputStream prv=new ObjectOutputStream(prvfile);
 prv.writeObject(kp.getPrivate());
 prv.flush();prv.close();
 FileOutputStream pubfile=new FileOutputStream(userfile + ".pub");
 ObjectOutputStream pub=new ObjectOutputStream(pubfile);
 pub.writeObject(kp.getPublic());
 pub.flush();pub.close();
 loc("ibex48.ibx?t=" + usertype);}

catch(Exception e){System.out.println(ea + eb + "z</FONT><P>" + e + ec + ed);}
}

private static void loc(String location) {
	System.out.print("Status: 302 Moved Temporarily\r\nLocation: " + location + "\r\nContent-type: text/html\r\n");
	System.out.print("\r\n");
	System.exit(0);
}

}