package com.optum.pulsecheck.api.drfirst.request;

import com.optum.pulsecheck.dao.ERXDebugLogDAO;
import com.optum.pulsecheck.web.rest.presentation.ErxChangeInfo;

public class ErxChangeRequest extends Request {
  public ErxChangeInfo changeInfo;

  public ErxChangeRequest(Caller caller, ErxChangeInfo changeInfo) {
    super(caller);
    logTransaction = true;
    ibex = changeInfo.getIbex();
    this.changeInfo = changeInfo;
  }

  private void configure() {
    command = "update_rxchange";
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
        "<LastUpdateDate>" + this.changeInfo.startDate + "</LastUpdateDate>"
      + "<MaximumLastUpdateDate>" + this.changeInfo.endDate + "</MaximumLastUpdateDate>" 
      + "<Provider>"
       + " <RcopiaID>" + this.changeInfo.providerRcopiaId + "</RcopiaID>"
      + "</Provider>"
      + "<Patient>"
        + "<RcopiaID>" + this.changeInfo.patientRcopiaId + "</RcopiaID>"
      + "</Patient>";
  }

  public String getResponse() {
    return response;
  }
}