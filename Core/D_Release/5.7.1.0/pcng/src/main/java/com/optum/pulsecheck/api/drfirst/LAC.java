package com.optum.pulsecheck.api.drfirst;

import java.io.StringReader;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.api.drfirst.model.LACGrantor;
import com.optum.pulsecheck.api.drfirst.model.Provider;
import com.optum.pulsecheck.api.drfirst.request.LACRequest;
import com.optum.pulsecheck.api.drfirst.request.Caller;

public class LAC extends Endpoint<LACRequest> {
  private LACRequest request;

  public LAC(Caller caller) {
    super(caller);
    request = new LACRequest(this.caller);
    requests.add(request);
  }

  public LAC(Caller caller, LACGrantor grantor, String validatingPrescriberNpi, List<Provider> providers) {
    super(caller);
    request = new LACRequest(this.caller);
    request.setGrantor(grantor);
    request.setValidatingPrescriberNpi(validatingPrescriberNpi);
    request.setProviders(providers);
    requests.add(request);
  }

  public LACGrantor getGrantor() {
    return request.getGrantor();
  }

  public void setGrantor(LACGrantor grantor) {
    this.request.setGrantor(grantor);
  }

  public String getValidatingPrescriberNpi() {
    return request.getValidatingPrescriberNpi();
  }

  public void setValidatingPrescriberNpi(String npi) {
    this.request.setValidatingPrescriberNpi(npi);
  }

  public List<Provider> getProviders() {
    return request.getProviders();
  }

  public void setProviders(List<Provider> providers) {
    this.request.setProviders(providers);
  }

  public String getToken() {
    return request.getToken();
  }

  public String getErrorCode() {
    return request.getErrorCode();
  }

  public String getErrorText() {
    return request.getErrorText();
  }
}