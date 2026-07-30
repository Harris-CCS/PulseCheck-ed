package com.optum.pulsecheck.api.drfirst.request;

import com.optum.pulsecheck.web.rest.presentation.ErxDeleteInfo;

public class ErxDeleteRequest extends Request {
  public String rcopiaId;

  public ErxDeleteRequest(Caller caller, ErxDeleteInfo deleteInfo) {
    super(caller);
    logTransaction = true;
    ibex = deleteInfo.getIbex();
    rcopiaId = deleteInfo.getRcopiaId().replaceAll("\\D", "");
  }

  private void configure() {
    command = "delete_pending_prescription";
  }

  public void run() {
    try {
      configure();
      generateXML();
      post();

    }
    catch (Exception ex) {
      ex.printStackTrace();
    }
  }

  private void generateXML() {
    requestXml =
      "<RcopiaID>" + rcopiaId + "</RcopiaID>\n";
  }

  public String getDeleteAction() {
    return getXMLNodeValue("/RCExtResponse/Response/Prescription/Action", response);
  }
  
  public String getResponse() {
    return response;
  }
}