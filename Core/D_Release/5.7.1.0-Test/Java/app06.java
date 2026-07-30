import java.awt.*;
import java.applet.*;
import java.net.*;
import java.io.*;

import java.util.Vector;

public class app06 extends Applet{
    Vector lines = new Vector();


    public void init() {
	    //String signData = "";
		setBackground(Color.white);
		setForeground(Color.black);
    	String ibex = getParameter("ibex");
    	String docu = getParameter("docu");
    	String signData = getParameter("vectors");

	/*	String fullURL = "http://10.2.2.26/ibex1h.ibx?d=" + docu + "&p=" + ibex;

	    URLConnection conn = null;
	    OutputStream theControl = null;
	    InputStream theData = null;

	    URL u = null;

		    	   	//lines.addElement(new Rectangle(0, 0, 300, 100));

	    try {
	      u = new URL(fullURL);
	      conn = u.openConnection();
	      conn.setDoOutput(true);
	      theControl = conn.getOutputStream();
	    }
	    catch (Exception e) {
	      System.err.println("Trouble with URL " + fullURL + " " + e);
	      System.exit(1);
	    }

	    try {
	      BufferedWriter out = new BufferedWriter(
	                             new OutputStreamWriter(theControl));
	      String encoded = null;
	      encoded = URLEncoder.encode("x");
	      out.write(encoded + "\n");
	      out.close();

	      theData = conn.getInputStream();

	      String contentType = conn.getContentType();
	      if (contentType.toLowerCase().startsWith("text")) {
	        BufferedReader in = new BufferedReader(
	                              new InputStreamReader(theData));
	        String line;
	        while ((line = in.readLine()) != null) {
		        signData = signData + line;
	          	System.out.println(line);
	        }      }
	      else {
	        System.out.println("This program only handles text responses");
	        System.out.println("I got " + contentType);
	      }

	    }
	    catch (IOException e) {
	      System.err.println("Trouble with IO" + e);
	      System.exit(2);
	    }

*/

	    int spot = 0;
	    int lup=0;
	    int lup2=0;
	    int[] cordArray;
	    cordArray = new int[30000];
	    String cord = "";
	    while(signData.indexOf("-") >= 0){

		    spot = signData.indexOf("-");
		    cord = signData.substring(0,spot);
		    signData=signData.substring(spot+1);
		    cordArray[lup]=Integer.parseInt(cord);
		    lup=lup+1;
	    }
	    while(lup2<=lup){
	        lines.addElement(new Rectangle(cordArray[lup2], cordArray[lup2+1], cordArray[lup2+2], cordArray[lup2+3]));
			lup2=lup2+4;}



    }



    public static void main(String args[]) {
	Frame f = new Frame("app06");
	app06 Sign = new app06();
	Sign.init();
	Sign.start();

	f.add("North", Sign);
	f.setSize(300, 100);
	f.show();
    }

    public void paint(Graphics g) {
		int np = lines.size();

		/* draw the current lines */
		g.setColor(getForeground());
		g.setPaintMode();
		for (int i=0; i < np; i++) {
	    	Rectangle p = (Rectangle)lines.elementAt(i);
	    	if (p.width != -1) {
				g.drawLine(p.x, p.y, p.width, p.height);
	    	} else {
				g.drawLine(p.x, p.y, p.x, p.y);
	    	}
		}
    }
}




