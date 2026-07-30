package com.optum.pulsecheck.api.drfirst;

import org.json.JSONObject;
import org.json.JSONString;
import org.json.XML;

import com.optum.pulsecheck.api.drfirst.request.Caller;
import com.optum.pulsecheck.api.drfirst.request.ErxCancelRequest;
import com.optum.pulsecheck.web.rest.presentation.ErxCancelInfo;

public class ErxCancel extends Endpoint<ErxCancelRequest> {
  private ErxCancelRequest request;
  
  public ErxCancel(Caller caller, ErxCancelInfo cancelInfo) {
    super(caller);
    request = new ErxCancelRequest(this.caller, cancelInfo);
    requests.add(request);
  }

  public String getEventCode() {
    return ( request.getStatus().equals("ok") ? "PCcans" : "PCcanf" );
  }
  
  public String getEventText() {
    return ( request.getStatus().equals("ok") ? "Cancel Request Submitted" : "Cancel Request Failed" );
  }
  
  public String getCancelStatus() {
    return request.getCancelStatus();
  }
  
  public String getStatus() {
    return request.getStatus();
  }
  
  public String getResponse() {
    JSONObject reqResponse = XML.toJSONObject(request.getResponse()).getJSONObject("RCExtResponse").getJSONObject("Response");;
    return reqResponse.toString();
  }
}