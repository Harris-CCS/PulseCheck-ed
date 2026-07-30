import java.applet.Applet;
import java.awt.*;
import java.awt.event.*;
import java.io.*;
import java.net.*;
import java.util.*;

public class app02 extends Applet implements Runnable, ActionListener {
String CODEBASE;
String IP;
TextArea out;
Socket S=null;
InputStream is=null;
Thread t;
TextField Bfilter; TextField Sfilter;
public void init() {
	CODEBASE = getCodeBase().toString().substring(7); int Cl = CODEBASE.length();
	IP = CODEBASE.substring(0,Cl-1);
	out = new TextArea(10,50);
	setBackground(new Color(255,255,255));
	//GridBagLayout lo = new GridBagLayout();
		//GridBagConstraints outC = new GridBagConstraints();
		//outC.gridx=0; outC.gridy=0; outC.fill = outC.HORIZONTAL;
	//lo.setConstraints(out,outC);
	setLayout(new FlowLayout(FlowLayout.LEFT,3,3));
	add(out);

	Button BStart = new Button("Start");
	Button BStop = new Button("Stop");
	BStart.addActionListener(this);
	BStop.addActionListener(this);
	Button BClear = new Button("Clear");
	BClear.addActionListener(this);
	Bfilter = new TextField(5);
	Sfilter = new TextField(3);
	Label bf = new Label("Badge Filter");
	Label sf = new Label("Sensor Filter");
		//GridBagConstraints BstartC = new GridBagConstraints();
		//BstartC.gridx=0; BstartC.gridy=0; BstartC.fill = BstartC.HORIZONTAL;
	
	//setLayout(new FlowLayout(FlowLayout.CENTER,5,5));
	add(BStart); add(BStop); add(BClear); 
	add(bf); add(Bfilter);  add(sf); add(Sfilter);
}

public void start() {
boolean connect=true;
try{
  S = new Socket(IP, 2500);
  is = S.getInputStream();
}
catch(UnknownHostException e) {connect=false; out.append("Unknown Host, can't connect\n"); return; }
catch(IOException e) {connect=false; out.append("IO Exception, can't connect\n"); return; }
out.append("Connected to " + IP + "\n"); repaint();
t = new Thread(this);
t.start();
}

public void run() {
int i=0; String d3=""; String d4=""; int j; int d=0; int k=0; int messcount=0;
out.append("Running...\n");
String ret="";
while(S != null){
	try{
		while(is.available() == 0) {out.append("Waiting for data\n"); out.repaint(); try { Thread.sleep(3000); } catch(InterruptedException e){break; } }
	}
	catch(IOException e) {out.append("IO Exception, read fail\n"); return; }
	d4="";
	for(i=0; i<50; i++) { 
	  try{ 
	  d = is.read();
	  char d2[] = {(char)d};
	  d3 = new String(d2);
	  d4 =d4 + d3;
	  if(d==13){ break; }
	  if(is.available() == 0) { break; }
	  }
	  catch(IOException e) {out.append("IO Exception, read fail\n"); return; }
	}
messcount++;	
ret = parseVersus(d4,Bfilter.getText(),Sfilter.getText());
if(ret.length()>0){ out.append(messcount+" "+ret+"\n"); out.repaint(); }
try { Thread.sleep(2000); } catch(InterruptedException e){break; }
}

}

public void paint(Graphics g) {
	g.drawString("Badge Filter",100,30);
}

public void stop() { closeSocket(); out.append("Stopped.\n"); }
public void destroy() { closeSocket(); }
public void update(Graphics g) { paint(g);}
private void closeSocket(){ try{ if(S != null){ S.close();} } catch(IOException e) { } }
  private String parseVersus(String bytes, String badgefilter, String sensorfilter) {
	if(bytes.startsWith("LiveBadges") == false){ return(bytes); }
	char c[] = { (char)187 };
	String ele[] = new String[5];
	String title[] = { "0:","Badge:","Event:","Coll:", "Sensor:" };
	String delim = new String(c);
	StringTokenizer st = new StringTokenizer(bytes,delim);
	StringBuffer ret = new StringBuffer("");
	int gloop=0;
	for(gloop=0;gloop<5;gloop++){ ele[gloop] = st.nextToken(); }
	int eb = (int)ele[2].charAt(3); Integer event_byte = new Integer(eb); 
	String e = event_byte.toBinaryString(eb);
	//boolean button_pressed = ( ( Integer.parseInt(e.substring(0,1)) + Integer.parseInt(e.substring(1,2)) ) > 0 ) ? true : false;
	boolean button_pressed = ( ( e.substring(3,4)).compareTo("1") == 0 ) ? true : false;
	boolean low_battery = false;
	//boolean low_battery = (e.substring(2,3).compareTo("1") == 0) ? true : false;
	//boolean button_pressed=false; boolean low_battery=false;
	ele[2] = "location";
	if(button_pressed){ ele[2] = ele[2]+ ",button"; }
	if(low_battery){ ele[2] = ele[2] + ",low battery"; }
	for(gloop=1;gloop<5;gloop++){
		if(badgefilter.length() > 0){ 
			if(ele[1].compareTo(badgefilter)==0) {
			  ret.append(" "+title[gloop]+ele[gloop]);
			}
		} else if(sensorfilter.length() > 0){
			if(ele[4].compareTo(sensorfilter)==0){
			  ret.append(" "+title[gloop]+ele[gloop]);
			}
		} else {
			ret.append(" "+title[gloop]+ele[gloop]); 
		}
	}
	return(ret.toString());
  }
  private String StringReverse(String in) {
	  char C[]= new char[in.length()];
	  in.getChars(0,in.length(),C,0);
	  int i = C.length - 1;
	  String ret="";
	  for(;i>0;i--){ ret = ret + C[i] + ""; }
	  return(ret);
  }  
  public void actionPerformed(ActionEvent ae) {
	   String but = ae.getActionCommand();
	   if(but.compareTo("Start") == 0) {
			this.start();
	   } else if(but.compareTo("Stop") == 0) {
			this.stop();
	   } else if(but.compareTo("Clear") == 0) {
			out.setText("");
	   }
	}


}