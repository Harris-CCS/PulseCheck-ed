package com.optum.pulsecheck.api.drfirst.request;

import com.optum.pulsecheck.web.rest.presentation.ErxCancelInfo;

public class ErxCancelRequest extends Request {
  private String userName;
  private String rcopiaId;
  private String cancelReason;
  

  public ErxCancelRequest(Caller caller, ErxCancelInfo cancelInfo) {
    super(caller);
    userName = cancelInfo.getUserName();
    rcopiaId = cancelInfo.getRcopiaId().replaceAll("\\D*", "");
    cancelReason = cancelInfo.getCancelReason();
  }

  private void configure() {
    command = "cancel_prescription";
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
        "<Requester>\n"
      +   "<Username>" + userName + "</Username>\n"
      + "</Requester>\n"
      + "<Prescription>\n"
      +   "<RcopiaID>" + rcopiaId + "</RcopiaID>\n"
      + "</Prescription>\n"
      + "<CancelReason>" + cancelReason + "</CancelReason>\n";
  }

  public String getCancelStatus() {
    return status = getXMLNodeValue("/RCExtResponse/Response/Prescription/Status", response);

  }

  public String getResponse() {
    return response;
  }
}