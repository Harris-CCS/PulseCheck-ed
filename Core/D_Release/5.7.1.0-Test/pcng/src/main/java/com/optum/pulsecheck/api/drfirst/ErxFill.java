package com.optum.pulsecheck.api.drfirst;

import org.json.JSONObject;
import org.json.JSONString;
import org.json.XML;

import com.optum.pulsecheck.api.drfirst.request.Caller;
import com.optum.pulsecheck.api.drfirst.request.ErxFillRequest;
import com.optum.pulsecheck.web.rest.presentation.ErxFillInfo;

public class ErxFill extends Endpoint<ErxFillRequest> {
  private ErxFillRequest request;

  public ErxFill(Caller caller, ErxFillInfo fillInfo) {
    super(caller);
    request = new ErxFillRequest(this.caller, fillInfo);
    requests.add(request);
  }

  public String getStatus() {
    return request.getStatus();
  }
  
  public String getEventCode() {
    return ( request.getStatus().equals("ok") ? "PCfills" : "PCfillf" );
  }
  
  public String getEventText() {
    return ( request.getStatus().equals("ok") ? "Fill Request Submitted" : "Fill Request Failed" );
  }
  
  public String getErrorText() {
    return request.getErrorText();
  }
  
  public String getResponse() {
    JSONObject reqResponse = XML.toJSONObject(request.getResponse()).getJSONObject("RCExtResponse").getJSONObject("Response");
    return reqResponse.toString();
  }
}
