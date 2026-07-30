import java.awt.event.*;
import java.awt.*;
import java.applet.*;
import java.net.*;
import java.io.*;
import java.util.Vector;

public class app03 extends Applet implements MouseListener, MouseMotionListener, ActionListener {
	Button b;
	Button b2;
	Label label;    
	String ibex;
    String docu;
    String fname;
    String signer;
    String cm;
    String signTag;
    String fullURL;
    String signData;
	String host;
	String protocol;

    private static final long serialVersionUID = 1L;

    public static int px;
    public static int py;
    int	   	mode = 1;
    int		startAngle = 0;
    int		endAngle = 45;
    int 	lup;
    int 	lup2;
    int 	windowW = 300;
    int		windowH	= 100;
    boolean	filled = false;
    Font	font;
    Vector<Rectangle> lines = new Vector<Rectangle>();
    Vector<Rectangle> lines2 = new Vector<Rectangle>();
    int x1,y1;
    int x2,y2;
	
	public void init() {
		setBackground(Color.white);
		setForeground(Color.black);
		addMouseMotionListener(this);
		addMouseListener(this);
		setLayout(null);
		b = new Button("Sign");
        b.setBounds(157, 175, 40, 25);
      	b2 = new Button("Clear");
        b2.setBounds(202, 175, 40, 25);
        add(b2);
        add(b);
		b.addActionListener(this);
		b2.addActionListener(this);
		
	    ibex = getParameter("ibex");
	    docu = getParameter("docu");
	    fname = getParameter("fname");
	    cm = getParameter("cm");
	    signTag = getParameter("signtag");    	
	    signData = getParameter("vectors");
	    host = getParameter("url");
	    protocol = getParameter("proto");
	    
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
	        lines2.addElement(new Rectangle(cordArray[lup2], cordArray[lup2+1], cordArray[lup2+2], cordArray[lup2+3]));
			lup2=lup2+4;
		}


	    fullURL = protocol + "//" + host + "/ibex4l.ibx";
	}

	public void paint(Graphics g) {
       	DrawLines(lines2);
	}

    public void mouseDragged(MouseEvent e) {	
        if (e.getX() < 1 || e.getX() > 399 || e.getY() < 1 || e.getY() > 199){return;}
	    e.consume();
	   	Graphics g = getGraphics();
        lines.addElement(new Rectangle(e.getX(), e.getY(), px, py));
        x1 = e.getX();
        y1 = e.getY();
        px = e.getX();
        py = e.getY();
		int np = lines.size();
    	Rectangle p = lines.elementAt(np-1);
		g.drawLine(p.x, p.y, p.width, p.height);
		
	}
	
	public void DrawLines(Vector<Rectangle> vector){
		Rectangle p;
		int lup;
		int np = vector.size();	   	
		Graphics g = getGraphics();
		for(lup=0;lup<np;lup++){
    		p = vector.elementAt(lup);
			g.drawLine(p.x, p.y, p.width, p.height);
		}
	}
	
	
   	public void mouseMoved(MouseEvent e) {
    }

    public void mousePressed(MouseEvent e) {
    	px = e.getX();
        py = e.getY();
    }

    public void mouseReleased(MouseEvent e) {
    }

   	public void mouseEntered(MouseEvent e) {
    	px = e.getX();
        py = e.getY();
    }

    public void mouseExited(MouseEvent e) {
    }

    public void mouseClicked(MouseEvent e) {
    }

    public void ClearSign(){
		lines.removeAllElements();
		repaint();
		lines = lines2;
	}

	public void PostSign(){
		int np = lines.size();
		String s1,s2,s3,s4;
		String vecMatrix= "";
		String testStr="";
		String outStr="";

		for (int i=0; i < np; i++) {
		    Rectangle p = lines.elementAt(i);
		    s1 = Integer.toString(p.x);
		    s2 = Integer.toString(p.y);
		    s3 = Integer.toString(p.width);
		    s4 = Integer.toString(p.height);
		    vecMatrix = vecMatrix + s1 + "-" + s2 + "-" + s3 + "-" + s4 + "-";
		}

		outStr="cm=" + cm + "&splittervecs=" + vecMatrix;
		
		
	  	Rectangle r = getBounds();
		Graphics g = getGraphics();
		g.clearRect(0, 0, r.width, r.height);
		g.drawString(signTag,50,70);


	    URLConnection conn = null;
	    OutputStream theControl = null;
	    InputStream theData = null;

	    URL u = null;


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
	      out.write(outStr);
	      out.close();
	      theData = conn.getInputStream();

	      String contentType = conn.getContentType();
	      if (contentType.toLowerCase().startsWith("text")) {
	        BufferedReader in = new BufferedReader(
	                              new InputStreamReader(theData));
	        String line;
	        while ((line = in.readLine()) != null) {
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
			}
			
	public void actionPerformed(ActionEvent ev) {
		String label = ev.getActionCommand();
		if(label.equals("Clear")){ClearSign();}
		if(label.equals("Sign")){PostSign();}
		}
	


	}
	

