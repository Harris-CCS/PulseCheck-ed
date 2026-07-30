import java.io.*;
import java.net.*;
import java.util.*;
import java.lang.System.*;

class webLoad {
  public static void main(String args[]) {
    int i; int totthreads = 5; int debug = 0; int cpt=5; int j; int iter=1;
    if(args.length < 2) { System.err.println("Usage: loadWeb server_ip IBEX_user [num threads] [conn per thread] [debug level]"); System.exit(1); }
    if(args.length > 2) { totthreads = Integer.parseInt(args[2]); }
    if(args.length > 3) {  cpt = Integer.parseInt(args[3]); }
    if(args.length > 4) { debug = Integer.parseInt(args[4]); }
   // if(args.length > 5) { iter = Integer.parseInt(args[5]); }
    try {
       System.out.println("th tot preq pst greq get toti");  
     // for(j=0;j<iter;j++) {
      for(i=0;i<totthreads;i++) {
          webT wt = new webT();
          wt.setThread(i); wt.setIp(args[0]); wt.setUser(args[1]); wt.setDebug(debug); wt.setCPT(cpt);
          wt.start();
          Thread.sleep(500);
       }
    //   }
    }
  catch (InterruptedException e) { System.err.println("Exception:  " + e); }
  }
}


class webT extends Thread {
  int tNum; String tIp; String tUser; int tDebug; int maxget;
  public void setThread(int threadNum) { tNum=threadNum; }
  public void setIp(String ip) { tIp=ip; }
  public void setUser(String user) { tUser=user; }
  public void setDebug(int d) { tDebug=d; }
  public void setCPT(int num) { maxget=num; }
  public void run() {
  int limitibex = 500;
  int port = 80;
  try {
     if(tDebug > 0) { System.err.println("    POST Connect "+tNum); }
     long Stime = java.lang.System.currentTimeMillis(); 
     long GPtime=0; long GPEtime=0; long GGtime=0; long GGEtime=0; long Etime=0;
     Socket S = new Socket(tIp, port);
     BufferedReader dis = new BufferedReader ( new InputStreamReader (S.getInputStream()) );
     OutputStream os = S.getOutputStream();
     DataOutputStream dos = new DataOutputStream(os);
     String  postc = new String("fname=&fnameck=s&fnamerp=on&lname=&lnameck=s&lnamerp=on&gender=&genderrp=on&admitday=&admitdayrp=on&exitcode=&exitcoderp=on&complaint=&complaintck=s&complaintrp=on&admitarea=&admitareack=s&admitarearp=on&admitroom=&admitroomck=s&admitroomrp=on&age=&ageunits=D&ageck=e&agerp=on&acuity=&acuityck=e&acuityrp=on&loshrs=&loshrsck=e&losrp=on&resident=&residentrp=on&doctor=&doctorrp=on&primarynurse=&primarynurserp=on&adfrommm=02&adfromdd=16&adfromyy=2000&adfromhh=2100&adthrumm=02&adthrudd=17&adthruyy=2001&adthruhh=2200&ibexrp=on");
     String post = "POST /rep02.ibx HTTP/1.0\nContent-Type: application/x-www-form-urlencoded\nContent-Length: 526\nHostname: test.ibex-systems.com\nUser-Agent: Mozilla/4.0 (compatible; MSIE 5.01; Windows NT 5.0)\nCookie: ibex=uxxxxxxxxxxxxxxxx" + tUser + "\n\n";
     int s;
     dos.writeBytes(post+postc+"\n");
     int i=0; int tCount=0; String s2=null;
     String allibex[] = new String[limitibex]; int alli=0;
    while( (s2 = dis.readLine()) != null) {
	tCount++;
	if(tCount == 1) { GPtime = java.lang.System.currentTimeMillis();} 
         if(tDebug > 1) { System.err.println(s2); }
        StringTokenizer st = new StringTokenizer(s2, "=");
        while(st.hasMoreTokens()){ 
	String aibex = st.nextToken(); 
//	if(aibex.length() >13 && alli < limitibex && (aibex.startsWith("200") || aibex.startsWith("199")) ) { allibex[alli] = aibex.substring(0,14); alli++; } 
	if(aibex.length() >13 && alli < limitibex && aibex.startsWith("200") ) { allibex[alli] = aibex.substring(0,14); alli++; } 
//	if(aibex.length() >13 && alli < limitibex) { allibex[alli] = aibex.substring(0,14); alli++; } 
		}
     }
     if(tDebug > 0) { System.err.println("    POST Close "+tNum); }
     S.close();
     GPEtime = java.lang.System.currentTimeMillis();
     myRandom generator = new myRandom();
     long tS=0;
     long tE=0;
     long tF=0;
     int totavg=maxget; long tS2=0; long tF2=0; int slm=0;
     S=null; InputStream is=null; BufferedInputStream dis2=null;
     for(i=0;i<maxget;i++) { 
        sleep(3000);
        S=null; is=null; dis2=null; os=null; dos=null;
        slm += 3000;
        int max = alli;
        int r = generator.nextInt(max);
        if(allibex[r] == null) { totavg--; continue; }
        tS = java.lang.System.currentTimeMillis();
        if(tDebug > 0) { System.err.println("    GET Connect "+tNum+" "+allibex[r]); }
        S = new Socket(tIp, port);
        is = S.getInputStream();
        dis2 = new BufferedInputStream(is);
        os = S.getOutputStream();
        dos = new DataOutputStream(os);
        String get = "GET /ibex21.ibx?t=d&p="+allibex[r]+" HTTP/1.1\nCookie: ibex=uxxxxxxxxxxxxxxxx" + tUser + "\n";
		if(tDebug > 2) { System.err.print("GET: " + get + "\n"); }
		dos.writeBytes(get+"\n");
        tCount=0;
        while((s = dis2.read()) != -1) { tCount++; if(tCount == 1) { tE = java.lang.System.currentTimeMillis(); tS2 += tE-tS; } if(tDebug > 2) { System.err.print((char)s);} }
        S.close();
        tF = java.lang.System.currentTimeMillis(); tF2 += tF-tE;
        if(tDebug > 0) { System.err.println("    GET Close "+tNum); }
     }
     Etime = java.lang.System.currentTimeMillis();
     long totTime = (Etime-Stime) - slm; long postreqTime = GPtime-Stime; long postTime = GPEtime - GPtime; 
           long avgreqgetTime = tS2 / totavg; long avggetTime = tF2 / totavg;
     System.out.println(tNum + " " + totTime + " " + postreqTime + " " + postTime + " " + avgreqgetTime + " " + avggetTime + " " + alli);
  }
  catch (Exception e) { System.err.println("Exception:  " + e);}
  }
}


class myRandom extends Random {
 public int nextInt(int n) {
     if(n==0){n=1;}
     if (n<=0)
		throw new IllegalArgumentException("n must be positive");

     if ((n & -n) == n)  // i.e., n is a power of 2
         return (int)((n * (long)next(31)) >> 31);

     int bits, val;
     do {
         bits = next(31);
         val = bits % n;
     } while(bits - val + (n-1) < 0);
     return val;
 }
}