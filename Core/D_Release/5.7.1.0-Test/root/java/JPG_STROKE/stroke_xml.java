import org.xml.sax.*;
import org.xml.sax.helpers.*;
import java.lang.*;
import javax.imageio.*;
import java.io.*;
import java.awt.image.*;
import java.awt.Graphics2D;
import java.awt.*;
import java.awt.geom.Line2D;
import java.util.*;
import javax.imageio.stream.*;
import javax.imageio.*;

public class stroke_xml extends DefaultHandler implements ContentHandler{
	stroke_xml(String src_image, String dest_image){
		IMG_FILE = src_image; if(dest_image.length() > 0){ OUT_IMG = dest_image; }
	}
	public static final double MM_CONV_H = 3.28125;	//non-square pixel
	//public static final double MM_CONV_V = 3.30625; //non-square pixel
	public static final double MM_CONV_V = 3.3625; //non-square pixel
	public static final double MM_W = 215.5;
	public static final double MM_H = 279;
	public static String OUT_IMG = "out.jpg";
	private static String PAGE_OUT_IMG = "";
	public static final float QUALITY = 0.8f;
	
	private String IMG_FILE="";
	private BufferedImage bi=null; private Graphics2D g=null;
	private boolean midst=false; private double gx=0; private double gy=0;
	public void characters(char[] data, int start, int len){ String CHAR=""; String d = new String(data,start,len); CHAR = CHAR + d; }
	public void setDocumentLocator(Locator arg0) {} //left blank on purpose
	public void startDocument() throws SAXException { }
	public void endDocument() throws SAXException {  

	}
	public void startPrefixMapping(String arg0, String arg1) throws SAXException {	} //left blank on purpose
	public void endPrefixMapping(String arg0) throws SAXException { } //left blank on purpose
	public void startElement(String namespace, String localname, String elename, Attributes arg3) throws SAXException {
		if(elename.equals("stroke")){
			midst=false;
		} else if(elename.equals("page")){
			midst=false; gx=0; gy=0; String this_img = IMG_FILE;
			PAGE_OUT_IMG="";
			String bgimage = arg3.getValue("bgimage");
			String outimage = arg3.getValue("outimage");
			if(outimage != null){PAGE_OUT_IMG=outimage;}
			if(bgimage != null && bgimage.length() > 0){ this_img = bgimage; }
			File f = new File(this_img);
			try{
				bi = ImageIO.read(f);
			} catch(IOException e){ System.err.println("IO exception on image read"); }
			g = bi.createGraphics();
			g.setColor(Color.BLACK);
		} else if(elename.equals("sample")){
				double x = Double.parseDouble(arg3.getValue("x"));
				double y = Double.parseDouble(arg3.getValue("y"));
				if(x!=gx || y!=gy || Integer.parseInt(arg3.getValue("force")) > 0 ){
					if(midst==true){
					conn_dots(conv_x(gx), conv_y(gy), conv_x(x),conv_y(y));
System.err.print("\n");
					}
				}
				gx = x; gy = y;
				midst=true;
		}
	}

	public void endElement(String namespace, String localname, String elename) throws SAXException {
		if(elename.equals("page")){
			//File f = new File(OUT_IMG);
			//try{ImageIO.write(bi,"jpeg",f);
			//} catch(IOException io){ System.err.println("IO error on writing image"); }
			try {
//				Find a jpeg writer
				ImageWriter writer = null;
				Iterator iter = ImageIO.getImageWritersByFormatName("jpg");
				if (iter.hasNext()) {
					writer = (ImageWriter)iter.next();
				}
//				Prepare output file
				String out_img=OUT_IMG; if(PAGE_OUT_IMG.length() > 0){ out_img = PAGE_OUT_IMG; }
				ImageOutputStream ios = ImageIO.createImageOutputStream(new File(out_img));
				writer.setOutput(ios);
//				Set the compression quality
				ImageWriteParam iwparam = new MyImageWriteParam();
				iwparam.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
				iwparam.setCompressionQuality(QUALITY);
				// Write the image
				 writer.write(null, new IIOImage(bi, null, null), iwparam);
				 // Cleanup
				 ios.flush();
				 writer.dispose();
				 ios.close();


			}
			catch (IOException e){ }
		}
	}
	public void ignorableWhitespace(char[] arg0, int arg1, int arg2) throws SAXException { } //left blank on purpose
	public void processingInstruction(String arg0, String arg1) throws SAXException {	} //left blank on purpose
	public void skippedEntity(String arg0) throws SAXException {} //left blank on purpose
	private void conn_dots(double x1, double y1, double x2, double y2){
		//System.err.println("line: " + x1 + " " + y1 + " " + x2 + " " + y2);
		Line2D.Double l = new Line2D.Double(x1,y1,x2,y2);
		g.draw(l);
	}
	private double conv_y(double anoto){ 
		double i_h = (double)bi.getHeight();
System.err.print(" " + (anoto / MM_CONV_V));
		return((i_h * (anoto / MM_CONV_V)) / MM_H);
	}
	private double conv_x(double anoto){
		double i_w = (double)bi.getWidth();		
System.err.print(" " + (anoto / MM_CONV_H));
		return((i_w * (anoto / MM_CONV_H)) / MM_W );
	}
}

