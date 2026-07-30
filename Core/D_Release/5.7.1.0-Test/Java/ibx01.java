import WebSite.Servlet.*;
import java.security.*;
import java.io.*;
public class ibx01 extends Servlet implements Serializable {public void run() throws Throwable{

String ck=Server.getVariable("HTTP_Cookie");
if(ck==null){Response.redirect("index.ibx");}
int ix=ck.length();if(ix<7){Response.redirect("index.ibx");}
String cka=ck.substring(5,6);
if(!cka.equals("u")){Response.redirect("index.ibx");}

String ea="<HTML><HEAD><TITLE>Ibex DSA Keys</TITLE></HEAD><BODY BGCOLOR=FFFFFF>";
String eb="\n<B><FONT COLOR=RED>Ibex edit check 1j";
String ec="\n<FORM METHOD=POST ACTION=dummy.ibx>";
String ed="\n<INPUT TYPE=BUTTON VALUE=Back ONCLICK=window.history.go(-1)></FORM></BODY></HTML>";

try
{ck=Request.getQueryString();
 if(ck==null){Response.println(ea + eb + "a</FONT><P>Bad parm" + ec + ed);return;}
 ix=ck.length();if(ix<7){Response.println(eb + "b</FONT><P>Bad parm" + ec + ed);return;}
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
 Response.redirect("ibex48.ibx?t=" + usertype);}

catch(Exception e){Response.println(ea + eb + "z</FONT><P>" + e + ec + ed);}}}
