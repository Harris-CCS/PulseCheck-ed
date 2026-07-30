package com.optum.pulsecheck.web.rest.presentation;

import java.util.ArrayList;
import java.util.List;

import javax.xml.bind.annotation.XmlRootElement;

import com.optum.pulsecheck.api.drfirst.model.Pharmacy;

@XmlRootElement(name="EPCSStateDrugInfo")
public class EPCSStateDrugInfo {
  private String ibex;
  private Pharmacy pharmacy;
  private String providerState;
  private List<String> ndcs;

  private String status;
  private String errorCode;
  private String errorText;

  public EPCSStateDrugInfo() {
    pharmacy = new Pharmacy();
    ndcs = new ArrayList<String>();
  }

  public void setIbex(String ibex) {
    this.ibex = ibex;
  }
  public String getIbex() {
    return ibex;
  }

  public String getProviderState() {
    return providerState;
  }

  public void setProviderState(String providerState) {
    this.providerState = providerState;
  }

  public List<String> getNdcs() {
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

  public String getStatus() {
    return status;
  }

  public void setStatus(String status) {
    this.status = status;
  }

  public String getErrorCode() {
    return errorCode;
  }

  public void setErrorCode(String code) {
    this.errorCode = code;
  }

  public String getErrorText() {
    return errorText;
  }

  public void setErrorText(String text) {
    this.errorText = text;
  }
}