package com.optum.pulsecheck.api.drfirst;

import org.json.JSONObject;
import org.json.XML;

import com.optum.pulsecheck.api.drfirst.request.ErxNewTokenRequest;
import com.optum.pulsecheck.api.drfirst.request.Caller;

public class ErxNewToken extends Endpoint<ErxNewTokenRequest> {
  private ErxNewTokenRequest request;

  public ErxNewToken(Caller caller, String oldToken) {
    super(caller);
    request = new ErxNewTokenRequest(this.caller, oldToken);
    requests.add(request);
  }
  
  public String getNewToken() {
    String newToken = "";
    JSONObject response = XML.toJSONObject(request.getResponse())
                      .getJSONObject("RCExtResponse")
                      .getJSONObject("Response");
   if (response.getString("Status").equals("ok")) {
      JSONObject token = response.getJSONObject("EPCSTokenList")
                       .getJSONObject("EPCSToken");
      if (token.getString("Status").equals("success")) {
        newToken = token.getJSONObject("NewEPCSToken")
                       .getString("EPCSPrescriptionToken");
      }
    }
    return newToken;
  }
  
  public String getEventCode() {
    return ( request.getStatus().equals("ok")  ? "PCnts" : "PCntf" );
  }
  
  public String getEventText() {
    return ( request.getStatus().equals("ok") ? "Re-Authentication Request Submitted" : "Re-Authentication Request Failed" );
  }
  
  public String getErrorText() {
    return request.getErrorText();
  }
  
  public String getStatus() {
    return request.getStatus();
  }
  
  public String getResponse() {
    JSONObject reqResponse = XML.toJSONObject(request.getResponse()).getJSONObject("RCExtResponse").getJSONObject("Response");;
    return reqResponse.toString();
  }
}