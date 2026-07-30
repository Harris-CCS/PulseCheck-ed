package com.optum.pulsecheck.api.drfirst.request;

import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.DataOutputStream;
import java.io.StringReader;
import java.io.UnsupportedEncodingException;

import java.lang.Thread;

import java.net.HttpURLConnection;

import java.util.ArrayList;
import java.util.List;

import java.net.URL;
import java.net.URLEncoder;

import javax.net.ssl.HttpsURLConnection;

import javax.xml.xpath.XPath;
import javax.xml.xpath.XPathExpressionException;
import javax.xml.xpath.XPathFactory;

import org.apache.commons.lang.StringEscapeUtils;
import org.xml.sax.InputSource;

import com.optum.pulsecheck.dao.ERXCommandLogDAO;
import com.optum.pulsecheck.dao.ERXDebugLogDAO;
// example:    ERXDebugLogDAO.writeLog("0", "ibex = ''");

public class Request extends Thread {
  protected Caller caller;
  protected Boolean logTransaction = false;
  protected String ibex;
  protected String xml;
  protected String requestXml;
  protected String command;
  protected String response;
  protected String status;
  protected String errorCode;
  protected String errorText;

  private final String USER_AGENT = "Mozilla/5.0";

  public Request(Caller caller) {
    this.caller = caller;
    errorCode = "";
    errorText = "";
  }

  public Caller getCaller() {
    return caller;
  }

  public String toXML() {
    xml =
      "<RCExtRequest version=\"" + escapeXml(caller.getApiVersion()) + "\">\n"
      + "<Caller>\n"
        + "<Application>" + escapeXml(caller.getApplication()) + "</Application>\n"
        + "<RcopiaPracticeName>" + escapeXml(caller.getPracticeName()) + "</RcopiaPracticeName>\n"
        + "<Station>" + escapeXml(caller.getStation()) + "</Station>\n"
        + "<VendorName>" + escapeXml(caller.getVendorName()) + "</VendorName>\n"
        + "<VendorPassword>" + escapeXml(caller.getVendorPassword()) + "</VendorPassword>\n"
      + "</Caller>"
      + "<RcopiaPracticeUsername>" + escapeXml(caller.getPracticeUsername()) + "</RcopiaPracticeUsername>\n"
      + "<Request>\n"
      + "<Command>" + escapeXml(command) + "</Command>\n"
      + requestXml
      + "</Request>\n"
      + "</RCExtRequest>\n";

    return xml;
  }

  protected boolean isSsl() {
    return caller.getUrl().startsWith("https");
  }

  public void post() throws Exception {
    URL resourceUrl = new URL(caller.getUrl());
    String response = new String();
    HttpURLConnection con;

    if (isSsl()) {
      con = (HttpsURLConnection)resourceUrl.openConnection();
    } else {
      con = (HttpURLConnection)resourceUrl.openConnection();
    }

    con.setRequestMethod("POST");
    con.setRequestProperty("User-Agent", USER_AGENT);
    con.setDoOutput(true);
    con.setDoInput(true);
    con.setUseCaches(false);
    con.setAllowUserInteraction(false);
    con.setRequestProperty("Content-Type", "application/x-www-form-urlencoded");

    DataOutputStream out = new DataOutputStream(con.getOutputStream());
    xml = toXML();
    out.writeBytes("xml=" + xml);

    // Get the response code
    int statusCode = con.getResponseCode();
    InputStream stream = null;
    boolean inputError = false;
    if (statusCode >= 200 && statusCode < 400) {
      stream = con.getInputStream();
    }
    else {
      stream = con.getErrorStream();
      inputError = true;
    }

    BufferedReader br = new BufferedReader(new InputStreamReader(stream));

    StringBuilder builder = new StringBuilder();
    String line;
    while ((line = br.readLine()) != null) {
      builder.append(line);
    }

    br.close();

    this.response = builder.toString();

    if (this.response.startsWith("xml=")) {
      this.response = this.response.substring(4, this.response.length());
    }

    if ( inputError == true ) {
      throw new Exception(this.response);
    }

    parseResponseVars();

  //  if (logTransaction == true){
      String status_code = status.equals("ok") ? "C" : "F";
      ERXCommandLogDAO.writeLog(ibex, command, status_code, xml, this.response);
  //  }
  }

  public String getResponse() {
    return response;
  }

  public void parseResponseVars () throws Exception {
    status = getXMLNodeValue("/RCExtResponse/Response/Status", response);
    errorCode = getXMLNodeValue("/RCExtResponse/Response/Error/Code", response);
    errorText = getXMLNodeValue("/RCExtResponse/Response/Error/Text", response);
    if ( status.equals("") ) throw new Exception("No 'status' in response");
  }

  public String getStatus() {
    return status;
  }
  public String getErrorCode() {
    return errorCode;
  }
  public String getErrorText() {
    return errorText;
  }

  protected String getXMLNodeValue(String xpathNode, String xml) {
    String value = "";
    try {
      XPathFactory xpathFactory = XPathFactory.newInstance();
      XPath xpath = xpathFactory.newXPath();

      InputSource source = new InputSource(new StringReader(xml));
      value = xpath.evaluate(xpathNode, source);
    } catch (XPathExpressionException ex) {
    }

    return value;
  }

  protected String escapeXml(String value) {
    try {
      return URLEncoder.encode(StringEscapeUtils.escapeXml(value), "UTF-8");
    } catch (Exception e) {
      e.printStackTrace();
    }
    return null;
  }

}