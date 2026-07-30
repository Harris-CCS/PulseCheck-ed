package com.optum.pulsecheck.api.drfirst;

import org.json.JSONObject;
import org.json.XML;

import com.optum.pulsecheck.api.drfirst.request.Caller;
import com.optum.pulsecheck.api.drfirst.request.ErxChangeRequest;
import com.optum.pulsecheck.web.rest.presentation.ErxChangeInfo;

public class ErxChange extends Endpoint<ErxChangeRequest> {
  private ErxChangeRequest request;

  public ErxChange(Caller caller, ErxChangeInfo changeInfo) {
    super(caller);
    request = new ErxChangeRequest(this.caller, changeInfo);
    requests.add(request);
  }
  
  public String getResponse() {
    JSONObject reqResponse = XML.toJSONObject(request.getResponse()).getJSONObject("RCExtResponse").getJSONObject("Response");
    return reqResponse.toString();
  }
}
