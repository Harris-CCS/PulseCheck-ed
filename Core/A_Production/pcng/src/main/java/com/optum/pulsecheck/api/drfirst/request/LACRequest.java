package com.optum.pulsecheck.api.drfirst.request;

import java.lang.Thread;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.api.drfirst.model.LACGrantor;
import com.optum.pulsecheck.api.drfirst.model.Provider;

public class LACRequest extends Request {
  private LACGrantor grantor;
  private String validatingPrescriberNpi;
  private List<Provider> providers;
  private String token;

  public LACRequest(Caller caller) {
    super(caller);
    this.providers = new ArrayList<Provider>();
  }

  public LACRequest(Caller caller, List<Provider> providers) {
    super(caller);
    this.providers = providers;
  }

  private void configure() {
    command = "epcs_lac";
  }

  public void run() {
    try {
      configure();
      generateXML();
      post();

      this.token = getXMLNodeValue("/RCExtResponse/Response/EPCSLACToken", response);
    } catch (Exception ex) {

    }
  }

  private void generateXML() {
    requestXml =
      "<GrantorIdentification>\n"
        + "<FirstName>" + grantor.getFirstName() + "</FirstName>\n"
        + "<LastName>" + grantor.getLastName() + "</LastName>\n"
        + "<ExternalID>" + grantor.getExternalId() + "</ExternalID>\n"
      + "</GrantorIdentification>\n"
      + "<ValidatingPrescriberNPI>" + validatingPrescriberNpi + "</ValidatingPrescriberNPI>\n"
      + "<ProviderList>\n";

      for (Provider provider : providers) {
        requestXml += 
          "<Provider>\n"
            + "<Username>" + provider.getUsername() + "</Username>\n"
          + "</Provider>\n";
      }

    requestXml +=
      "</ProviderList>\n";
  }

  public LACGrantor getGrantor() {
    return grantor;
  }

  public void setGrantor(LACGrantor grantor) {
    this.grantor = grantor;
  }

  public List<Provider> getProviders() {
    return providers;
  }

  public void setProviders(List<Provider> providers) {
    this.providers = providers;
  }

  public String getValidatingPrescriberNpi() {
    return validatingPrescriberNpi;
  }

  public void setValidatingPrescriberNpi(String npi) {
    this.validatingPrescriberNpi = npi;
  }

  public String getToken() {
    return token;
  }
}