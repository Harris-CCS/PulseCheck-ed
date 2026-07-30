import WebSite.Servlet.*;
import java.security.*;
import java.io.*;
public class ibx05 extends Servlet implements Serializable {public void run() throws Throwable{

String ck=Server.getVariable("HTTP_Cookie");
if(ck==null){Response.redirect("ibex00.ibx?r=ibx05&t=C");}
int ix=ck.length();if(ix<7){Response.redirect("ibex00.ibx?r=ibx05&t=C");}
String cka=ck.substring(5,6);
if(!cka.equals("u")){Response.redirect("ibex00.ibx?r=ibx05&t=C");}

String ha="<HTML><HEAD><TITLE>Ibex Verify Digital Signature</TITLE>";
String hb="\n<STYLE>BODY{font-family:sans-serif;font-size:13;background-color:White;}</STYLE></HEAD>";
String eb="\n<B><FONT COLOR=RED>Ibex edit check 5j";
String ec="\n<FORM METHOD=POST ACTION=dummy.ibx>";
String ed="\n<INPUT TYPE=BUTTON VALUE=Back ONCLICK=window.history.go(-1)></FORM></BODY></HTML>";
String er="<BR><FONT COLOR=RED>";

try
{ck=Request.getQueryString();
 if(ck==null){Response.println(ha + hb + eb + "a</FONT><P>Bad parm" + ec + ed);return;}
 ix=ck.length();if(ix<3){Response.println(ha + hb + eb + "b</FONT><P>Bad parm" + ec + ed);return;}
 String infile=ck.substring(2);
 File infl=new File(infile);
 if(!infl.exists()){Response.println(ha + hb + eb + "c</FONT><P>Bad parm" + ec + ed);return;}

 Signature sg=Signature.getInstance("DSA");
 MessageDigest md=MessageDigest.getInstance("SHA-1");
 String marker=null;String root=null;String site=null;String user=null;String hash=null;String dayte=null;
 String oldmd;String newmd;String ln;String lntype;String lntext;String cxt="<BR>";
 String ibex=null;String ibexyr=null;String ibexmo=null;String uk=null;String nxt=null;
 int eof;int bof;File fl;Object o;byte[] buf;FileReader med;

 int read=1;
 FileReader inf=new FileReader(infl);
 LineNumberReader inlnr=new LineNumberReader(inf);
 while(read>0)
  {ln=inlnr.readLine();
   ix=ln.length();if(ix<2){continue;}
   lntype=ln.substring(0,1);lntext=ln.substring(1);
   if(lntype.equals("n")){nxt=lntext;}
   if(lntype.equals("r")){root=lntext;}
   if(lntype.equals("s")){site=lntext;}
   if(lntype.equals("i")){ibex=lntext;ibexyr=ibex.substring(0,4);ibexmo=ibex.substring(4,6);}
   if(lntype.equals("<")){cxt=cxt + ln;}
   if(lntype.equals("e")){read=0;}
   if(lntype.equals("u"))
    {user=lntext;
     ck=root + "sign\\" + user + ".pub";
     fl=new File(ck);
     if(!fl.exists()){cxt=cxt + er + "Public key not found.</FONT>";continue;}
     FileInputStream pubfile=new FileInputStream(ck);
     ObjectInputStream pub=new ObjectInputStream(pubfile);
     o=pub.readObject();
     PublicKey pubkey=(PublicKey)o;
     sg.initVerify(pubkey);}
   if(lntype.equals("d"))
    {dayte=lntext;
     ck=root + "sign\\" + ibexyr + "\\" + ibexmo + "\\" + ibex + dayte + ".sig";
     fl=new File(ck);
     if(!fl.exists()){cxt=cxt + er + "Signature file not found, signer not authenticated.</FONT>";continue;}
     FileInputStream sigfile=new FileInputStream(ck);
     ObjectInputStream sig=new ObjectInputStream(sigfile);
     o=sig.readObject();ck=(String)o;
     o=sig.readObject();buf=(byte[])o;
     sg.update(ck.getBytes());
     if(sg.verify(buf)){cxt=cxt + "<BR>Signature verified with public key, signer authenticated.";}
		   else{cxt=cxt + er + "Signature not verified, signer not authenticated.</FONT>";}}
   if(lntype.equals("h"))
    {oldmd=lntext;newmd=null;
     ck=root + "\\inc\\" + site + "\\nct\\" + ibexyr + "\\" + ibexmo + "\\" + ibex + ".txt";
     fl=new File(ck);
     if(!fl.exists()){cxt=cxt + er + "Chart not found.</FONT>";continue;}
     eof=(int)fl.length();bof=0;
     med=new FileReader(fl);
     LineNumberReader lnr=new LineNumberReader(med);
     while(bof<eof)
      {ck=lnr.readLine();
       ix=ck.length();bof+=ix+2;
       ix=ck.indexOf(":",15);if(ix<0 || ix>20){ix=ck.indexOf("|",15);}if(ix<0){continue;}
       uk=ck.substring(15,ix);
       if(uk.equals(user))
	{ix=ck.indexOf(oldmd,0);
         if(ix<0){md.update(ck.getBytes());}
	     else{md.digest();newmd=md.toString();break;}}}
     med.close();
     if(newmd.equals(null)){cxt=cxt + er + "Signature not found.</FONT>";continue;}
     ck=newmd.substring(42,82);
     if(oldmd.equals(ck)){cxt=cxt + "<BR>Data verified with message digest, record not changed.";}
		     else{cxt=cxt + er + "Data not verified with message digest, record changed.</FONT>";}}}
 inf.close();
 infl.delete();
 ck=root + "\\temp\\" + ibex + "verify.txt";
 FileOutputStream outf=new FileOutputStream(ck);
 buf=cxt.getBytes();outf.write(buf,0,cxt.length());
 outf.close();
 Response.redirect(nxt);}

catch(Exception e){Response.println(ha + hb + eb + "z</FONT><P>" + e + ec + ed);}}}
