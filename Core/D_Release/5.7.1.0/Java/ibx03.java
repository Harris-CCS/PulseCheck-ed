import WebSite.Servlet.*;
import java.security.*;
import java.io.*;
public class ibx03 extends Servlet implements Serializable {public void run() throws Throwable{

String ck=Server.getVariable("HTTP_Cookie");
if(ck==null){Response.redirect("index.ibx");}
int ix=ck.length();if(ix<7){Response.redirect("index.ibx");}
String cka=ck.substring(5,6);
if(!cka.equals("u")){Response.redirect("index.ibx");}

String eb="\n<B><FONT COLOR=RED>Ibex edit check 3j";
String ec="\n<FORM METHOD=POST ACTION=dummy.ibx>";
String ed="\n<INPUT TYPE=BUTTON VALUE=Back ONCLICK=window.history.go(-1)></FORM></BODY></HTML>";
String er="<BR><FONT COLOR=RED>";
Response.println("<HTML><HEAD><TITLE>Ibex Verify Digital Signature</TITLE></HEAD>");
Response.println("<BODY BGCOLOR=FFFFFF LINK=000000 ALINK=000000 VLINK=000000>");

try
{ck=Request.getQueryString();
 if(ck==null){Response.println(eb + "a</FONT><P>Bad parm" + ec + ed);return;}
 ix=ck.length();if(ix<3){Response.println(eb + "b</FONT><P>Bad parm" + ec + ed);return;}
 String infile=ck.substring(2);
 File infl=new File(infile);
 if(!infl.exists()){Response.println(eb + "c</FONT><P>Bad parm" + ec + ed);return;}

 Signature sg=Signature.getInstance("DSA");
 MessageDigest md=MessageDigest.getInstance("SHA-1");
 String marker=null;String dn=null;
 String oldmd;String newmd;String ln;String lntype;String lntext;
 int eof;int bof;File fl;Object o;byte[] buf;FileReader med;

 int read=1;
 FileReader inf=new FileReader(infl);
 LineNumberReader inlnr=new LineNumberReader(inf);
 while(read>0)
  {ln=inlnr.readLine();
   ix=ln.length();if(ix<2){continue;}
   lntype=ln.substring(0,1);lntext=ln.substring(1);
   if(lntype.equals("e")){read=0;}
   if(lntype.equals("<")){Response.println(ln);}
   if(lntype.equals("t")){dn=lntext;}
   if(lntype.equals("f")){marker=lntext;}
   if(lntype.equals("p"))
    {fl=new File(lntext);
     if(!fl.exists()){Response.println(er + "Public key not found.</FONT>");continue;}
     FileInputStream pubfile=new FileInputStream(lntext);
     ObjectInputStream pub=new ObjectInputStream(pubfile);
     o=pub.readObject();
     PublicKey pubkey=(PublicKey)o;
     sg.initVerify(pubkey);}
   if(lntype.equals("s"))
    {fl=new File(lntext);
     if(!fl.exists()){Response.println(er + "Signature file not found.</FONT>");continue;}
     FileInputStream sigfile=new FileInputStream(lntext);
     ObjectInputStream sig=new ObjectInputStream(sigfile);
     o=sig.readObject();ck=(String)o;
     o=sig.readObject();buf=(byte[])o;
     sg.update(ck.getBytes());
     if(sg.verify(buf)){Response.println("<BR>Signature verified with public key, signer authenticated.");}
		   else{Response.println(er + "Signature not verified, signer not authenticated.</FONT>");}}
   if(lntype.equals("m"))
    {oldmd=null;newmd=null;
     fl=new File(lntext);
     if(!fl.exists()){Response.println(er + dn + " not found.</FONT>");continue;}
     eof=(int)fl.length();bof=0;
     med=new FileReader(fl);
     LineNumberReader lnr=new LineNumberReader(med);
     while(bof<eof)
      {ck=lnr.readLine();
       ix=ck.length();bof+=ix+2;
       if(ix>21){cka=ck.substring(0,20);
		 if(cka.equals(marker))
		  {md.digest();newmd=md.toString();oldmd=ck.substring(21) + "\r\n";}}
       if(newmd.equals(null)){md.update(ck.getBytes());}}
     med.close();
     if(oldmd.equals(null)){Response.println(er + "Signature not found in " + dn + ".</FONT>");continue;}
     if(oldmd.equals(newmd)){Response.println("<BR>Data verified with message digest, " + dn + " not changed.");}
			else{Response.println(er + "Data not verified with message digest, " + dn + " changed.</FONT>");}}}
 inf.close();
 infl.delete();

 Response.println("</B></FONT><P><CENTER>\n<FORM METHOD=POST ACTION=ibex22.ibx>");
 Response.println("<INPUT TYPE=BUTTON VALUE=\" Back \" ONCLICK=window.history.go(-1)>");
 Response.println("<INPUT TYPE=SUBMIT VALUE=\" My Patients \" NAME=mainibex33.ibx>");
 Response.println("<INPUT TYPE=SUBMIT VALUE=\" Main \" NAME=mainindex.ibx></FORM></CENTER></BODY></HTML>");
 return;}

catch(Exception e){Response.println(eb + "z</FONT><P>" + e + ec + ed);}}}
