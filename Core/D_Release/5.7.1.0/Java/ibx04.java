import WebSite.Servlet.*;
import java.security.*;
import java.io.*;
public class ibx04 extends Servlet implements Serializable {public void run() throws Throwable{

String ck=Server.getVariable("HTTP_Cookie");
if(ck==null){Response.redirect("ibex00.ibx?r=ibx04&t=C");}
int ix=ck.length();if(ix<7){Response.redirect("ibex00.ibx?r=ibx04&t=C");}
String cka=ck.substring(5,6);
if(!cka.equals("u")){Response.redirect("ibex00.ibx?r=ibx04&t=C");}

String ea="<HTML><HEAD><TITLE>Ibex Digital Signature</TITLE></HEAD><BODY BGCOLOR=FFFFFF>\n";
String eb="\n<B><FONT COLOR=RED>Ibex edit check 4j";
String ec="\n<FORM METHOD=POST ACTION=dummy.ibx>";
String ed="\n<INPUT TYPE=BUTTON VALUE=Back ONCLICK=window.history.go(-1)></FORM></BODY></HTML>";
String er="<BR><FONT COLOR=RED>";

try
{String root=null;String user=null;String ibex=null;String site=null;
 String trxdate=null;String sysdate=null;String nxt=null;
 String ln;String lntype;String lntext;byte[] buf;
 ck=Request.getQueryString();
 if(ck==null){Response.println(ea + eb + "a</FONT><P>Bad parm" + ec + ed);return;}
 ix=ck.length();if(ix<3){Response.println(ea + eb + "b</FONT><P>Bad parm" + ec + ed);return;}
 String infile=ck.substring(2);
 File infl=new File(infile);
 if(!infl.exists()){Response.println(ea + eb + "c</FONT><P>Bad parm" + ec + ed);return;}

 int read=1;
 FileReader inf=new FileReader(infl);
 LineNumberReader inlnr=new LineNumberReader(inf);
 while(read>0)
  {ln=inlnr.readLine();
   ix=ln.length();if(ix<2){continue;}
   lntype=ln.substring(0,1);lntext=ln.substring(1);
   if(lntype.equals("e")){read=0;}
   if(lntype.equals("r")){root=lntext;}
   if(lntype.equals("s")){site=lntext;}
   if(lntype.equals("u")){user=lntext;}
   if(lntype.equals("i")){ibex=lntext;}
   if(lntype.equals("t")){sysdate=lntext;trxdate=sysdate.substring(0,12);}
   if(lntype.equals("n")){nxt=lntext;}}
 inf.close();
 infl.delete();

 String ibexyr=ibex.substring(0,4);
 String ibexmo=ibex.substring(4,6);
 String signame=root + "sign\\" + ibexyr + "\\" + ibexmo + "\\" + ibex + trxdate + ".sig";
 String prvname=root + "sign\\" + user + ".prv";
 String pubname=root + "sign\\" + user + ".pub";
 String medname=root + "\\inc\\" + site + "\\nct\\" + ibexyr + "\\" + ibexmo + "\\" + ibex + ".txt";
 String uk=null;

 MessageDigest md=MessageDigest.getInstance("SHA-1");
 File fl=new File(medname);
 int eof=(int)fl.length();int bof=0;
 FileReader med=new FileReader(fl);
 LineNumberReader lnr=new LineNumberReader(med);
 while(bof<eof)
  {ck=lnr.readLine();
   ix=ck.length();bof+=ix+2;
   ix=ck.indexOf(":",15);if(ix<0 || ix>20){ix=ck.indexOf("|",15);}if(ix<0){continue;}
   uk=ck.substring(15,ix);
   if(uk.equals(user))
    {md.update(ck.getBytes());}}
 med.close();
 md.digest();String digest=md.toString();
 FileOutputStream outfile=new FileOutputStream(medname,true);
 uk=digest.substring(42,82);
 ck=sysdate + ":" + user + "|6|ADMIN|DIGITAL SIGNATURE|" + uk + "\r\n";
 buf=ck.getBytes();outfile.write(buf,0,ck.length());
 outfile.close();

 FileInputStream pubfile=new FileInputStream(pubname);
 ObjectInputStream pub=new ObjectInputStream(pubfile);
 Object o=pub.readObject();
 PublicKey pubkey=(PublicKey)o;

 FileInputStream prvfile=new FileInputStream(prvname);
 ObjectInputStream prv=new ObjectInputStream(prvfile);
 o=prv.readObject();
 PrivateKey pk=(PrivateKey)o;
 Signature sg=Signature.getInstance("DSA");
 sg.initSign(pk);
 buf=digest.getBytes();
 sg.update(buf);
 FileOutputStream sigfile=new FileOutputStream(signame);
 ObjectOutputStream sig=new ObjectOutputStream(sigfile);
 sig.writeObject(digest);
 sig.writeObject(sg.sign());
 sig.flush();sig.close();
 Response.redirect(nxt);}

catch(Exception e){Response.println(ea + eb + "z</FONT><P>" + e + ec + ed);}}}
