package com.optum.pulsecheck.api.drfirst.request;

import com.optum.pulsecheck.dao.ERXDebugLogDAO;
import com.optum.pulsecheck.web.rest.presentation.ErxFillInfo;

public class ErxFillRequest extends Request {
  public ErxFillInfo fillInfo;

  public ErxFillRequest(Caller caller, ErxFillInfo fillInfo) {
    super(caller);
    logTransaction = true;
    ibex = fillInfo.getIbex();
    this.fillInfo = fillInfo;
  }

  private void configure() {
    command = "update_rxfill";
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
        "<LastUpdateDate>" + this.fillInfo.getStartDate() + "</LastUpdateDate>"
      + "<MaximumLastUpdateDate>" + this.fillInfo.getEndDate() + "</MaximumLastUpdateDate>" 
      + "<ReturnAllNDCIDs>n</ReturnAllNDCIDs>"
      + "<IncludeClass>n</IncludeClass>";
  }

  public String getResponse() {
    return response;
  }
}