package com.optum.pulsecheck.api.drfirst.request;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import com.optum.pulsecheck.api.drfirst.model.Pharmacy;
import com.optum.pulsecheck.dao.DrugDAO;
import com.optum.pulsecheck.model.Site;

public class EPCSStateDrugRequest extends Request {
  public List<String> ndcs;
  public String providerState;
  public Pharmacy pharmacy;
  public Site site;
  public Map<String, String> rcopiaMapping;

  public EPCSStateDrugRequest(Caller caller, Site site) {
    super(caller);
    this.ndcs = new ArrayList<String>();
    this.logTransaction = true;
    this.rcopiaMapping = new HashMap<String, String>();
    this.site = site;
    this.ibex = "";
  }

  private void configure() {
    command = "check_epcs_state_drug_permissions";
  }

  public void run() {
    try {
      configure();
      fillRcopiaMapping();
      generateXML();
      post();

    }
    catch (Exception ex) {
      ex.printStackTrace();
    }
  }

  private void generateXML() {
    requestXml =
      "<Pharmacy>\n"
        + "<RcopiaID>" + pharmacy.getRcopiaId() + "</RcopiaID>\n"
      + "</Pharmacy>\n"
      + "<ProviderState>\n"
        + "<State>" + providerState + "</State>\n"
      + "</ProviderState>\n"
      + "<DrugList>\n";


    // Go thru the NDCs.  If don't have an RcopiaID for it, then just send the NDC (and expect a failure)
    for (String ndc : ndcs) {
      if (rcopiaMapping.containsKey(ndc)) {
        requestXml +=
          "<Drug>\n"
            + "<RcopiaID>" + rcopiaMapping.get(ndc) + "</RcopiaID>\n"
          + "</Drug>\n";
      }
      else {
        requestXml +=
          "<Drug>\n"
            + "<NDCID>" + ndc + "</NDCID>\n"
          + "</Drug>\n";
      }
    }

    requestXml += "</DrugList>\n";
  }

  public List<String> ndcs() {
    return ndcs;
  }

  public void setNdcs(List<String> ndcs) {
    this.ndcs = ndcs;
  }

  public Pharmacy getPharmacy() {
    return pharmacy;
  }

  public void setPharmacy(Pharmacy pharmacy) {
    this.pharmacy = pharmacy;
  }

  public String getProviderState() {
    return providerState;
  }

  public void setProviderState(String providerState) {
    this.providerState = providerState;
  }

  public void setSite(Site site) {
    this.site = site;
  }

  public Site getSite() {
    return site;
  }

  public String getResponse() {
    return response;
  }

  public Map<String, String> getRcopiaMapping() {
    return rcopiaMapping;
  }

  private void fillRcopiaMapping() {
    rcopiaMapping = DrugDAO.getRcopiaMapping(site, ndcs);
  }
}