package com.optum.pulsecheck.api.drfirst;

import org.json.JSONObject;
import org.json.JSONString;
import org.json.XML;

import com.optum.pulsecheck.api.drfirst.request.Caller;
import com.optum.pulsecheck.api.drfirst.request.ErxDeleteRequest;
import com.optum.pulsecheck.web.rest.presentation.ErxDeleteInfo;

public class ErxDelete extends Endpoint<ErxDeleteRequest> {
  private ErxDeleteRequest request;

  public ErxDelete(Caller caller, ErxDeleteInfo deleteInfo) {
    super(caller);
    request = new ErxDeleteRequest(this.caller, deleteInfo);
    requests.add(request);
  }

  public String getStatus() {
    return ( request.getStatus() );
  }

  public String getEventCode() {
    return ( request.getStatus().equals("ok") ? "PCdels" : "PCdelf" );
  }
  
  public String getEventText() {
    return ( request.getStatus().equals("ok") ? "Delete Request Completed" : "Delete Request Failed" );
  }
  
  public String getErrorText() {
    return request.getErrorText();
  }
  
  public String getDeleteAction() {
    return request.getDeleteAction();
  }
  
  public String getResponse() {
    JSONObject reqResponse = XML.toJSONObject(request.getResponse()).getJSONObject("RCExtResponse").getJSONObject("Response");
    return reqResponse.toString();
  }
}