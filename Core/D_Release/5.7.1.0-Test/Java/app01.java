import java.applet.Applet;
import java.awt.*;
import java.awt.image.*;
import java.awt.event.*;
import java.io.*;
import java.net.*;

public class app01 extends Applet implements ActionListener, MouseListener, MouseMotionListener{
    Image imgR; Image img; Image blank;
	String tmpS1; int gc;
	int pxls[];
	int origpxls[]=null;
	int currW; int currH; int origH; int origW; int resetH; int resetW;
	String DIR;
	boolean ClearPaint=false;
	String ORIGDIR;
	Point Sp; Point Ep;
	public void init() {
		int imgW; int imgH;
		setBackground(new Color(255,255,255));
		blank = makeBlank();
		getImg();
	    Button BLeft = new Button("Rotate Left");
		Button BRight = new Button("Rotate Right");
		Button BReset = new Button("Reset");
		BLeft.addActionListener(this); 
		BRight.addActionListener(this);
		BReset.addActionListener(this);
		addMouseListener(this);
		addMouseMotionListener(this);
		setLayout(new FlowLayout(FlowLayout.LEFT,5,5));
		add(BLeft); add(BRight); add(BReset);
	}
		

	public void paint(Graphics g) {
		if(ClearPaint == true){ClearPaint=false; g.drawImage(blank,0,0,null);}
		if(img.getHeight(this) == -1) { 
			g.drawImage(img,0,0, this);
		} else {
			if(imgR == null){ buildImg(img.getHeight(this), img.getWidth(this));
			} else  { 
			currW = imgR.getWidth(null);
			currH = imgR.getHeight(null);
			g.drawImage(imgR,0,0, this);
			}
		}
	//g.drawString("tmpS1: " + tmpS1, 100, 220);
	}

	public void update(Graphics g) { paint(g);}

	private void getImg() {
		String IBEX=getParameter("p"); 
	    String LOSECS=getParameter("l");
	    String PAGE=getParameter("pg");
		String KEY=getParameter("key");
		DIR=getParameter("dir");
		String imgget = getCodeBase() + "ibex1x.ibx?p=" + IBEX + "&l=" + LOSECS + "&pg="+ PAGE +"&m=j" + "&key=" + KEY;
		if(DIR == null){ DIR = "n"; }
		if(DIR.compareTo("n")==0 && DIR.compareTo("r")==0 && DIR.compareTo("l")==0) { DIR = "n"; }
		ORIGDIR = DIR;
		try {
		  URL imgurl = new URL(imgget);
	      img = getImage(imgurl);
		}
		catch(MalformedURLException e) {showStatus("Exception"+e);}
	}
	
	private void buildImg(int h, int w) {
	  try{
		  pxls = new int[h * w];
		  origH = img.getHeight(null); origW = img.getWidth(null);
		  PixelGrabber pxg = new PixelGrabber(img, 0, 0, w, h,pxls,0, w);
		  pxg.grabPixels();
		  imgR = RotateImg(pxls,h, w);
		  repaint();
	  }
		catch(InterruptedException e) {showStatus("Exception"+e);}	
	}

	private Image RotateImg(int Ipxls[], int h, int w) {
		Image imgout;
		int rowlen;
		int tw, th;
		boolean direction;
		
		if(DIR.compareTo("n") != 0) {
			if(DIR.compareTo("r") == 0) { direction=false; } else { direction=true; }
			rowlen = rotateArray(Ipxls, w, direction);
			tw=h; th=w;
		} else { rowlen = w; tw=w; th=h; }
		if(origpxls == null){ origpxls = new int[h*w]; System.arraycopy(pxls,0,origpxls,0,pxls.length); resetH = th; resetW = tw;}
		imgout = createImage(new MemoryImageSource(tw,th,Ipxls,0,rowlen));
		return(imgout);
	}

	private void debugA(int in[]) { tmpS1=tmpS1 + " pg: " + in[2] + in[100] + in[300] + " "; } 
	private void debug(String in) { tmpS1=tmpS1 + " s: " + in; repaint();}

	private static int rotateArray(int source[], int RW, boolean LR) {
      int target[] = new int[source.length];
	  int sRL; int sL; int tRL=0;
	  int rows = (source.length / RW);
	  if(LR == true) {
	  for(sRL=RW-1;sRL>=0; sRL--) {
		for(sL=sRL;sL<source.length;sL+=RW) {
		  target[tRL] = source[sL];
		  tRL++;
		}
	  }
	  } else {
	  int CH = (source.length / rows);
	  for(sRL=0; sRL<RW; sRL++) {
		  for(sL=((rows-1)*RW)+sRL;sL>=0; sL=sL-RW) {
			  target[tRL] = source[sL];
			tRL++;
		  }
	  }
	  }
	System.arraycopy(target,0,source,0,target.length);
	return(rows);
	}

	public void actionPerformed(ActionEvent ae) {
	   String but = ae.getActionCommand();
	   if(but.compareTo("Rotate Left") == 0) {
		 DIR="l"; imgR = RotateImg(pxls, currH, currW);
		 ClearPaint = true;
		 repaint();
	   } else if(but.compareTo("Rotate Right") == 0) {
		 DIR="r"; imgR = RotateImg(pxls, currH, currW);
		 ClearPaint = true;
		 repaint();
	   } else if(but.compareTo("Reset") == 0) {
		 System.arraycopy(origpxls,0,pxls,0,origpxls.length);
		 DIR="n"; imgR = RotateImg(origpxls, resetH, resetW);
		 ClearPaint = true;
		 repaint();
	   }
	}
	private Image makeBlank() {
	  Image imgout;
	  Dimension d = getSize();
	  int w = d.width;
	  int h = d.height;
	  Color bg = getBackground();
	  int bgI = bg.getRGB();
	  int blpxls[] = new int[w*h];
	  int i;
	  for(i=0;i<blpxls.length;i++) { blpxls[i] = bgI; }
	  imgout = createImage(new MemoryImageSource(w,h,blpxls,0,w));
	  return(imgout);
	}
	public void mousePressed(MouseEvent me) {Sp = me.getPoint();}
	public void mouseReleased(MouseEvent me) {
	  //imgR = ZoomImg(Sp, Ep, pxls, currW);
	  ClearPaint=true;
	  //Sp=null;
	  //Ep=null;
	  repaint();
	}
	public void mouseDragged(MouseEvent me) {
	  Ep = me.getPoint();
	}

