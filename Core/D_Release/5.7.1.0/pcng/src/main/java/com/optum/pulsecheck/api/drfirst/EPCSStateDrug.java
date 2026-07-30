package com.optum.pulsecheck.api.drfirst;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import org.json.JSONObject;
import org.json.XML;

import com.optum.pulsecheck.api.drfirst.model.Pharmacy;
import com.optum.pulsecheck.api.drfirst.request.EPCSStateDrugRequest;
import com.optum.pulsecheck.api.drfirst.request.Caller;

import com.optum.pulsecheck.model.Site;

import com.optum.pulsecheck.Utils;

public class EPCSStateDrug extends Endpoint<EPCSStateDrugRequest> {
  private EPCSStateDrugRequest request;

  public EPCSStateDrug(Caller caller, Site site) {
    super(caller);
    request = new EPCSStateDrugRequest(this.caller, site);
    requests.add(request);
  }

  public List<String> ndcs() {
    return request.ndcs;
  }

  public void setNdcs(List<String> ndcs) {
    this.request.ndcs = ndcs;
  }

  public Pharmacy getPharmacy() {
    return request.pharmacy;
  }

  public void setPharmacy(Pharmacy pharmacy) {
    this.request.pharmacy = pharmacy;
  }

  public String getProviderState() {
    return request.providerState;
  }

  public void setProviderState(String providerState) {
    this.request.providerState = providerState;
  }

  public String getErrorCode() {
    return request.getErrorCode();
  }

  public String getErrorText() {
    return request.getErrorText();
  }

  public String getPermissions() {
    JSONObject reqResponse = XML.toJSONObject(request.getResponse()).getJSONObject("RCExtResponse").getJSONObject("Response");

    // Get a map of RcopiaID -> NDC
    Map<String, String> reverseRcopiaMapping = Utils.invertMap(request.getRcopiaMapping());

    JSONObject results = new JSONObject();
    results.put("Response", reqResponse);
    results.put("Mapping", reverseRcopiaMapping);

    return results.toString();
  }

  public String getResponse() {
    JSONObject reqResponse = XML.toJSONObject(request.getResponse()).getJSONObject("RCExtResponse").getJSONObject("Response");
    return reqResponse.toString();
  }
  
}