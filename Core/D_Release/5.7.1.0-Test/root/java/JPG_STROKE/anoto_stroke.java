/* Copyright 2019 Picis Clinical Solutions, Inc. (hereinafter referred to as “PulseCheck”). - All rights reserved.
 * Created on Oct 29, 2003
 *
 */

import java.io.*;
import java.util.*;
import java.net.*;
import javax.xml.parsers.*;
import org.xml.sax.*;
import org.xml.sax.helpers.*;

public class anoto_stroke {
	public static void main(String[] args) throws ParserConfigurationException {
		boolean fail=false;
//TODO allow for feeding of xml on STDIN
		if(args.length < 2){ 
			System.out.println("Usage: anoto_stroke [source image file] [stroke file] [output jpg]"); System.exit(1);
		}
		SAXParser xml=null;
		try {xml = SAXParserFactory.newInstance().newSAXParser();}
		catch(ParserConfigurationException pe){ System.err.println("ParserConfigurationException on create of SAX xml parser"); throw new ParserConfigurationException(); }
		catch(SAXException se){ System.err.println("SAXException on create of SAX xml parser"); throw new ParserConfigurationException(); }
		stroke_xml sx;
		if(args.length == 3){ sx = new stroke_xml(args[0],args[2]); } else { sx = new stroke_xml(args[0],""); }
		FileInputStream sr=null;
		try {
		sr = new FileInputStream(args[1]);
		xml.parse( (InputStream)sr, (DefaultHandler)sx );
		}
		catch(IOException io){ System.err.println("IOException in xml"); fail=true;}
		catch(SAXException badxml){ System.err.println("Bad xml:" + badxml.getMessage()); badxml.printStackTrace(); fail=true; }
		if(fail == true){ System.exit(1); }

	}
	
}
