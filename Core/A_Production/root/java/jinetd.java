import java.net.*;
import java.io.*;
import java.lang.*;

public class jinetd
{
	public static void main(String[] args) {
	int port=0; long count=0; boolean debug=false;
	if(args.length >= 3){ port = Integer.parseInt(args[0]); } else { System.err.println("Usage: jinetd [port] [program to launch] [argument]"); System.exit(0);}
	if(args.length > 3){ debug=true; }
	try {
	ServerSocket server = new ServerSocket(port,50);			
	if(debug){ System.err.println("Listening for connections on port " + port); }
		while(true){
		  count++;
		  try { 		
		  Socket connection = server.accept();	
		  if(debug){System.out.println("Connection "+ count + " from " + connection);}
		  Thread conn = new socketThread(connection, count, args[1], args[2],debug);
		  conn.start();
		  }
		  catch (IOException e) { }
		}
	}
	catch (IOException e) { }
	}
}


class socketThread extends Thread {
	private int Snum; private Socket con=null; private String perl=null; private String script; private String eerr="";
	private boolean debug=false;
	public socketThread(Socket conn, int num, String p, String s, boolean deb) { this.con = conn; this.Snum=num; this.perl=p; this.script=s; this.debug=deb;}
	public void run() {
	try {
		OutputStream os = con.getOutputStream(); 
		InputStream is = con.getInputStream();
	   int d; 
		Runtime r = Runtime.getRuntime();
		Process p = r.exec(perl + " " + script);
		OutputStream eos;
		InputStream eis = p.getInputStream();
		InputStream err = p.getErrorStream();
		while(process_done(p) == false) {
			eos =  p.getOutputStream();
			if(is.available() > 0) {
				while( (d = is.read()) != -1 ){ eos.write((byte)d); if(is.available() == 0) { break; } }
			}
			eos.close();
			if(eis.available() > 0) {
				while( (d= eis.read()) != -1 ) { if(debug){System.out.print((char)d);} os.write((byte)d); if(eis.available() == 0){ break; } }	
			}
			if(err.available() > 0) {while( (d= err.read()) != -1 ) { eerr = eerr + (char)d; } break; }
			Thread.yield();
		}
	}
	catch(IOException e){ }
	try { if(con != null){ con.close(); } }
	catch (IOException e) { }
	finally { if(debug){System.err.println("Thread "+ Snum +" died");} if(eerr.length()>0){ System.err.print("External process error: " + eerr);} }
	}
	private boolean process_done(Process p) {
		try {
			int rv = p.exitValue();
			return(true);
		}
		catch (IllegalThreadStateException e){ return(false); }
	}
}