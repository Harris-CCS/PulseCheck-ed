package com.optum.pulsecheck.api.drfirst.request;

public class ErxNewTokenRequest extends Request {
  public String oldToken;

  public ErxNewTokenRequest(Caller caller, String oldToken) {
    super(caller);
    this.oldToken = oldToken;
  }

  private void configure() {
    command = "epcs_get_new_launch_token";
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
      "<EPCSTokenList>\n"
      + "<EPCSToken>\n"
        + "<EPCSPrescriptionToken>" + oldToken + "</EPCSPrescriptionToken>\n"
        + "</EPCSToken>\n"
      + "</EPCSTokenList>\n";
  }

  public String getResponse() {
    return response;
  }
}