	public void mouseClicked(MouseEvent me){}
	public void mouseEntered(MouseEvent me){}
	public void mouseExited(MouseEvent me){}
	public void mouseMoved(MouseEvent me){}

	private Image ZoomImg(Point startP, Point endP, int Ipxls[], int RW) {
	  Image imgret=null;
	  int tmpSx; int tmpSy; int tmpEx; int tmpEy;
	  Dimension d = getSize();
	  int w = d.width;
	  int h = d.height;	
	  Color BG = getBackground(); int BGi = BG.getRGB();
	  int sx = startP.x; int sy = startP.y;
	  int ex = endP.x; int ey = endP.y;
	  if(sx > currW){sx=currW;} if(ex > currW){ex=currW;}
	  if(sy > currH){sy=currH;} if(ey > currH){ey=currH;}
	  if(ex < sx) { tmpSx = ex; tmpEx = sx; sx = tmpSx; ex = tmpSx; }
	  if(ey < sy) { tmpSy = ey; tmpEy = sy; sy = tmpSy; ey = tmpEy; }
	  int startIdx = getArrayIdx(Ipxls, RW, sx, sy, true);
	  int endIdx = getArrayIdx(Ipxls, RW, ex, ey, true);
	  int exWidth = ex - sx;
	  int exHeight = ey - sy;
	  int exPxls[] = new int[exWidth * exHeight];
	  exPxls = extractArray(Ipxls, exPxls, startIdx, endIdx ,exWidth, exHeight, RW);
	  int storeW = currW; int storeH = currH;
	  //int rowlen = explodeArray(exPxls, Ipxls, currH, currW, exHeight, exWidth, BGi);
	  //imgret = createImage(new MemoryImageSource(currW,currH,exPxls,0,currW));
	  imgret = createImage(new MemoryImageSource(exWidth,exHeight,exPxls,0,exWidth));
	  return(imgret);
	}

    private int getArrayIdx(int inA[], int RW, int ix, int iy, boolean idxORcol) {
	  int ti;
	  int xloop=0; int yloop=0;
	  for(ti=0;ti<inA.length;ti++) {
		xloop++;
		if(xloop > RW) { yloop++; xloop=0; }
		if(iy == yloop && ix == xloop){break;}
	  }
	  if(idxORcol){ return(ti); } else { return(xloop); }
	}

	public int[] extractArray(int inA[], int bl[], int startIdx, int endIdx ,int newRowWidth, int newColHeight, int RW) {
	  int sci = startColIdx(inA,RW, startIdx, true);
	  int eci = sci + newRowWidth;
	  int loop; int tloop=0; int rloop=0;
	  int skipIdx = RW - newRowWidth;
	  for (loop=startIdx; loop<=(endIdx-startIdx); loop++) {
		bl[tloop] = inA[loop];
//tmpS1 = ""+ " " + startIdx + " "+ skipIdx + " " + endIdx + " " + bl[tloop] + " " + loop; repaint();
		rloop++; tloop++;
		if(rloop == newRowWidth) { rloop=0; loop+=skipIdx; }
	  }
//tmpS1 = " DONE"; repaint();
	return(bl);
	}

	private int startColIdx(int A[],int len, int trigger, boolean ColORRow) {
	int oL=0; int loop=0;
	int vloop=0;
	int ret=-1;
	for(oL=0;oL<A.length;oL++) {
		if(oL == trigger) { break; }
		loop++;
		if(loop >= len){loop=0;vloop++;}
	}
	  if(ColORRow) { ret = loop; } else { ret = vloop; }
	  return(ret);
	}
	
	private int explodeArray(int inA[], int modA[] ,int thisW, int thisH, int newW, int newH, int fill) {
	  int factor=2;
	  int tC=0, tR=0, sL=0, fL=0, dL=0, facL; 
	  int totex=0;
	  int target[][] = new int[thisW][thisH];
	  if(newW > newH) {
		factor = (int)(thisW / newW);
	  } else {
	  	factor = (int)(thisH / newH);
	  }
	  if(factor < 2){factor=2;}
	  for(tR=0; tR<thisH; tR+=factor) {
		for(tC=0, sL=0; tC<thisW; tC+=factor, sL++) {
			target[tC][tR] = inA[sL];
			for(facL=1; facL<factor; facL++, totex++){
			  target[tC][tR+facL] = inA[sL];
			  target[tC+facL][tR] = inA[sL];
			  target[tC+facL][tR+facL] = inA[sL];
			}
		}  
	  }
	  for(tR=0; tR<thisH; tR++) {
		  for(tC=0; tC<thisW && dL<modA.length; tC++, dL++) {
			modA[dL] = target[tR][tC];
		  }
	  }
	  if(totex<modA.length) {
		  for(fL=totex+1; fL<modA.length; fL++) { modA[fL] = fill; }
	  }
	return(thisW);
	}
}
