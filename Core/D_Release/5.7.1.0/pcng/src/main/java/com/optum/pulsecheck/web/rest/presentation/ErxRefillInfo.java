package com.optum.pulsecheck.web.rest.presentation;

import java.util.Date;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class ErxRefillInfo {
  private String ibex;
  public String providerRcopiaId;
  public String patientRcopiaId;
  public Date startDate;
  public Date endDate;

  public ErxRefillInfo() {
    this.providerRcopiaId = "";
    this.patientRcopiaId = "";
  }

  public void setIbex(String ibex) {
    this.ibex = ibex;
  }
  public String getIbex() {
    return ibex;
  }

  public void setStartDate(Date startDate) {
    this.startDate = startDate;
  }
  public Date getStartDate() {
    return startDate;
  }

  public void setEndDate(Date endDate) {
    this.endDate = endDate;
  }
  public Date getEndDate() {
    return endDate;
  }

  public void setProviderRcopiaId(String providerRcopiaId) {
    this.providerRcopiaId = providerRcopiaId;
  }
  public String getProviderRcopiaId() {
    return providerRcopiaId;
  }

  public void setPatientRcopiaId(String patientRcopiaId) {
    this.patientRcopiaId = patientRcopiaId;
  }
  public String getPatientRcopiaId() {
    return patientRcopiaId;
  }

}